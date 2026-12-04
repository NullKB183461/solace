/**
 * Thin Groq (OpenAI-compatible) chat client with timeouts, retries for
 * rate limits / transient failures, and validated JSON output.
 * API keys are passed in per call and never logged.
 */
import { logger } from "firebase-functions";
import type { ZodType } from "zod";

const ENDPOINT = "https://api.groq.com/openai/v1/chat/completions";

export type ChatRole = "system" | "user" | "assistant";
export interface ChatTurn {
  role: ChatRole;
  content: string;
}

export interface CompletionOptions {
  apiKey: string;
  model: string;
  messages: ChatTurn[];
  maxTokens?: number;
  temperature?: number;
  reasoningEffort?: "low" | "medium" | "high";
  json?: boolean;
  timeoutMs?: number;
  maxRetries?: number;
  /** Label for logs only. */
  purpose: string;
}

export class LlmError extends Error {
  constructor(
    message: string,
    readonly status: number | null,
    readonly retryable: boolean,
  ) {
    super(message);
  }
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

export async function complete(opts: CompletionOptions): Promise<string> {
  const maxRetries = opts.maxRetries ?? 3;
  let lastError: LlmError | null = null;

  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    const controller = new AbortController();
    const timer = setTimeout(
      () => controller.abort(),
      opts.timeoutMs ?? 45000,
    );
    try {
      const res = await fetch(ENDPOINT, {
        method: "POST",
        signal: controller.signal,
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${opts.apiKey}`,
        },
        body: JSON.stringify({
          model: opts.model,
          messages: opts.messages,
          max_completion_tokens: opts.maxTokens ?? 800,
          temperature: opts.temperature ?? 0.7,
          reasoning_effort: opts.reasoningEffort ?? "low",
          include_reasoning: false,
          ...(opts.json ? { response_format: { type: "json_object" } } : {}),
        }),
      });

      if (!res.ok) {
        const retryable = res.status === 429 || res.status >= 500;
        // The body can echo the request or the model's partial output
        // (e.g. json_validate_failed), so log only the provider's error code.
        const code = await providerErrorCode(res);
        lastError = new LlmError(
          `LLM request failed (${res.status})`,
          res.status,
          retryable,
        );
        logger.warn("llm_http_error", {
          purpose: opts.purpose,
          status: res.status,
          attempt,
          code,
        });
        if (!retryable || attempt === maxRetries) throw lastError;
        const retryAfter = Number(res.headers.get("retry-after"));
        await sleep(
          Number.isFinite(retryAfter) && retryAfter > 0
            ? Math.min(retryAfter * 1000, 20000)
            : backoff(attempt),
        );
        continue;
      }

      const body = (await res.json()) as {
        choices?: { message?: { content?: string }; finish_reason?: string }[];
      };
      const content = body.choices?.[0]?.message?.content?.trim() ?? "";
      if (!content) {
        lastError = new LlmError("LLM returned an empty reply", null, true);
        if (attempt === maxRetries) throw lastError;
        await sleep(backoff(attempt));
        continue;
      }
      return content;
    } catch (err) {
      if (err instanceof LlmError && !err.retryable) throw err;
      const aborted = (err as Error)?.name === "AbortError";
      lastError =
        err instanceof LlmError
          ? err
          : new LlmError(
              aborted ? "LLM request timed out" : "LLM network error",
              null,
              true,
            );
      logger.warn("llm_transient_error", {
        purpose: opts.purpose,
        attempt,
        reason: lastError.message,
      });
      if (attempt === maxRetries) throw lastError;
      await sleep(backoff(attempt));
    } finally {
      clearTimeout(timer);
    }
  }
  throw lastError ?? new LlmError("LLM request failed", null, false);
}

function backoff(attempt: number): number {
  return Math.min(1000 * 2 ** attempt, 12000) + Math.floor(Math.random() * 400);
}

/** The error code from an OpenAI-style error body, without any other text. */
export function errorCodeFrom(body: unknown): string | null {
  const error = (body as { error?: { code?: unknown; type?: unknown } } | null)
    ?.error;
  const code = error?.code ?? error?.type;
  return typeof code === "string" && /^[\w.-]{1,60}$/.test(code) ? code : null;
}

async function providerErrorCode(res: Response): Promise<string | null> {
  try {
    return errorCodeFrom(await res.json());
  } catch {
    return null;
  }
}

/** Extracts the first JSON object from a reply (tolerates code fences). */
export function extractJson(text: string): unknown {
  const cleaned = text.replace(/^```(?:json)?\s*/i, "").replace(/```\s*$/, "");
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start === -1 || end <= start) throw new Error("No JSON object found");
  return JSON.parse(cleaned.slice(start, end + 1));
}

/**
 * Requests JSON and validates it against [schema]. On a schema failure the
 * model gets one repair attempt with the validation errors.
 */
export async function completeJson<T>(
  opts: Omit<CompletionOptions, "json">,
  schema: ZodType<T>,
): Promise<T> {
  let messages = opts.messages;
  for (let attempt = 0; attempt < 2; attempt++) {
    const raw = await complete({ ...opts, messages, json: true });
    let parsed: unknown;
    try {
      parsed = extractJson(raw);
    } catch {
      parsed = undefined;
    }
    const result = schema.safeParse(parsed);
    if (result.success) return result.data;

    const issues = result.error.issues
      .slice(0, 8)
      .map((i) => `${i.path.join(".") || "(root)"}: ${i.message}`)
      .join("; ");
    // Issue messages can quote the received value; log paths and codes only.
    logger.warn("llm_json_invalid", {
      purpose: opts.purpose,
      attempt,
      issues: result.error.issues
        .slice(0, 8)
        .map((i) => `${i.path.join(".") || "(root)"}:${i.code}`)
        .join("; "),
    });
    messages = [
      ...opts.messages,
      { role: "assistant", content: raw.slice(0, 6000) },
      {
        role: "user",
        content:
          `Your JSON did not match the required schema (${issues}). ` +
          "Reply again with ONLY the corrected JSON object.",
      },
    ];
  }
  throw new LlmError("LLM returned invalid structured output", null, false);
}
