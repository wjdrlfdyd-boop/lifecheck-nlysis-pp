import Foundation
import SwiftData
import SwiftUI

@Model
final class MealLog {
    var id: UUID
    var mealName: String
    var mealType: String
    var day: Date
    var calories: Double
    var carbs: Double
    var protein: Double
    var fat: Double
    var ingredients: String
    var seasonings: String
    var sourceSummary: String
    var imageData: Data?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        mealName: String,
        mealType: MealType,
        day: Date = .now,
        calories: Double,
        carbs: Double,
        protein: Double,
        fat: Double,
        ingredients: String,
        seasonings: String,
        sourceSummary: String,
        imageData: Data? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.mealName = mealName
        self.mealType = mealType.rawValue
        self.day = Calendar.current.startOfDay(for: day)
        self.calories = calories
        self.carbs = carbs
        self.protein = protein
        self.fat = fat
        self.ingredients = ingredients
        self.seasonings = seasonings
        self.sourceSummary = sourceSummary
        self.imageData = imageData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

@Model
final class NutritionGoal {
    var id: UUID
    var currentWeight: Double
    var targetWeight: Double
    var dailyCalories: Double
    var dailyCarbs: Double
    var dailyProtein: Double
    var dailyFat: Double
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        currentWeight: Double = 72,
        targetWeight: Double = 68,
        dailyCalories: Double = 1800,
        dailyCarbs: Double = 210,
        dailyProtein: Double = 110,
        dailyFat: Double = 55,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.currentWeight = currentWeight
        self.targetWeight = targetWeight
        self.dailyCalories = dailyCalories
        self.dailyCarbs = dailyCarbs
        self.dailyProtein = dailyProtein
        self.dailyFat = dailyFat
        self.updatedAt = updatedAt
    }
}

@Model
final class ExerciseChoice {
    var id: UUID
    var day: Date
    var title: String
    var minutes: Int
    var caloriesBurned: Double
    var note: String
    var isCompleted: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        day: Date = .now,
        title: String,
        minutes: Int,
        caloriesBurned: Double,
        note: String,
        isCompleted: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.day = Calendar.current.startOfDay(for: day)
        self.title = title
        self.minutes = minutes
        self.caloriesBurned = caloriesBurned
        self.note = note
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }
}

enum MealType: String, CaseIterable, Identifiable {
    case breakfast = "아침"
    case lunch = "점심"
    case dinner = "저녁"
    case snack = "간식"

    var id: String { rawValue }
}

struct FoodAnalysisResult {
    let mealName: String
    let calories: Double
    let carbs: Double
    let protein: Double
    let fat: Double
    let ingredients: String
    let seasonings: String
    let sourceSummary: String
    var dishBreakdown: [DishEstimate] = []
}

struct DishEstimate: Identifiable {
    let id: UUID
    let name: String
    let portion: String
    let calories: Double
    let carbs: Double
    let protein: Double
    let fat: Double

    init(
        id: UUID = UUID(),
        name: String,
        portion: String,
        calories: Double,
        carbs: Double,
        protein: Double,
        fat: Double
    ) {
        self.id = id
        self.name = name
        self.portion = portion
        self.calories = calories
        self.carbs = carbs
        self.protein = protein
        self.fat = fat
    }
}

struct FoodMatchCandidate: Identifiable {
    let id = UUID()
    let backendID: String?
    let title: String
    let subtitle: String
    let confidence: Double
    let verificationStatus: String
    let verificationNote: String?
    let imageURL: URL?
    let result: FoodAnalysisResult

    init(
        backendID: String? = nil,
        title: String,
        subtitle: String,
        confidence: Double,
        verificationStatus: String = "review",
        verificationNote: String? = nil,
        imageURL: URL?,
        result: FoodAnalysisResult
    ) {
        self.backendID = backendID
        self.title = title
        self.subtitle = subtitle
        self.confidence = confidence
        self.verificationStatus = verificationStatus
        self.verificationNote = verificationNote
        self.imageURL = imageURL
        self.result = result
    }

    var isConfident: Bool {
        verificationStatus == "confident"
    }
}

enum FoodCuisine {
    static func label(for foodName: String) -> String {
        let lower = foodName.lowercased()
        if lower.contains("비빔밥") || lower.contains("한식") || lower.contains("김치") || lower.contains("불고기") || lower.contains("상차림") || lower.contains("밥") || lower.contains("국") || lower.contains("찌개") || lower.contains("반찬") || lower.contains("김") || lower.contains("콩나물") || lower.contains("나물") || lower.contains("삼겹살") || lower.contains("장조림") || lower.contains("계란말이") || lower.contains("떡볶이") || lower.contains("김밥") {
            return "한식"
        }
        if FoodBeverage.isDrink(lower) {
            return "음료"
        }
        if lower.contains("라멘") || lower.contains("초밥") || lower.contains("스시") || lower.contains("돈카츠") || lower.contains("우동") {
            return "일식"
        }
        if lower.contains("피자") || lower.contains("파스타") || lower.contains("버거") || lower.contains("스테이크") || lower.contains("샐러드") {
            return "양식"
        }
        if lower.contains("짜장") || lower.contains("볶음밥") || lower.contains("마파") || lower.contains("탕수") {
            return "중식"
        }
        if lower.contains("팟타이") || lower.contains("쌀국수") || lower.contains("포 ") || lower.contains("커리") {
            return "동남아"
        }
        if lower.contains("타코") || lower.contains("케밥") || lower.contains("브리또") {
            return "세계 음식"
        }
        return "기타"
    }
}

enum FoodBeverage {
    static func isDrink(_ text: String) -> Bool {
        text.contains("음료") ||
        text.contains("콜라") ||
        text.contains("사이다") ||
        text.contains("주스") ||
        text.contains("쥬스") ||
        text.contains("커피") ||
        text.contains("아메리카노") ||
        text.contains("라떼") ||
        text.contains("우유") ||
        text.contains("제로")
    }

    static func displayName(for text: String) -> String {
        if text.contains("제로") { return "제로 음료" }
        if text.contains("콜라") { return "콜라" }
        if text.contains("사이다") { return "사이다" }
        if text.contains("주스") || text.contains("쥬스") { return "과일 주스" }
        if text.contains("라떼") { return "라떼" }
        if text.contains("커피") || text.contains("아메리카노") { return "아메리카노" }
        if text.contains("우유") { return "우유" }
        return "음료"
    }

