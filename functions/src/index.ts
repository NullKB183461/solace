/**
 * Solace Cloud Functions entry point.
 *
 * Callable (auth required):
 *   sendAlexMessage    Alex reply with short-term, long-term and daily context
 *   getDailyQuote      24-hour daily reflection quote (API Ninjas)
 *   deleteConversation recursive delete of one conversation
 *   deleteMyData       delete content or the whole account's data
 *   updateMyMemory     correct / archive a memory
 *   deleteMyMemory     permanently delete a memory
 *   syncMyAnalysis     catch up an overdue daily analysis (app open)
 * Triggers:
 *   onAlexReplyCreated   async memory extraction, rolling summary, title
 *   onUserProfileWritten keeps the daily-analysis schedule in sync
 * Scheduled:
 *   runDailyAnalyses     hourly; analyses each user's previous local day
 */
export { sendAlexMessage } from "./alex/chat";
export { onAlexReplyCreated } from "./alex/pipeline";
export { getDailyQuote } from "./quotes/dailyQuote";
export { runDailyAnalyses, onUserProfileWritten, syncMyAnalysis } from "./analysis/scheduler";
export {
  deleteConversation,
  deleteMyData,
  updateMyMemory,
  deleteMyMemory,
} from "./account/data";
