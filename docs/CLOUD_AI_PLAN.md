# Cloud AI plan: free.ai provider

## What the docs say (checked 2026-12-31)

- Base URL `https://api.free.ai/v1`, chat endpoint `POST /v1/chat/`, Bearer auth, JSON body with `model` and `messages`. Response text is at `choices[0].message.content`, mirroring the OpenAI shape.
- Models are selected by an id string such as `qwen7b`. No `auto` model is documented. No JSON mode or `response_format` parameter is documented.
- Free accounts get 30,000 self-hosted tokens a day. External models use purchased tokens.
- The gateway currently calls `/v1/chat/completions` with model `auto`. That path and model are not documented, so free.ai requests likely fail.

## Steps

1. **Fix the endpoint and model.** Call `POST /v1/chat/`. Read the model from `FREE_AI_MODEL`, defaulting to `qwen7b`, the documented id. The app never sees the model name.
2. **Tolerate wrapped JSON.** Without a documented JSON mode, strip Markdown code fences and parse the first JSON object. Keep all existing content validation in place.
3. **Keep the health check honest.** `/health` calls `GET /v1/models`, which is not documented. Leave it in place and mark it unverified until a live key confirms it.
4. **Tests.** Update the free.ai tests to expect `/v1/chat/` and the configured model. Add tests for fenced JSON, bare JSON and non-JSON replies.
5. **Docs.** Fix the README cloud section and list `FREE_AI_MODEL`. Record the unverified items.
6. **Verify.** Gateway tests, storage checks and the iOS build. Live calls need a free.ai key, which isn't available here.

## Not in this change

- Choosing a larger model. The catalog ids don't match the slugs, so a bigger model needs a live check first.
- Any app-side change. The app's request and response formats are unchanged.