    static func englishQuery(for text: String) -> String {
        if text.contains("제로") { return "zero calorie soda" }
        if text.contains("콜라") { return "cola" }
        if text.contains("사이다") { return "lemon lime soda" }
        if text.contains("주스") || text.contains("쥬스") { return "fruit juice" }
        if text.contains("라떼") { return "caffe latte" }
        if text.contains("커피") || text.contains("아메리카노") { return "black coffee" }
        if text.contains("우유") { return "milk" }
        return "drink"
    }

    static func nutrition(for text: String, fallbackTitle: String) -> FoodAnalysisResult {
        if text.contains("제로") {
            return FoodAnalysisResult(mealName: "제로 음료", calories: 5, carbs: 1, protein: 0, fat: 0, ingredients: "탄산수, 감미료", seasonings: "무설탕 음료 기준", sourceSummary: "제로 음료 1캔 기준 추정값입니다.")
        }
        if text.contains("커피") || text.contains("아메리카노") {
            return FoodAnalysisResult(mealName: "아메리카노", calories: 10, carbs: 2, protein: 0, fat: 0, ingredients: "커피, 물", seasonings: "시럽 없음 기준", sourceSummary: "아메리카노 1잔 기준 추정값입니다.")
        }
        if text.contains("라떼") {
            return FoodAnalysisResult(mealName: "라떼", calories: 180, carbs: 18, protein: 9, fat: 7, ingredients: "우유, 에스프레소", seasonings: "시럽 없음 기준", sourceSummary: "라떼 1잔 기준 추정값입니다.")
        }
        if text.contains("우유") {
            return FoodAnalysisResult(mealName: "우유", calories: 130, carbs: 10, protein: 7, fat: 7, ingredients: "우유", seasonings: "일반 우유 기준", sourceSummary: "우유 1컵 기준 추정값입니다.")
        }
        if text.contains("주스") || text.contains("쥬스") {
            return FoodAnalysisResult(mealName: "과일 주스", calories: 120, carbs: 28, protein: 1, fat: 0, ingredients: "과일 주스", seasonings: "가당 여부에 따라 차이", sourceSummary: "과일 주스 1컵 기준 추정값입니다.")
        }
        if text.contains("사이다") {
            return FoodAnalysisResult(mealName: "사이다", calories: 150, carbs: 38, protein: 0, fat: 0, ingredients: "탄산수, 당류", seasonings: "일반 탄산음료 기준", sourceSummary: "사이다 1캔 기준 추정값입니다.")
        }
        if text.contains("콜라") {
            return FoodAnalysisResult(mealName: "콜라", calories: 140, carbs: 39, protein: 0, fat: 0, ingredients: "탄산수, 당류", seasonings: "일반 탄산음료 기준", sourceSummary: "콜라 1캔 기준 추정값입니다.")
        }
        return FoodAnalysisResult(mealName: fallbackTitle, calories: 95, carbs: 24, protein: 0, fat: 0, ingredients: "음료", seasonings: "당류 포함 가능", sourceSummary: "음료 1컵 기준 추정값입니다.")
    }
}

struct MealAnalysisResult {
    let selectedCandidate: FoodMatchCandidate
    let candidates: [FoodMatchCandidate]
    let detectedFoods: [RecognizedFood]
    let sourceStatuses: [MealAnalysisSourceStatus]
    let evidenceSummary: String
    let usedFallback: Bool
}

struct MealAnalysisSourceStatus: Identifiable {
    enum State {
        case live
        case fallback
        case failed
    }

    let id: String
    let title: String
    let message: String
    let state: State

    var isFallbackOrFailure: Bool {
        state != .live
    }
}

struct VisionRecognitionResult {
    let foods: [RecognizedFood]
    let sourceStatus: MealAnalysisSourceStatus
}

struct RecognizedFood: Identifiable {
    let id = UUID()
    let name: String
    let portion: String
    let confidence: Double
}

enum MealAnalysisError: LocalizedError {
    case visionFailed
    case nutritionSearchFailed
    case imageSearchFailed
    case analysisTimedOut
    case analysisServerUnavailable

    var errorDescription: String? {
        switch self {
        case .visionFailed: "AI 분석 실패"
        case .nutritionSearchFailed: "영양 DB 검색 실패"
        case .imageSearchFailed: "이미지 검색 실패"
        case .analysisTimedOut: "분석 시간이 길어졌어요"
        case .analysisServerUnavailable: "분석 서버 연결 실패"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .visionFailed:
            "사진이 너무 어둡거나 음식이 선명하지 않아요. 다시 촬영해보세요."
        case .nutritionSearchFailed:
            "음식명은 찾았지만 영양 DB 응답이 불안정해요. 잠시 후 다시 시도하세요."
        case .imageSearchFailed:
            "유사 사진 검색이 지연되고 있어요. 앱 내 후보로 먼저 확인할 수 있습니다."
        case .analysisTimedOut:
            "네트워크 응답이 늦어졌어요. 다시 분석하거나 앱 내 기준값으로 먼저 기록할 수 있습니다."
        case .analysisServerUnavailable:
            "분석 서버 주소를 설정하거나 잠시 후 다시 시도하세요. 실제 서비스에서는 서버가 외부 연결 정보와 영양 DB 검색을 안전하게 처리합니다."
        }
    }
}

struct ExerciseRecommendation: Identifiable {
    let id = UUID()
    let title: String
    let minutes: Int
    let caloriesBurned: Double
    let caloriesPerMinute: Double
    let note: String
}

struct MealAnalysisService {
    private let backendClient = ProductionMealAnalysisClient()
    private let recognizer = VisionFoodRecognizer()
    private let nutritionClient = NutritionSearchClient()
    private let imageClient = SimilarImageSearchClient()

    func analyze(imageData: Data?, hint: String) async throws -> MealAnalysisResult {
        if backendClient.isConfigured {
            do {
                return try await backendClient.analyze(imageData: imageData, hint: hint)
            } catch {
                #if DEBUG
                let fallback = try await analyzeWithDevelopmentProviders(imageData: imageData, hint: hint)
                return fallback.addingStatus(
                        .init(
                            id: "backend",
                            title: "분석 서버",
                            message: "서버 응답이 불안정해 앱 내 1인분 기준으로 임시 보완했어요.",
                            state: .failed
                        )
                )
                #else
                throw MealAnalysisError.analysisServerUnavailable
                #endif
            }
        }

        #if DEBUG
        return try await analyzeWithDevelopmentProviders(imageData: imageData, hint: hint)
        #else
        throw MealAnalysisError.analysisServerUnavailable
        #endif
    }

