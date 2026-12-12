import { z } from "zod";

const source = z.enum(["journal", "mood", "conversation"]);
const confidence = z.enum(["low", "medium", "high"]);
const str = (max: number) => z.string().max(max);

/** Speaks to the person ("you", "your"). */
const ADDRESSES_YOU = /\byou(?:r|rs|rself|'re|'ve|'ll|'d)?\b/i;
/**
 * Talks about the person as someone else. Kept narrow on purpose: words
 * like "the client" or "this person" can be people in their day.
 */
const ABOUT_THEM = /\bthe user\b/i;

/**
 * One part of the Daily Reflection the person reads. Must speak to them
 * directly; a part written about them gets sent back to the model with
 * this message to fix.
 */
const reflectionPart = (max: number) =>
  z
    .string()
    .trim()
    .min(1)
    .max(max)
    .refine((s) => ADDRESSES_YOU.test(s) && !ABOUT_THEM.test(s), {
      message:
        'speak to the person directly as "you" and "your"; never call them "the user" or describe them in the third person',
    });

/**
 * The Daily Reflection shown in the Mood section: a second-person
 * assessment of the day, like a psychologist talking it through with the
 * person. Parts without enough evidence are null rather than invented.
 */
export const ReflectionSchema = z.object({
  assessment: reflectionPart(600),
  patterns: reflectionPart(600).nullable().default(null),
  interpretation: reflectionPart(600).nullable().default(null),
  insight: reflectionPart(450).nullable().default(null),
  guidance: reflectionPart(500),
});

export type Reflection = z.infer<typeof ReflectionSchema>;

/** Order the reflection's parts are read in. */
export const REFLECTION_PARTS = ["assessment", "patterns", "interpretation", "insight", "guidance"] as const;

/**
 * Validated structure of one day's emotional analysis. schemaVersion 2
 * added `reflection`; everything else is unchanged from version 1 and is
 * written about the person (it is read by other parts of the app, such as
 * Alex's context, not shown as the reflection).
 */
export const ANALYSIS_SCHEMA_VERSION = 2;

export const DailyAnalysisSchema = z.object({
  hasMeaningfulContent: z.boolean(),
  overview: str(900),
  moodSummary: z.object({
    recordedMoods: z.array(z.object({ label: str(40), score: z.number().min(1).max(5).nullable(), note: str(200).default("") })).max(10).default([]),
    averageScore: z.number().min(1).max(5).nullable(),
    trajectory: z.enum(["improving", "declining", "stable", "mixed", "insufficient_data"]),
  }),
  explicitEmotions: z
    .array(z.object({ emotion: str(40), evidence: str(240), source }))
    .max(12)
    .default([]),
  describedEvents: z
    .array(z.object({ event: str(240), source }))
    .max(12)
    .default([]),
  themes: z
    .array(z.object({ theme: str(60), description: str(300), sources: z.array(source).max(3).default([]) }))
    .max(8)
    .default([]),
  possiblePatterns: z
    .array(z.object({ pattern: str(240), evidence: str(300), confidence }))
    .max(6)
    .default([]),
  potentialTriggers: z
    .array(z.object({ trigger: str(160), linkedEmotion: str(60), evidence: str(300), confidence }))
    .max(6)
    .default([]),
  positiveDevelopments: z
    .array(z.object({ description: str(240), evidence: str(300) }))
    .max(6)
    .default([]),
  challenges: z
    .array(z.object({ description: str(240), evidence: str(300) }))
    .max(6)
    .default([]),
  areasOfConcern: z
    .array(z.object({ description: str(240), severity: z.enum(["low", "moderate", "high"]), evidence: str(300) }))
    .max(5)
    .default([]),
  uncertainInterpretations: z
    .array(z.object({ interpretation: str(240), whyUncertain: str(240) }))
    .max(6)
    .default([]),
  insufficientEvidenceNotes: z.array(str(240)).max(6).default([]),
  comparisonWithRecentDays: str(500).nullable().default(null),
  riskFlags: z.object({
    selfHarmOrCrisisMentioned: z.boolean(),
    notes: str(300).default(""),
  }),
  keywords: z.array(str(40)).max(15).default([]),
  reflection: ReflectionSchema,
});

export type DailyAnalysis = z.infer<typeof DailyAnalysisSchema>;

export type AnalysisStatus =
  | "pending"
  | "processing"
  | "completed"
  | "failed"
  | "no_activity";
