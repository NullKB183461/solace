import { z } from "zod";

export const MEMORY_CATEGORIES = [
  "goal",
  "life_event",
  "preference",
  "habit_routine",
  "interest",
  "relationship",
  "recurring_struggle",
  "project",
  "communication_preference",
  "explicit_request",
  "personal_context",
] as const;

export type MemoryCategory = (typeof MEMORY_CATEGORIES)[number];

/** `stated`: the user said it. `inferred`: a careful interpretation. */
export type MemoryBasis = "stated" | "inferred";

/** Shape of users/{uid}/memories/{memoryId}. */
export interface MemoryDoc {
  content: string;
  category: MemoryCategory;
  context: string;
  basis: MemoryBasis;
  keywords: string[];
  sourceConversationId: string | null;
  sourceMessageId: string | null;
  importance: number; // 1..10
  confidence: number; // 0..1
  isActive: boolean;
  createdAt: FirebaseFirestore.Timestamp;
  updatedAt: FirebaseFirestore.Timestamp;
  lastReferencedAt: FirebaseFirestore.Timestamp | null;
  referenceCount: number;
  archivedAt?: FirebaseFirestore.Timestamp | null;
  archiveReason?: string | null;
  /** Earlier wording kept when a memory is corrected (most recent first). */
  history?: { content: string; changedAt: FirebaseFirestore.Timestamp }[];
  schemaVersion: number;
}

export interface StoredMemory extends MemoryDoc {
  id: string;
}

const category = z.enum(MEMORY_CATEGORIES);

/** LLM output for the extraction step. */
export const ExtractionSchema = z.object({
  operations: z
    .array(
      z.discriminatedUnion("action", [
        z.object({
          action: z.literal("create"),
          content: z.string().min(8).max(300),
          category,
          context: z.string().max(80).default(""),
          basis: z.enum(["stated", "inferred"]),
          importance: z.number().int().min(1).max(10),
          confidence: z.number().min(0).max(1),
          sourceMessageId: z.string().max(80).nullable().default(null),
          reason: z.string().max(200).default(""),
        }),
        z.object({
          action: z.literal("update"),
          memoryId: z.string().min(1).max(80),
          content: z.string().min(8).max(300),
          category: category.optional(),
          context: z.string().max(80).optional(),
          basis: z.enum(["stated", "inferred"]).optional(),
          importance: z.number().int().min(1).max(10).optional(),
          confidence: z.number().min(0).max(1).optional(),
          sourceMessageId: z.string().max(80).nullable().default(null),
          reason: z.string().max(200).default(""),
        }),
        z.object({
          action: z.literal("archive"),
          memoryId: z.string().min(1).max(80),
          reason: z.string().max(200).default(""),
        }),
      ]),
    )
    .max(12),
});

export type ExtractionResult = z.infer<typeof ExtractionSchema>;