    private func analyzeWithDevelopmentProviders(imageData: Data?, hint: String) async throws -> MealAnalysisResult {
        let visionResult = try await recognizer.recognize(imageData: imageData, hint: hint)
        let recognizedFoods = visionResult.foods
        let primaryName = recognizedFoods.first?.name ?? "식탁 전체"
        var candidates = NutritionAnalyzer.candidates(foodName: primaryName)
        var sourceStatuses: [MealAnalysisSourceStatus] = [visionResult.sourceStatus]

        if nutritionClient.hasAPIKey {
            do {
                if let usdaResult = try await nutritionClient.searchBestMatch(for: primaryName) {
                    candidates = candidates.enumerated().map { index, candidate in
                        guard index == 0 else { return candidate }
	                        return FoodMatchCandidate(
	                            title: usdaResult.mealName,
	                            subtitle: "USDA 영양 DB에서 가장 가까운 결과",
	                            confidence: candidate.confidence,
                                verificationStatus: candidate.verificationStatus,
                                verificationNote: candidate.verificationNote,
	                            imageURL: candidate.imageURL,
	                            result: usdaResult
	                        )
                    }
                    sourceStatuses.append(.init(id: "nutrition", title: "영양 DB", message: "USDA FoodData Central에서 가장 가까운 영양값을 확인했어요.", state: .live))
                } else {
                    sourceStatuses.append(.init(id: "nutrition", title: "영양 DB", message: "가까운 항목을 찾지 못해 앱 내 1인분 기준으로 계산했어요.", state: .fallback))
                }
            } catch {
                sourceStatuses.append(.init(id: "nutrition", title: "영양 DB", message: "영양 DB 응답이 불안정해 앱 내 기준값으로 보완했어요.", state: .failed))
            }
        } else {
            sourceStatuses.append(.init(id: "nutrition", title: "영양 DB", message: "영양 DB 연결이 없어 앱 내 1인분 기준으로 계산했어요.", state: .fallback))
        }

        if imageClient.hasAPIKey {
            do {
                if let imageURLs = try await imageClient.searchImages(for: primaryName), !imageURLs.isEmpty {
                    candidates = candidates.enumerated().map { index, candidate in
	                        FoodMatchCandidate(
	                            title: candidate.title,
	                            subtitle: index == 0 ? "AI가 자동 선택한 후보" : "비슷한 음식 후보",
	                            confidence: candidate.confidence,
                                verificationStatus: candidate.verificationStatus,
                                verificationNote: candidate.verificationNote,
	                            imageURL: imageURLs.indices.contains(index) ? imageURLs[index] : candidate.imageURL,
	                            result: normalizedResult(candidate.result)
	                        )
                    }
                    sourceStatuses.append(.init(id: "images", title: "유사 이미지", message: "음식명으로 비슷한 웹 사진을 찾아 후보에 연결했어요.", state: .live))
                } else {
                    candidates = attachFallbackImages(to: candidates)
                    sourceStatuses.append(.init(id: "images", title: "유사 이미지", message: "비슷한 웹 사진이 부족해 앱 내 대표 사진으로 보여줘요.", state: .fallback))
                }
            } catch {
                candidates = attachFallbackImages(to: candidates)
                sourceStatuses.append(.init(id: "images", title: "유사 이미지", message: "이미지 검색이 지연되어 앱 내 대표 사진으로 보완했어요.", state: .failed))
            }
        } else {
            candidates = attachFallbackImages(to: candidates)
            sourceStatuses.append(.init(id: "images", title: "유사 이미지", message: "이미지 검색 연결이 없어 앱 내 대표 사진 4개로 후보를 보여줘요.", state: .fallback))
        }

        guard let selected = candidates.first else {
            throw MealAnalysisError.nutritionSearchFailed
        }

        return MealAnalysisResult(
            selectedCandidate: selected,
            candidates: Array(candidates.prefix(4)),
            detectedFoods: recognizedFoods,
            sourceStatuses: sourceStatuses,
            evidenceSummary: evidenceSummary(sourceStatuses: sourceStatuses),
            usedFallback: sourceStatuses.contains { $0.isFallbackOrFailure }
        )
    }

    private func attachFallbackImages(to candidates: [FoodMatchCandidate]) -> [FoodMatchCandidate] {
        candidates.enumerated().map { index, candidate in
            FoodMatchCandidate(
                title: candidate.title,
                subtitle: index == 0 ? "AI가 자동 선택한 후보" : "비슷한 음식 후보",
                confidence: candidate.confidence,
                verificationStatus: candidate.verificationStatus,
                verificationNote: candidate.verificationNote,
                imageURL: candidate.imageURL,
                result: normalizedResult(candidate.result)
            )
        }
    }

    private func normalizedResult(_ result: FoodAnalysisResult) -> FoodAnalysisResult {
        FoodAnalysisResult(
            mealName: result.mealName,
            calories: result.calories,
            carbs: result.carbs,
            protein: result.protein,
            fat: result.fat,
            ingredients: result.ingredients,
            seasonings: result.seasonings,
            sourceSummary: result.dishBreakdown.isEmpty ? "음식 사진과 영양 DB 기준을 함께 참고한 1인분 추정값입니다." : "식탁 사진을 여러 음식으로 나누고 평균 1인분 기준으로 합산했습니다.",
            dishBreakdown: result.dishBreakdown
        )
    }

    private func evidenceSummary(sourceStatuses: [MealAnalysisSourceStatus]) -> String {
        let liveCount = sourceStatuses.filter { $0.state == .live }.count
        if liveCount == sourceStatuses.count {
            return "AI 분석, 영양 DB, 유사 이미지 검색을 함께 확인했습니다."
        }
        if liveCount > 0 {
            return "연결 가능한 검색 결과를 우선 반영하고, 부족한 항목은 앱 내 기준값으로 보완했어요."
        }
        return "현재 환경에서는 앱 내 음식 기준값으로 분석 흐름을 미리 보여줍니다."
    }
}

extension MealAnalysisResult {
    func addingStatus(_ status: MealAnalysisSourceStatus) -> MealAnalysisResult {
        MealAnalysisResult(
            selectedCandidate: selectedCandidate,
            candidates: candidates,
            detectedFoods: detectedFoods,
            sourceStatuses: [status] + sourceStatuses,
            evidenceSummary: evidenceSummary,
            usedFallback: true
        )
    }
}

struct ProductionMealAnalysisClient {
    private var endpoint: URL? {
        let base = Self.configValue(environmentKey: "LIFE_CHECK_ANALYSIS_ENDPOINT", bundleKey: "LifeCheckAnalysisEndpoint") ?? Self.defaultEndpoint
        guard var components = URLComponents(string: base) else {
            return nil
        }
        if components.path.isEmpty || components.path == "/" {
            components.path = "/analyze-meal"
        }
        #if !DEBUG
        guard components.scheme == "https" else {
            return nil
        }
        #endif
        return components.url
    }

