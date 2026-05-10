# Render 운영 서버 배포 순서

이 서버는 iPhone 앱이 호출하는 음식 분석 API입니다. API 키는 앱에 넣지 말고 Render 환경변수에만 넣습니다.

## 1. GitHub 저장소 준비

Render는 GitHub 저장소에서 코드를 가져와 배포합니다. `LifeCheck` 폴더를 저장소로 올리거나, 기존 저장소에 `LifeCheck` 폴더를 포함하세요.

권장 위치:

```text
LifeCheck/render.yaml
LifeCheck/Backend/server.mjs
LifeCheck/Backend/package.json
```

## 2. Render에서 Blueprint 배포

1. Render에 로그인합니다.
2. `New` -> `Blueprint`를 선택합니다.
3. GitHub 저장소를 연결합니다.
4. `render.yaml` 경로가 `LifeCheck/render.yaml`인지 확인합니다.
5. 서비스 이름은 `lifecheck-analysis`로 생성됩니다.

## 3. 환경변수 입력

Render 서비스의 `Environment` 메뉴에서 아래 값을 넣습니다.

필수:

```text
OPENAI_API_KEY=...
USDA_FDC_API_KEY=...
```

유사 음식 사진까지 켜려면:

```text
GOOGLE_CUSTOM_SEARCH_KEY=...
GOOGLE_CUSTOM_SEARCH_CX=...
```

한국 식품영양 DB까지 켜려면:

```text
MFDS_NUTRITION_API_URL=...
MFDS_NUTRITION_API_KEY=...
```

`LIFE_CHECK_ANALYSIS_TOKEN`은 Blueprint에서 자동 생성되도록 설정했습니다. 앱에서도 같은 토큰을 보내야 운영 서버가 요청을 받습니다.

## 4. 서버 확인

배포가 끝나면 Render가 HTTPS 주소를 줍니다.

예:

```text
https://lifecheck-analysis.onrender.com
```

확인:

```sh
curl https://lifecheck-analysis.onrender.com/health
```

정상 예:

```json
{
  "ok": true,
  "service": "lifecheck-analysis",
  "providers": {
    "vision": true,
    "openaiVision": true,
    "usda": true,
    "googleImages": true,
    "authToken": true
  }
}
```

## 5. iOS 앱에 운영 주소 연결

Xcode Release Build Settings에서 아래 값을 실제 Render 주소로 바꿉니다.

```text
LIFE_CHECK_ANALYSIS_ENDPOINT=https://lifecheck-analysis.onrender.com/analyze-meal
LIFE_CHECK_ANALYSIS_TOKEN=Render에 생성된 토큰
```

Release 앱은 HTTPS 주소만 허용합니다.

## 6. 판매 전 확인

- 실제 iPhone에서 사진 촬영 분석이 되는지 확인합니다.
- `/health`에서 `vision`, `usda`, `googleImages`, `authToken`이 true인지 확인합니다.
- 개인정보 처리방침에 사진 분석 목적, 서버 전송, 장기 저장 여부를 적습니다.
- 영양 정보는 의료 판단이 아니라 식단 관리용 추정값이라고 표시합니다.
