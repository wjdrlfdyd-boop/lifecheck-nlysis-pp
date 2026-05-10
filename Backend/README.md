# LifeCheck Analysis Backend

Production-style proxy for meal photo analysis. Keep API keys here, never in the iOS app.

## Run locally

```sh
cd LifeCheck/Backend
PORT=8787 npm run dev
```

Then set this Xcode Run environment variable:

```text
LIFE_CHECK_ANALYSIS_ENDPOINT=http://localhost:8787/analyze-meal
```

For a simulator, `localhost` points to the Mac. For a real iPhone on the same network, use the Mac LAN IP, for example:

```text
LIFE_CHECK_ANALYSIS_ENDPOINT=http://192.168.0.10:8787/analyze-meal
```

## Production app connection

The iOS app reads the backend URL in this order:

1. Xcode run environment variable `LIFE_CHECK_ANALYSIS_ENDPOINT`
2. App bundle key `LifeCheckAnalysisEndpoint`

Debug builds default to:

```text
http://localhost:8787/analyze-meal
```

Release builds default to:

```text
https://api.lifecheck.app/analyze-meal
```

Change `LIFE_CHECK_ANALYSIS_ENDPOINT` in the Xcode Release build settings when the real server domain is ready.
Release builds only accept `https` endpoints.

## Server environment variables

```text
OPENAI_API_KEY=...
OPENAI_VISION_MODEL=gpt-4.1-mini
USDA_FDC_API_KEY=...
GOOGLE_CUSTOM_SEARCH_KEY=...
GOOGLE_CUSTOM_SEARCH_CX=...
MFDS_NUTRITION_API_URL=https://apis.data.go.kr/.../getFoodNtrIrdntList
MFDS_NUTRITION_API_KEY=...
LIFE_CHECK_ANALYSIS_TOKEN=choose-a-private-token
MAX_REQUEST_BYTES=8388608
RATE_LIMIT_WINDOW_MS=60000
RATE_LIMIT_MAX=40
```

The backend uses `OPENAI_API_KEY` for actual photo recognition. A custom vision
provider can still be used with `AI_VISION_ENDPOINT` and `AI_VISION_API_KEY` as a
fallback/alternative.

`MFDS_NUTRITION_API_URL` is intentionally configurable because Korean public-data endpoints can differ by dataset/version. The proxy expects a JSON response containing one food item with calorie, carbohydrate, protein, and fat fields; unknown shapes fall back safely.

## Endpoint

`POST /analyze-meal`

Request:

```json
{
  "imageBase64": "...",
  "hint": "식탁 전체",
  "locale": "ko-KR",
  "mealType": "점심",
  "clientVersion": "LifeCheck-iOS"
}
```

Response matches the iOS app DTO:

```json
{
  "selectedCandidateID": "candidate-1",
  "candidates": [],
  "detectedFoods": [],
  "sourceStatuses": [],
  "evidenceSummary": "음식 인식, 영양 DB, 유사 이미지 후보를 서버에서 비교한 추정값입니다.",
  "usedFallback": false
}
```

## Production notes

- Set `LIFE_CHECK_ANALYSIS_TOKEN` in production and send the same value from the app as a bearer token.
- See `DEPLOYMENT.md` for Render/Docker deployment setup.
- See `DEPLOY_RENDER_KO.md` for the Korean step-by-step Render setup.
- After deployment, verify the public server with `npm run check:production -- https://YOUR_SERVER TOKEN`.
- Do not log `imageBase64` or persist meal photos unless the user explicitly saves them.
- Keep rate limiting, request size limits, and provider-specific timeout values conservative.
- Keep nutrition wording as an estimate, not medical advice.
