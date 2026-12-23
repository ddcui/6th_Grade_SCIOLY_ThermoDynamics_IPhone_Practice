# Session record: cloud AI features

Date: 2026-12-22. This summarizes the decisions and changes. The raw transcript is not included.

## Requests
1. Implement cloud AI in the app and ask for what's needed.
2. Scope: generate extra practice questions and grade free-text test corrections. AI tutor deferred. Use the cheapest API, preferably free. Write the proxy. Online-only AI is acceptable. No parental gate.

## Decisions
- Provider: Google Gemini free tier. Claude's API has no free tier. Model is set by `GEMINI_MODEL` in `proxy/wrangler.toml` (default `gemini-flash-latest`). Free-tier model names and limits were not confirmed; check Google AI Studio before deploying.
- Proxy: Cloudflare Worker (free plan) with a KV namespace for quotas. Holds the Gemini key. Limits: 20 requests per device per day, 300 total per day.
- Corrections are stored in a new `correction` table (schema version 2). Extra-practice questions are not saved.
- Device identity: a random per-install UUID, used only for quotas.

## Files changed or added
- `proxy/src/worker.js`, `proxy/wrangler.toml`, `proxy/README.md` (new)
- `Source/AI/CloudAI.swift` (new), `Source/App/AIViews.swift` (new)
- `Source/Storage/Database.swift`: migration 2, `recordCorrection`, load corrections, reset clears them
- `Source/Storage/StudyAPI.swift`: `saveCorrection`
- `Source/Storage/Pilot.swift`: `Correction` type and `Study.corrections`
- `Source/App/HeatLabApp.swift`: helpers made internal; AI views added to Practice and Progress
- `HeatLab.xcodeproj/project.pbxproj`: two new files added to the app target
- `Tests/StorageChecks.swift`: correction checks; version check moved to 3
- `README.md`, `docs/PLAN.md`: online-only AI exception documented

## Verification
- `swift run StorageChecks`: passed.
- `xcodebuild` for the HeatLab scheme, iOS simulator: build succeeded.
- Not verified: the Worker has not been run (Node is not installed) and nothing is deployed.

## Open items
- Create the Gemini key, the KV namespace, and deploy the Worker (steps in `proxy/README.md`).
- Set `CloudAI.baseURL` in `Source/AI/CloudAI.swift` to the deployed URL. It is still a placeholder.
- Test the Worker end to end and the new screens on a simulator.
- Free-tier inputs may be used by Google to improve products. The app sends only question text and the student's correction.
- AI tutor is deferred.