    var isConfigured: Bool {
        endpoint != nil
    }

    private var analysisToken: String? {
        Self.configValue(environmentKey: "LIFE_CHECK_ANALYSIS_TOKEN", bundleKey: "LifeCheckAnalysisToken")
    }

    private static var defaultEndpoint: String {
        #if DEBUG
        return "http://localhost:8787/analyze-meal"
        #else
        return "https://api.lifecheck.app/analyze-meal"
        #endif
    }

    private static func configValue(environmentKey: String, bundleKey: String) -> String? {
        let environmentValue = ProcessInfo.processInfo.environment[environmentKey]?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let environmentValue, !environmentValue.isEmpty {
            return environmentValue
        }
        let bundleValue = Bundle.main.object(forInfoDictionaryKey: bundleKey) as? String
        let trimmedBundleValue = bundleValue?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trimmedBundleValue,
              !trimmedBundleValue.isEmpty,
              !trimmedBundleValue.contains("YOUR_") else {
            return nil
        }
        return trimmedBundleValue
    }

    func analyze(imageData: Data?, hint: String) async throws -> MealAnalysisResult {
        guard let endpoint else {
            throw MealAnalysisError.analysisServerUnavailable
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 14
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let analysisToken, !analysisToken.isEmpty {
            request.setValue("Bearer \(analysisToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(
            MealAnalysisRequestPayload(
                imageBase64: imageData?.base64EncodedString() ?? "",
                hint: hint,
                locale: "ko-KR",
                mealType: nil,
                clientVersion: "LifeCheck-iOS"
            )
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MealAnalysisError.analysisServerUnavailable
        }
        return try JSONDecoder().decode(MealAnalysisResponsePayload.self, from: data).domainResult
    }
}

struct VisionFoodRecognizer {
    private var endpoint: URL? {
        ProcessInfo.processInfo.environment["AI_VISION_ENDPOINT"].flatMap(URL.init(string:))
    }

    private var apiKey: String? {
        ProcessInfo.processInfo.environment["AI_VISION_API_KEY"]
    }

    func recognize(imageData: Data?, hint: String) async throws -> VisionRecognitionResult {
        guard imageData != nil || !hint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw MealAnalysisError.visionFailed
        }

        if let endpoint, let apiKey, let imageData {
            do {
                let foods = try await requestRemoteRecognition(endpoint: endpoint, apiKey: apiKey, imageData: imageData, hint: hint)
                if !foods.isEmpty {
                    return VisionRecognitionResult(
                        foods: foods,
                        sourceStatus: .init(id: "vision", title: "AI 분석", message: "촬영 사진에서 음식 후보와 1인분 구성을 추론했어요.", state: .live)
                    )
                }
            } catch {
                return VisionRecognitionResult(
                    foods: localRecognition(hint: hint),
                    sourceStatus: .init(id: "vision", title: "AI 분석", message: "AI 응답 형식이 맞지 않아 앱 내 음식 추정으로 보완했어요.", state: .failed)
                )
            }
        }

        try await Task.sleep(nanoseconds: 250_000_000)
        return VisionRecognitionResult(
            foods: localRecognition(hint: hint),
            sourceStatus: .init(
                id: "vision",
                title: "AI 분석",
                message: imageData == nil ? "촬영 사진 대신 음식 힌트를 기준으로 분석했어요." : "AI 연결 정보가 없어 앱 내 음식 기준으로 분석했어요.",
                state: .fallback
            )
        )
    }

    private func requestRemoteRecognition(endpoint: URL, apiKey: String, imageData: Data, hint: String) async throws -> [RecognizedFood] {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 7
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "imageBase64": imageData.base64EncodedString(),
            "hint": hint,
            "locale": "ko-KR",
            "task": "food_detection"
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MealAnalysisError.visionFailed
        }
        return try JSONDecoder().decode(VisionFoodResponse.self, from: data).recognizedFoods
    }

    private func localRecognition(hint: String) -> [RecognizedFood] {
        let query = hint.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = query.isEmpty ? "식탁 전체" : query
        let lower = normalized.lowercased()

        if lower.contains("식탁") || lower.contains("전체") || lower.contains("상차림") {
            return [
                RecognizedFood(name: "한식 1인 상차림", portion: "평균 1인분", confidence: 0.91),
                RecognizedFood(name: "밥", portion: "2/3~1공기", confidence: 0.86),
                RecognizedFood(name: "국 또는 찌개", portion: "1/2~1그릇", confidence: 0.80),
                RecognizedFood(name: "김치", portion: "작은 접시", confidence: 0.77),
                RecognizedFood(name: "김", portion: "3~5장", confidence: 0.73),
                RecognizedFood(name: "콩나물무침", portion: "작은 접시", confidence: 0.70),
                RecognizedFood(name: "나물류", portion: "작은 접시", confidence: 0.66),
                RecognizedFood(name: "삼겹살", portion: "4~6점", confidence: 0.64),
                RecognizedFood(name: "음료", portion: "1컵 또는 1캔", confidence: 0.58),
                RecognizedFood(name: "장조림", portion: "4~5조각", confidence: 0.72),
                RecognizedFood(name: "계란말이", portion: "3조각", confidence: 0.70)
            ]
        }
        if FoodBeverage.isDrink(lower) {
            return [
                RecognizedFood(name: FoodBeverage.displayName(for: lower), portion: "1컵 또는 1캔", confidence: 0.82)
            ]
        }

        return [
            RecognizedFood(name: normalized, portion: "평균 1인분", confidence: 0.88)
        ]
    }
}

private struct VisionFoodResponse: Decodable {
    let foods: [VisionFoodItem]?
    let detectedFoods: [VisionFoodItem]?
    let foodName: String?
    let confidence: Double?

    var recognizedFoods: [RecognizedFood] {
        let items = foods ?? detectedFoods ?? []
        let mapped = items.compactMap { item -> RecognizedFood? in
            guard let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
                return nil
            }
            return RecognizedFood(
                name: name,
                portion: item.portion ?? "평균 1인분",
                confidence: min(max(item.confidence ?? 0.84, 0.1), 1)
            )
        }
        if !mapped.isEmpty {
            return mapped
        }
        if let foodName, !foodName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return [
                RecognizedFood(
                    name: foodName,
                    portion: "평균 1인분",
                    confidence: min(max(confidence ?? 0.84, 0.1), 1)
                )
            ]
        }
        return []
    }
}

