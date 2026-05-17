# MacBook에서 AI칼로리핏 설치/실행하기

이 프로젝트는 iOS 앱 기반이며, **Mac Catalyst**를 통해 MacBook(macOS)에서 실행할 수 있습니다.

## 1) 준비물
- macOS Sonoma 이상 권장
- Xcode 15 이상
- Apple Developer 로그인(코드사인 필요 시)

## 2) 가장 쉬운 방법 (Xcode 실행)
1. Xcode에서 `LifeCheck.xcodeproj`를 엽니다.
2. 상단 실행 대상(Scheme)에서 `My Mac (Designed for iPad)` 또는 `My Mac`을 선택합니다.
3. `⌘R`로 빌드/실행합니다.

## 3) 터미널로 `.app` 설치본 만들기
아래 스크립트는 Mac Catalyst 아카이브를 만든 뒤, 실행 가능한 `.app` 파일을 추출합니다.

```bash
./scripts/build-mac-app.sh Release
```

생성 결과:
- `build/export/LifeCheck.app`

실행:
```bash
open build/export/LifeCheck.app
```

## 4) 배포용 아카이브
1. Xcode 메뉴 `Product > Archive`
2. Organizer에서 `Distribute App`
3. 개발/사내 배포/공증(Notarization) 절차에 맞춰 배포

## 5) 주의사항
- 카메라 기능은 Mac 환경에서 동작 제약이 있을 수 있습니다.
- 분석 API 주소는 빌드 설정의 `LIFE_CHECK_ANALYSIS_ENDPOINT` 값을 사용합니다.
- 본 저장소의 Linux 컨테이너에서는 Xcode 빌드를 실행할 수 없고, 반드시 Mac에서 실행해야 합니다.
