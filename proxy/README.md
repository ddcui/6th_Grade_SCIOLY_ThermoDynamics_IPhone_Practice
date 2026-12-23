# HeatLab AI proxy

A small Cloudflare Worker that calls Google's Gemini API for two features:

- `POST /practice`: writes new multiple-choice questions for the thermodynamics lesson.
- `POST /correction`: grades a student's written test correction as `correct`, `partial` or `incorrect`, with short feedback.

The Gemini key stays on the server. The app sends only the device ID, the question text and the student's own words.

## Cost

- Cloudflare Workers and KV: free plan.
- Gemini: free tier in Google AI Studio, with no card needed. Free limits change, so check the rate-limit page for the model you choose. Do not enable billing on the Google project unless you accept charges.
- Limits in `src/worker.js`: 20 requests per device per UTC day and 300 total per day. The total cap also keeps you inside the free quota.

Device IDs are random values the app creates. A reinstall gets a new ID, so the total cap is the real budget guard.

## Deploy

1. Get a free Gemini API key from Google AI Studio: https://aistudio.google.com/apikey
2. In `proxy/`, run:

        npx wrangler login
        npx wrangler kv namespace create QUOTA

   Paste the printed `id` into `wrangler.toml` in place of `REPLACE_WITH_KV_NAMESPACE_ID`.
3. Store the key as a secret (it is never written to a file):

        npx wrangler secret put GEMINI_API_KEY

4. Deploy:

        npx wrangler deploy

   Wrangler prints a URL such as `https://heatlab-ai.<you>.workers.dev`. Put it in `Source/AI/CloudAI.swift` as `CloudAI.baseURL`.

## Test

    curl -s -X POST https://heatlab-ai.<you>.workers.dev/practice \
      -H 'content-type: application/json' \
      -d '{"device":"test-device-001","count":3,"avoid":[]}'

Errors use JSON bodies such as `{"error":"limit"}` (HTTP 429), `{"error":"invalid_device"}` (400) or `{"error":"upstream"}` (502).