private struct VisionFoodItem: Decodable {
    let name: String?
    let portion: String?
    let confidence: Double?
}

private struct MealAnalysisRequestPayload: Encodable {
    let imageBase64: String
    let hint: String
    let locale: String
    let mealType: String?
    let clientVersion: String
}

private struct MealAnalysisResponsePayload: Decodable {
    let selectedCandidateID: String?
    let candidates: [CandidatePayload]
    let detectedFoods: [RecognizedFoodPayload]
    let sourceStatuses: [SourceStatusPayload]
    let evidenceSummary: String
    let usedFallback: Bool

    var domainResult: MealAnalysisResult {
        let mappedCandidates = candidates.map(\.domainCandidate)
        let selected = mappedCandidates.first { $0.backendID == selectedCandidateID } ?? mappedCandidates.first
        let fallbackCandidate = NutritionAnalyzer.candidates(foodName: detectedFoods.first?.name ?? "식탁 전체").first!
        return MealAnalysisResult(
            selectedCandidate: selected ?? fallbackCandidate,
            candidates: Array((mappedCandidates.isEmpty ? [fallbackCandidate] : mappedCandidates).prefix(4)),
            detectedFoods: detectedFoods.map(\.domainFood),
            sourceStatuses: sourceStatuses.map(\.domainStatus),
            evidenceSummary: evidenceSummary,
            usedFallback: usedFallback
        )
    }
}

private struct CandidatePayload: Decodable {
    let id: String?
    let title: String
    let subtitle: String?
    let confidence: Double
    let verificationStatus: String?
    let verificationNote: String?
    let imageURL: String?
    let nutrition: NutritionPayload

    var domainCandidate: FoodMatchCandidate {
        FoodMatchCandidate(
            backendID: id,
            title: title,
            subtitle: subtitle ?? "\(FoodCuisine.label(for: title)) · 분석 서버 후보",
            confidence: min(max(confidence, 0.1), 1),
            verificationStatus: verificationStatus ?? "review",
            verificationNote: verificationNote,
            imageURL: imageURL.flatMap(URL.init(string:)),
            result: nutrition.domainResult(named: title)
        )
    }
}

private struct NutritionPayload: Decodable {
    let calories: Double
    let carbs: Double
    let protein: Double
    let fat: Double
    let ingredients: String?
    let seasonings: String?
    let sourceSummary: String?
    let dishBreakdown: [DishPayload]?

    func domainResult(named title: String) -> FoodAnalysisResult {
        FoodAnalysisResult(
            mealName: title,
            calories: calories,
            carbs: carbs,
            protein: protein,
            fat: fat,
            ingredients: ingredients ?? "분석 서버 추정 재료",
            seasonings: seasonings ?? "분석 서버 추정 양념",
            sourceSummary: sourceSummary ?? "분석 서버에서 음식명, 사진 후보, 영양 DB를 함께 비교한 추정값입니다.",
            dishBreakdown: dishBreakdown?.map(\.domainDish) ?? []
        )
    }
}

private struct DishPayload: Decodable {
    let name: String
    let portion: String
    let calories: Double
    let carbs: Double
    let protein: Double
    let fat: Double

    var domainDish: DishEstimate {
        DishEstimate(name: name, portion: portion, calories: calories, carbs: carbs, protein: protein, fat: fat)
    }
}

private struct RecognizedFoodPayload: Decodable {
    let name: String
    let portion: String
    let confidence: Double

    var domainFood: RecognizedFood {
        RecognizedFood(name: name, portion: portion, confidence: min(max(confidence, 0.1), 1))
    }
}

private struct SourceStatusPayload: Decodable {
    let id: String
    let title: String
    let message: String
    let state: String

    var domainStatus: MealAnalysisSourceStatus {
        let mappedState: MealAnalysisSourceStatus.State
        switch state {
        case "live":
            mappedState = .live
        case "failed":
            mappedState = .failed
        default:
            mappedState = .fallback
        }
        return MealAnalysisSourceStatus(id: id, title: title, message: message, state: mappedState)
    }
}

struct NutritionSearchClient {
    var hasAPIKey: Bool {
        apiKey != nil
    }

    private var apiKey: String? {
        ProcessInfo.processInfo.environment["USDA_FDC_API_KEY"]
    }

    func searchBestMatch(for foodName: String) async throws -> FoodAnalysisResult? {
        guard let apiKey else { return nil }
        var components = URLComponents(string: "https://api.nal.usda.gov/fdc/v1/foods/search")
        components?.queryItems = [
            URLQueryItem(name: "api_key", value: apiKey),
            URLQueryItem(name: "query", value: FoodSearchQuery.normalized(foodName)),
            URLQueryItem(name: "pageSize", value: "1")
        ]
        guard let url = components?.url else {
            throw MealAnalysisError.nutritionSearchFailed
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MealAnalysisError.nutritionSearchFailed
        }

        let decoded = try JSONDecoder().decode(FDCSearchResponse.self, from: data)
        guard let food = decoded.foods.first else { return nil }

        return FoodAnalysisResult(
            mealName: food.description,
            calories: food.nutrientValue(named: "Energy", fallbackNumber: 1008),
            carbs: food.nutrientValue(named: "Carbohydrate, by difference", fallbackNumber: 1005),
            protein: food.nutrientValue(named: "Protein", fallbackNumber: 1003),
            fat: food.nutrientValue(named: "Total lipid (fat)", fallbackNumber: 1004),
            ingredients: food.ingredients ?? "USDA FoodData Central 검색 결과",
            seasonings: "제품/음식 데이터 기준",
            sourceSummary: "USDA FoodData Central 영양 DB 기준 추정값입니다."
        )
    }
}

struct SimilarImageSearchClient {
    var hasAPIKey: Bool {
        apiKey != nil && searchEngineID != nil
    }

    private var apiKey: String? {
        ProcessInfo.processInfo.environment["GOOGLE_CUSTOM_SEARCH_KEY"]
    }

    private var searchEngineID: String? {
        ProcessInfo.processInfo.environment["GOOGLE_CUSTOM_SEARCH_CX"]
    }

