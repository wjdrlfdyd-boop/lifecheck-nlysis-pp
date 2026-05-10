# LifeCheck Production Server

The App Store build must call a public HTTPS backend. Do not ship `localhost`.

## Recommended first deployment

Use a small Node web service on Render, Railway, Fly.io, or a similar host.

1. Create a new web service from `LifeCheck/Backend`.
2. Use Node 20 or deploy with the included `Dockerfile`.
3. Set the environment variables from `.env.example`.
4. Confirm:

```sh
curl https://YOUR_DOMAIN/health
curl https://YOUR_DOMAIN/analyze-meal
```

5. In Xcode Release build settings, change:

```text
LIFE_CHECK_ANALYSIS_ENDPOINT=https://YOUR_DOMAIN/analyze-meal
```

The current project uses `https://api.lifecheck.app/analyze-meal` as the release placeholder.

## Required production variables

```text
USDA_FDC_API_KEY=...
```

For a better product result, also set:

```text
OPENAI_API_KEY=...
OPENAI_VISION_MODEL=gpt-4.1-mini
GOOGLE_CUSTOM_SEARCH_KEY=...
GOOGLE_CUSTOM_SEARCH_CX=...
MFDS_NUTRITION_API_URL=...
MFDS_NUTRITION_API_KEY=...
```

`OPENAI_API_KEY` lets the backend analyze the actual meal photo. The app never
receives this key. The server sends the photo to OpenAI's vision-capable
Responses API, receives a food list with estimated one-person portions, then
matches nutrition and similar image candidates.

If you want to use a different vision provider later, set these instead:

```text
AI_VISION_ENDPOINT=...
AI_VISION_API_KEY=...
```

## Security note

`LIFE_CHECK_ANALYSIS_TOKEN` is a basic gate, not strong App Store-grade abuse protection
because app binaries can be inspected. Before paid launch, add App Attest, account auth, or
edge-level abuse protection.

Never log or persist `imageBase64` unless the user explicitly chooses cloud history.
