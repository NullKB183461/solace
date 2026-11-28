import { z } from "zod";

const source = z.enum(["journal", "mood", "conversation"]);
const confidence = z.enum(["low", "medium", "high"]);
const str = (max: number) => z.string().max(max);

/** Validated structure of one day's emotional analysis (schemaVersion 1). */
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
});

export type DailyAnalysis = z.infer<typeof DailyAnalysisSchema>;

export type AnalysisStatus =
  | "pending"
  | "processing"
  | "completed"
  | "failed"
  | "no_activity";