    func searchImages(for foodName: String) async throws -> [URL]? {
        guard let apiKey, let searchEngineID else { return nil }
        var components = URLComponents(string: "https://www.googleapis.com/customsearch/v1")
        components?.queryItems = [
            URLQueryItem(name: "key", value: apiKey),
            URLQueryItem(name: "cx", value: searchEngineID),
            URLQueryItem(name: "q", value: "\(FoodSearchQuery.normalized(foodName)) food photo"),
            URLQueryItem(name: "searchType", value: "image"),
            URLQueryItem(name: "imgType", value: "photo"),
            URLQueryItem(name: "safe", value: "active"),
            URLQueryItem(name: "num", value: "4")
        ]
        guard let url = components?.url else {
            throw MealAnalysisError.imageSearchFailed
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw MealAnalysisError.imageSearchFailed
        }

        let decoded = try JSONDecoder().decode(GoogleImageSearchResponse.self, from: data)
        return decoded.items.compactMap { URL(string: $0.link) }
    }
}

enum FoodSearchQuery {
    static func normalized(_ foodName: String) -> String {
        let lower = foodName.lowercased()
        if lower.contains("한식") || lower.contains("상차림") || lower.contains("밥") || lower.contains("국") || lower.contains("반찬") {
            return "Korean meal rice soup side dishes"
        }
        if FoodBeverage.isDrink(lower) { return "\(FoodBeverage.englishQuery(for: lower)) beverage" }
        if lower.contains("비빔밥") { return "bibimbap" }
        if lower.contains("김치") { return "kimchi" }
        if lower.contains("장조림") { return "jangjorim beef side dish" }
        if lower.contains("계란말이") { return "korean rolled omelette" }
        if lower.contains("라멘") { return "japanese ramen" }
        if lower.contains("초밥") || lower.contains("스시") { return "sushi set" }
        if lower.contains("돈카츠") { return "tonkatsu meal" }
        if lower.contains("짜장") { return "jajangmyeon" }
        if lower.contains("팟타이") { return "pad thai" }
        if lower.contains("쌀국수") { return "pho noodle soup" }
        if lower.contains("타코") { return "taco" }
        if lower.contains("브리또") { return "burrito bowl" }
        if lower.contains("피자") { return "pizza" }
        if lower.contains("파스타") || lower.contains("스파게티") { return "pasta" }
        if lower.contains("햄버거") || lower.contains("버거") { return "hamburger" }
        if lower.contains("치킨") { return "fried chicken" }
        return foodName
    }
}

private struct FDCSearchResponse: Decodable {
    let foods: [FDCFood]
}

private struct FDCFood: Decodable {
    let description: String
    let ingredients: String?
    let foodNutrients: [FDCNutrient]

    func nutrientValue(named name: String, fallbackNumber: Int) -> Double {
        foodNutrients.first {
            $0.nutrientName == name || $0.nutrientNumber == "\(fallbackNumber)"
        }?.value ?? 0
    }
}

private struct FDCNutrient: Decodable {
    let nutrientName: String?
    let nutrientNumber: String?
    let value: Double?
}

private struct GoogleImageSearchResponse: Decodable {
    let items: [GoogleImageResult]
}

private struct GoogleImageResult: Decodable {
    let link: String
}

enum NutritionAnalyzer {
    static func candidates(foodName rawName: String) -> [FoodMatchCandidate] {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = name.isEmpty ? "식탁 전체" : name
        let lower = normalized.lowercased()

        let titles: [String]
        if lower.contains("식탁") || lower.contains("상차림") || lower.contains("전체") {
            titles = ["한식 1인 상차림", "일본 라멘 정식", "마르게리타 피자", "타이 팟타이"]
        } else if FoodBeverage.isDrink(lower) {
            titles = ["콜라", "오렌지 주스", "아메리카노", "우유"]
        } else if lower.contains("라멘") || lower.contains("일식") || lower.contains("스시") || lower.contains("초밥") || lower.contains("우동") || lower.contains("돈카츠") {
            titles = ["일본 라멘", "초밥 세트", "돈카츠 정식", "우동"]
        } else if lower.contains("중식") || lower.contains("짜장") || lower.contains("마파") || lower.contains("탕수") || lower.contains("볶음밥") {
            titles = ["짜장면", "마파두부 덮밥", "중식 볶음밥", "탕수육"]
        } else if lower.contains("팟타이") || lower.contains("쌀국수") || lower.contains("동남아") || lower.contains("커리") {
            titles = ["타이 팟타이", "베트남 쌀국수", "그린 커리", "나시고렝"]
        } else if lower.contains("타코") || lower.contains("브리또") || lower.contains("케밥") {
            titles = ["타코", "브리또 볼", "케밥 플레이트", "팔라펠 샐러드"]
        } else if lower.contains("치킨") || lower.contains("닭") {
            titles = ["양념 치킨", "후라이드 치킨", "치킨 샐러드", "치킨 피자"]
        } else if lower.contains("피자") {
            titles = ["마르게리타 피자", "페퍼로니 피자", "치킨 피자", "고구마 피자"]
        } else if lower.contains("파스타") || lower.contains("스파게티") || lower.contains("면") {
            titles = ["토마토 파스타", "크림 파스타", "알리오 올리오", "해산물 파스타"]
        } else if lower.contains("햄버거") || lower.contains("버거") {
            titles = ["치즈버거", "불고기 버거", "치킨 버거", "베이컨 버거"]
        } else if lower.contains("샐러드") {
            titles = ["닭가슴살 샐러드", "연어 샐러드", "콥 샐러드", "그릭 샐러드"]
        } else if lower.contains("비빔밥") || lower.contains("밥") {
            titles = ["비빔밥", "돌솥비빔밥", "불고기 덮밥", "김치볶음밥"]
        } else {
            titles = [normalized, "비빔밥", "일본 라멘", "마르게리타 피자"]
        }

        return titles.enumerated().map { index, title in
            let result = analyze(foodName: title)
            return FoodMatchCandidate(
                title: result.mealName,
                subtitle: "\(FoodCuisine.label(for: result.mealName)) · \(index == 0 ? "AI가 자동 선택한 후보" : "비슷한 음식 후보")",
                confidence: max(0.58, 0.92 - Double(index) * 0.09),
                verificationStatus: "review",
                verificationNote: index == 0 ? "앱 기준값으로 고른 가장 가까운 후보예요. 사진 후보와 양을 확인하면 더 정확해져요." : "비슷한 후보이므로 확인하면 더 정확해져요.",
                imageURL: FoodWebImage.url(for: title),
                result: result
            )
        }
    }

    static func analyze(foodName rawName: String) -> FoodAnalysisResult {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = name.isEmpty ? "식탁 전체" : name
        let lower = normalized.lowercased()

        if lower.contains("상차림") || lower.contains("식탁") || lower.contains("분식 1인") || lower.contains("세트") {
            return tableMealResult(for: normalized)
        }

        if FoodBeverage.isDrink(lower) {
            return FoodBeverage.nutrition(for: lower, fallbackTitle: normalized)
        }

        if lower.contains("라멘") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 780,
                carbs: 92,
                protein: 34,
                fat: 30,
                ingredients: "면, 육수, 차슈, 달걀, 파, 김",
                seasonings: "간장/된장 베이스, 향미유",
                sourceSummary: "일본 라멘 1그릇 기준 추정값입니다."
            )
        }

        if lower.contains("초밥") || lower.contains("스시") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 520,
                carbs: 72,
                protein: 30,
                fat: 12,
                ingredients: "초밥용 밥, 생선, 김, 와사비",
                seasonings: "초대리, 간장",
                sourceSummary: "초밥 8~10피스 기준 추정값입니다."
            )
        }

        if lower.contains("돈카츠") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 880,
                carbs: 88,
                protein: 42,
                fat: 38,
                ingredients: "돼지고기, 튀김옷, 밥, 양배추",
                seasonings: "돈카츠 소스, 드레싱",
                sourceSummary: "돈카츠 정식 1인분 기준 추정값입니다."
            )
        }

        if lower.contains("짜장") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 820,
                carbs: 118,
                protein: 24,
                fat: 28,
                ingredients: "면, 춘장 소스, 돼지고기, 양파",
                seasonings: "춘장, 식용유, 설탕",
                sourceSummary: "짜장면 1그릇 기준 추정값입니다."
            )
        }

        if lower.contains("팟타이") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 760,
                carbs: 96,
                protein: 32,
                fat: 26,
                ingredients: "쌀국수면, 새우/닭고기, 달걀, 숙주, 땅콩",
                seasonings: "타마린드 소스, 피시소스, 설탕",
                sourceSummary: "팟타이 1접시 기준 추정값입니다."
            )
        }

        if lower.contains("쌀국수") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 560,
                carbs: 78,
                protein: 32,
                fat: 12,
                ingredients: "쌀국수면, 육수, 소고기/닭고기, 숙주, 허브",
                seasonings: "피시소스, 라임, 칠리",
                sourceSummary: "베트남 쌀국수 1그릇 기준 추정값입니다."
            )
        }

        if lower.contains("타코") || lower.contains("브리또") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 680,
                carbs: 72,
                protein: 34,
                fat: 28,
                ingredients: "또르티야, 고기/콩, 채소, 치즈, 살사",
                seasonings: "살사, 사워크림, 향신료",
                sourceSummary: "멕시칸 음식 1인분 기준 추정값입니다."
            )
        }

        if lower.contains("햄버거") || lower.contains("버거") {
            return FoodAnalysisResult(
                mealName: normalized.contains("사진") ? "치즈버거" : normalized,
                calories: 760,
                carbs: 58,
                protein: 34,
                fat: 43,
                ingredients: "번, 소고기 패티, 치즈, 양상추, 토마토",
                seasonings: "마요네즈, 케첩, 머스터드, 피클",
                sourceSummary: "일반 버거 1개와 영양 DB 기준을 참고한 추정값입니다."
            )
        }

        if lower.contains("피자") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 860,
                carbs: 98,
                protein: 34,
                fat: 36,
                ingredients: "도우, 토마토소스, 치즈, 토핑",
                seasonings: "올리브오일, 소금, 허브",
                sourceSummary: "피자 2~3조각과 영양 DB 기준을 참고한 추정값입니다."
            )
        }

        if lower.contains("파스타") || lower.contains("스파게티") || lower.contains("알리오") {
            return FoodAnalysisResult(
                mealName: normalized,
                calories: 720,
                carbs: 108,
                protein: 28,
                fat: 20,
                ingredients: "파스타면, 소스, 올리브오일, 단백질 토핑",
                seasonings: "마늘, 소금, 후추, 허브",
                sourceSummary: "파스타 1접시와 영양 DB 기준을 참고한 추정값입니다."
            )
        }

        if lower.contains("비빔밥") {
            return FoodAnalysisResult(
                mealName: "비빔밥",
                calories: 640,
                carbs: 92,
                protein: 24,
                fat: 19,
                ingredients: "밥, 나물, 달걀, 소고기, 참기름",
                seasonings: "고추장, 간장, 마늘, 참깨",
                sourceSummary: "일반 비빔밥 1인분과 영양 DB 기준을 참고한 추정값입니다."
            )
        }

        if lower.contains("치킨") {
            return FoodAnalysisResult(
                mealName: "치킨",
                calories: 920,
                carbs: 45,
                protein: 62,
                fat: 55,
                ingredients: "닭고기, 튀김옷, 식용유",
                seasonings: "소금, 후추, 양념 소스",
                sourceSummary: "튀김 치킨 1인분과 영양 DB 기준을 참고한 추정값입니다."
            )
        }

        if lower.contains("샐러드") {
            return FoodAnalysisResult(
                mealName: "샐러드",
                calories: 330,
                carbs: 28,
                protein: 22,
                fat: 16,
                ingredients: "채소, 닭가슴살, 달걀, 견과류",
                seasonings: "올리브오일, 발사믹, 소금",
                sourceSummary: "단백질 샐러드 1인분과 영양 DB 기준을 참고한 추정값입니다."
            )
        }

        return FoodAnalysisResult(
            mealName: normalized,
            calories: 560,
            carbs: 68,
            protein: 26,
            fat: 20,
            ingredients: "주재료, 곡류 또는 면류, 단백질 재료, 채소",
            seasonings: "소금, 간장 또는 소스류, 식용유",
            sourceSummary: "음식명과 1인분 기준을 참고한 기본 추정값입니다."
        )
    }

    private static func tableMealResult(for title: String) -> FoodAnalysisResult {
        let lower = title.lowercased()
        let dishes: [DishEstimate]

        if lower.contains("치킨") || lower.contains("피자") {
            dishes = [
                DishEstimate(name: "치킨", portion: "평균 1인분 중 2조각", calories: 520, carbs: 26, protein: 34, fat: 31),
                DishEstimate(name: "피자", portion: "평균 1인분 중 2조각", calories: 620, carbs: 70, protein: 25, fat: 26),
                DishEstimate(name: "샐러드", portion: "곁들임 1접시", calories: 160, carbs: 14, protein: 6, fat: 9)
            ]
        } else if lower.contains("파스타") {
            dishes = [
                DishEstimate(name: "토마토 파스타", portion: "평균 1접시", calories: 720, carbs: 108, protein: 28, fat: 20),
                DishEstimate(name: "샐러드", portion: "곁들임 1접시", calories: 210, carbs: 18, protein: 9, fat: 12),
                DishEstimate(name: "마늘빵", portion: "1조각", calories: 160, carbs: 22, protein: 4, fat: 7)
            ]
        } else if lower.contains("분식") {
            dishes = [
                DishEstimate(name: "떡볶이", portion: "작은 접시 1인분", calories: 520, carbs: 96, protein: 10, fat: 10),
                DishEstimate(name: "김밥", portion: "반 줄", calories: 260, carbs: 42, protein: 9, fat: 7),
                DishEstimate(name: "튀김", portion: "2개", calories: 340, carbs: 36, protein: 9, fat: 18)
            ]
        } else {
            dishes = [
                DishEstimate(name: "밥", portion: "공기밥 2/3~1공기", calories: 285, carbs: 63, protein: 5, fat: 1),
                DishEstimate(name: "국 또는 찌개", portion: "1/2~1그릇", calories: 140, carbs: 14, protein: 10, fat: 5),
                DishEstimate(name: "김치", portion: "작은 반찬 접시", calories: 35, carbs: 7, protein: 2, fat: 0),
                DishEstimate(name: "김", portion: "3~5장", calories: 20, carbs: 2, protein: 2, fat: 1),
                DishEstimate(name: "콩나물무침", portion: "작은 반찬 접시", calories: 45, carbs: 6, protein: 3, fat: 2),
                DishEstimate(name: "나물류", portion: "작은 반찬 접시", calories: 55, carbs: 7, protein: 3, fat: 2),
                DishEstimate(name: "장조림", portion: "반찬 4~5조각", calories: 170, carbs: 9, protein: 20, fat: 7),
                DishEstimate(name: "계란말이", portion: "3조각", calories: 180, carbs: 5, protein: 13, fat: 12),
                DishEstimate(name: "삼겹살", portion: "4~6점", calories: 430, carbs: 0, protein: 25, fat: 36),
                DishEstimate(name: "음료", portion: "물/차가 아니면 1컵 기준", calories: 95, carbs: 24, protein: 0, fat: 0)
            ]
        }

        let calories = dishes.reduce(0) { $0 + $1.calories }
        let carbs = dishes.reduce(0) { $0 + $1.carbs }
        let protein = dishes.reduce(0) { $0 + $1.protein }
        let fat = dishes.reduce(0) { $0 + $1.fat }

        return FoodAnalysisResult(
            mealName: title,
            calories: calories,
            carbs: carbs,
            protein: protein,
            fat: fat,
            ingredients: dishes.map { "\($0.name)(\($0.portion))" }.joined(separator: ", "),
            seasonings: "사진 속 음식 종류별 평균 양념/소스 기준",
            sourceSummary: "식탁 전체 사진을 여러 음식으로 나누고 평균 1인분 기준으로 합산했습니다.",
            dishBreakdown: dishes
        )
    }
}

enum FoodWebImage {
    static func url(for foodName: String) -> URL? {
        let lower = foodName.lowercased()
        let fileName: String

        if lower.contains("비빔밥") {
            fileName = "Korean_cuisine-Bibimbap-08.jpg"
        } else if lower.contains("라멘") {
            fileName = "Shoyu_Ramen.jpg"
        } else if lower.contains("초밥") || lower.contains("스시") {
            fileName = "Sushi_platter.jpg"
        } else if lower.contains("돈카츠") {
            fileName = "Tonkatsu_by_yoppy.jpg"
        } else if lower.contains("짜장") {
            fileName = "Jajangmyeon_by_ayustety_in_Seoul.jpg"
        } else if lower.contains("팟타이") {
            fileName = "Pad_Thai_kung.jpg"
        } else if lower.contains("쌀국수") {
            fileName = "Pho-Beef-Noodles-2008.jpg"
        } else if lower.contains("타코") {
            fileName = "001_Tacos_de_carnitas%2C_carne_asada_y_al_pastor.jpg"
        } else if lower.contains("브리또") {
            fileName = "Burrito.JPG"
        } else if lower.contains("케밥") {
            fileName = "Doner_Kebab%2C_Berlin%2C_2010_%2801%29.jpg"
        } else if lower.contains("팔라펠") {
            fileName = "Falafel_salad.jpg"
        } else if lower.contains("치킨") {
            fileName = "Fried-Chicken-Set.jpg"
        } else if lower.contains("피자") {
            fileName = "Eq_it-na_pizza-margherita_sep2005_sml.jpg"
        } else if lower.contains("파스타") || lower.contains("스파게티") || lower.contains("알리오") {
            fileName = "Spaghetti_al_Pomodoro.JPG"
        } else if lower.contains("버거") || lower.contains("햄버거") {
            fileName = "Hamburger_%28black_bg%29.jpg"
        } else if lower.contains("샐러드") {
            fileName = "Caesar_salad_%282%29.jpg"
        } else if FoodBeverage.isDrink(lower) {
            fileName = "Soft_drink_in_glass.jpg"
        } else {
            fileName = "Korean_cuisine-Bibimbap-08.jpg"
        }

        return URL(string: "https://commons.wikimedia.org/wiki/Special:Redirect/file/\(fileName)")
    }
}

enum ExercisePlanner {
    static func recommendations(for excessCalories: Double) -> [ExerciseRecommendation] {
        let target = max(excessCalories, 120)
        let activities: [(title: String, burnRate: Double, note: String)] = [
            ("인터벌 러닝", 12.0, "짧은 시간에 가장 빠르게 정리하는 고효율 코스예요."),
            ("계단 오르기", 10.5, "장비 없이 강도가 높아 초과 칼로리 소비가 빨라요."),
            ("실내 자전거", 8.0, "관절 부담을 줄이면서 꾸준히 소비하기 좋아요."),
            ("홈 트레이닝", 7.0, "스쿼트, 런지, 플랭크를 짧게 섞는 코스예요."),
            ("빠른 걷기", 5.2, "부담은 가장 낮지만 시간이 조금 더 필요해요.")
        ]

        return activities
            .map { activity in
                ExerciseRecommendation(
                    title: activity.title,
                    minutes: Int(ceil(target / activity.burnRate)),
                    caloriesBurned: target,
                    caloriesPerMinute: activity.burnRate,
                    note: activity.note
                )
            }
            .sorted {
                if $0.minutes == $1.minutes {
                    return $0.caloriesPerMinute > $1.caloriesPerMinute
                }
                return $0.minutes < $1.minutes
            }
    }
}

extension Date {
    var appDay: Date {
        Calendar.current.startOfDay(for: self)
    }
}

func formatNumber(_ value: Double, unit: String = "") -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = value.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1
    let text = formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    return unit.isEmpty ? text : "\(text)\(unit)"
}
