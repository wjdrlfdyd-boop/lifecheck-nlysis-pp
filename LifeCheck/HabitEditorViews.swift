import SwiftData
import SwiftUI
import UIKit

struct MealCaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MealLog.createdAt, order: .reverse) private var meals: [MealLog]
    @Query private var goals: [NutritionGoal]
    @State private var imageData: Data?
    @State private var foodHint = "식탁 전체"
    @State private var mealType: MealType = .lunch
    @State private var phase: MealCapturePhase = .idle
    @State private var analysisResult: MealAnalysisResult?
    @State private var selectedCandidateID: UUID?
    @State private var showingCamera = false
    @State private var errorMessage: String?
    @State private var currentStep: MealAnalysisStep = .confirmPhoto
    @State private var analysisTask: Task<Void, Never>?
    @State private var showingFoodTuning = false
    @State private var isDetectedFoodExpanded = false
    @State private var adjustedResult: FoodAnalysisResult?

    private var goal: NutritionGoal {
        goals.first ?? NutritionGoal()
    }

    private var todayTotals: NutritionTotals {
        NutritionTotals(meals: meals.filter { $0.day == Date.now.appDay })
    }

    private var selectedCandidate: FoodMatchCandidate? {
        guard let analysisResult else { return nil }
        return analysisResult.candidates.first { $0.id == selectedCandidateID } ?? analysisResult.selectedCandidate
    }

    private var currentResult: FoodAnalysisResult? {
        adjustedResult ?? selectedCandidate?.result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CapturePhotoHero(
                    imageData: imageData,
                    phase: phase,
                    openCamera: openCamera,
                    startDemo: startDemoAnalysis,
                    demoTitle: selectedCandidate?.title ?? foodHint
                )

                if phase != .ready {
                    MealCaptureControls(mealType: $mealType, foodHint: $foodHint) {
                        beginAnalysis()
                    }
                }

                if phase != .idle && phase != .ready {
                    AnalysisProgressCard(
                        phase: phase,
                        currentStep: currentStep,
                        sourceStatuses: analysisResult?.sourceStatuses ?? [],
                        evidenceSummary: analysisResult?.evidenceSummary,
                        usedFallback: analysisResult?.usedFallback ?? false
                    )
                }

                if let analysisResult {
                    DetectedFoodCard(
                        detectedFoods: analysisResult.detectedFoods,
                        isExpanded: $isDetectedFoodExpanded
                    )

                    let activeCandidate = selectedCandidate ?? analysisResult.selectedCandidate
                    AutoSelectedCandidateCard(candidate: activeCandidate)
                    EstimateRealityCard(candidate: activeCandidate) {
                        showingFoodTuning = true
                    }

                    CandidateStrip(
                        candidates: analysisResult.candidates,
                        selectedCandidateID: selectedCandidateID
                    ) { candidate in
                        selectedCandidateID = candidate.id
                        adjustedResult = nil
                        phase = .ready
                    }

                    AnalysisSourceSummary(statuses: analysisResult.sourceStatuses)
                }

                if let selectedCandidate {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("AI가 계산한 한 끼")
                            .font(.title3.weight(.black))
                        NutritionResultCard(result: currentResult ?? selectedCandidate.result, currentTotals: todayTotals, goal: goal)
                        Button {
                            showingFoodTuning = true
                        } label: {
                            Label("음식별 양 조절", systemImage: "slider.horizontal.3")
                                .font(.headline.weight(.bold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(16)
                    .liquidGlassCard(tint: Color.white.opacity(0.10), cornerRadius: 24, interactive: false)
                }

                if phase == .failed, let errorMessage {
                    AnalysisFailureCard(message: errorMessage) {
                        beginAnalysis()
                    }
                }
            }
            .padding(20)
            .padding(.bottom, phase == .ready ? 160 : 24)
        }
        .navigationTitle("음식 분석")
        .navigationBarTitleDisplayMode(.inline)
        .liquidBackground()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("닫기") { dismiss() }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let currentResult, phase == .ready {
                Button {
                    save(result: currentResult)
                } label: {
                    PrimaryMealActionButton(
                        title: selectedCandidate?.isConfident == true ? "오늘 기록에 추가" : "확인 후 기록에 추가",
                        subtitle: "\(formatNumber(currentResult.calories, unit: "kcal")) 저장",
                        systemImage: "checkmark.circle.fill"
                    )
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
                }
                .buttonStyle(.plain)
                .background(.ultraThinMaterial)
            }
        }
        .sheet(isPresented: $showingFoodTuning) {
            if let selectedCandidate {
                DishAdjustmentPreviewSheet(result: currentResult ?? selectedCandidate.result) { result in
                    adjustedResult = result
                }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-demoTableAnalysis"), analysisResult == nil else {
                return
            }
            startDemoAnalysis()
        }
        .onDisappear {
            analysisTask?.cancel()
        }
        .sheet(isPresented: $showingCamera) {
            CameraCaptureView { image in
                imageData = image.jpegData(compressionQuality: 0.82)
                phase = .captured
                beginAnalysis()
            }
            .ignoresSafeArea()
        }
    }

    private func openCamera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            startDemoAnalysis()
            return
        }
        errorMessage = nil
        showingCamera = true
    }

    private func startDemoAnalysis() {
        if let demoHint = ProcessInfo.processInfo.demoFoodHint {
            foodHint = demoHint
        }
        foodHint = foodHint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "식탁 전체" : foodHint
        phase = .captured
        beginAnalysis()
    }

    private func beginAnalysis() {
        analysisTask?.cancel()
        let requestImageData = imageData
        let hint = foodHint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "식탁 전체" : foodHint

        analysisTask = Task {
            await MainActor.run {
                phase = .analyzing
                currentStep = .confirmPhoto
                analysisResult = nil
                selectedCandidateID = nil
                adjustedResult = nil
                isDetectedFoodExpanded = false
                errorMessage = nil
            }

            do {
                for step in MealAnalysisStep.allCases {
                    try Task.checkCancellation()
                    await MainActor.run {
                        currentStep = step
                    }
                    try await Task.sleep(nanoseconds: 460_000_000)
                }

                let result = try await withAnalysisTimeout(seconds: 8) {
                    try await MealAnalysisService().analyze(imageData: requestImageData, hint: hint)
                }

                await MainActor.run {
                    analysisResult = result
                    selectedCandidateID = result.selectedCandidate.id
                    adjustedResult = nil
                    phase = .ready
                }
            } catch is CancellationError {
                return
            } catch {
                await MainActor.run {
                    phase = .failed
                    errorMessage = [error.localizedDescription, (error as? LocalizedError)?.recoverySuggestion]
                        .compactMap { $0 }
                        .joined(separator: "\n")
                }
            }
        }
    }

    private func save(result: FoodAnalysisResult) {
        modelContext.insert(
            MealLog(
                mealName: result.mealName,
                mealType: mealType,
                calories: result.calories,
                carbs: result.carbs,
                protein: result.protein,
                fat: result.fat,
                ingredients: result.ingredients,
                seasonings: result.seasonings,
                sourceSummary: result.sourceSummary,
                imageData: imageData
            )
        )
        dismiss()
    }
}

struct AnalysisSourceSummary: View {
    let statuses: [MealAnalysisSourceStatus]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("분석 근거")
                .font(.headline.weight(.black))
            ForEach(statuses) { status in
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: icon(for: status.state))
                        .font(.caption.weight(.black))
                        .foregroundStyle(color(for: status.state))
                        .frame(width: 24, height: 24)
                        .background(color(for: status.state).opacity(0.13), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(status.title)
                            .font(.footnote.weight(.black))
                        Text(status.message)
                            .font(.footnote)
                            .foregroundStyle(.primary.opacity(0.64))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(14)
        .liquidGlassCard(tint: Color.blue.opacity(0.06), cornerRadius: 20, interactive: false)
    }

    private func icon(for state: MealAnalysisSourceStatus.State) -> String {
        switch state {
        case .live: "checkmark"
        case .fallback: "sparkles"
        case .failed: "exclamationmark"
        }
    }

    private func color(for state: MealAnalysisSourceStatus.State) -> Color {
        switch state {
        case .live: .green
        case .fallback: .orange
        case .failed: .red
        }
    }
}

enum MealCapturePhase {
    case idle
    case captured
    case analyzing
    case reviewCandidates
    case ready
    case failed
}

enum MealAnalysisStep: String, CaseIterable, Identifiable {
    case confirmPhoto = "사진 확인"
    case inferFood = "음식 후보 추론"
    case searchImages = "유사 이미지 검색"
    case searchNutrition = "영양 DB 조회"
    case adjustPortion = "1인분 보정"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .confirmPhoto: "viewfinder"
        case .inferFood: "sparkle.magnifyingglass"
        case .searchImages: "photo.on.rectangle.angled"
        case .searchNutrition: "list.bullet.clipboard"
        case .adjustPortion: "scalemass"
        }
    }
}

private func withAnalysisTimeout<T>(seconds: Double, operation: @escaping () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask {
            try await operation()
        }
        group.addTask {
            try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            throw MealAnalysisError.analysisTimedOut
        }

        let result = try await group.next()!
        group.cancelAll()
        return result
    }
}

struct CapturePhotoHero: View {
    let imageData: Data?
    let phase: MealCapturePhase
    let openCamera: () -> Void
    let startDemo: () -> Void
    let demoTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                if let imageData, let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(height: heroHeight)
                        .clipShape(RoundedRectangle(cornerRadius: 28))
                } else if phase == .ready {
                    DemoMealPreview(title: demoTitle)
                        .frame(height: heroHeight)
                        .clipShape(RoundedRectangle(cornerRadius: 28))
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: phase == .ready ? 36 : 54, weight: .bold))
                            .foregroundStyle(.orange)
                        Text(phase == .ready ? "분석 결과를 확인하세요" : "음식 사진을 찍어주세요")
                            .font((phase == .ready ? Font.headline : Font.title3).weight(.black))
                        if phase != .ready {
                            Text("한식, 일식, 양식, 동남아 음식까지 이름과 영양을 함께 찾아볼게요.")
                                .font(.footnote)
                                .foregroundStyle(.primary.opacity(0.64))
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: heroHeight)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
                }

                VStack {
                    HStack {
                        Spacer()
                        Text(statusText)
                            .font(.footnote.weight(.black))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(.black.opacity(0.36), in: Capsule())
                    }
                    Spacer()
                }
                .padding(14)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 28)
                    .stroke(Color.white.opacity(0.62), lineWidth: 1.2)
            }
            .shadow(color: .black.opacity(0.16), radius: 24, y: 14)

            if phase != .ready {
                HStack(spacing: 10) {
                    Button(action: openCamera) {
                        Label(imageData == nil ? "카메라로 촬영" : "다시 촬영", systemImage: "camera.fill")
                            .font(.headline.weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)

                    Button(action: startDemo) {
                        Label("분석 미리보기", systemImage: "wand.and.stars")
                            .font(.headline.weight(.bold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(16)
        .liquidGlassCard(tint: Color.white.opacity(0.10), cornerRadius: 30, interactive: false)
    }

    private var heroHeight: CGFloat {
        phase == .ready ? 150 : 250
    }

    private var statusText: String {
        switch phase {
        case .idle: "대기"
        case .captured: "사진 확인"
        case .analyzing: "AI 분석 중"
        case .reviewCandidates: "후보 확인"
        case .ready: "분석 완료"
        case .failed: "재시도 필요"
        }
    }
}

struct DemoMealPreview: View {
    let title: String

    var body: some View {
        ZStack {
            FoodIcon.tint(for: title, ingredients: "")

            HStack(spacing: 18) {
                Text(FoodIcon.symbol(for: title, ingredients: ""))
                    .font(.system(size: 58))
                    .frame(width: 92, height: 92)
                    .background(.white.opacity(0.42), in: RoundedRectangle(cornerRadius: 24))
                    .overlay {
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(.white.opacity(0.72), lineWidth: 1)
                    }

                VStack(alignment: .leading, spacing: 8) {
                    Text("음식 미리보기")
                        .font(.caption.weight(.black))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(.black.opacity(0.26), in: Capsule())
                    Text(title.isEmpty ? "한 끼 상차림" : title)
                        .font(.title3.weight(.black))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Text("촬영 후에는 실제 음식 사진이 여기에 표시됩니다.")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.70))
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(20)
        }
    }
}

struct MealCaptureControls: View {
    @Binding var mealType: MealType
    @Binding var foodHint: String
    let reanalyze: () -> Void
    @State private var isEditingHint = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("식사", selection: $mealType) {
                ForEach(MealType.allCases) { type in
                    Text(type.rawValue).tag(type)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Label("사진만 찍으면 음식과 양을 먼저 추정해요.", systemImage: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary.opacity(0.68))
                Spacer()
                Button(isEditingHint ? "접기" : "직접 수정") {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        isEditingHint.toggle()
                    }
                }
                .font(.footnote.weight(.bold))
            }

            if isEditingHint {
                HStack(spacing: 10) {
                    TextField("예: 라멘, 피자, 식탁 전체", text: $foodHint)
                        .textInputAutocapitalization(.never)
                        .padding(12)
                        .background(.white.opacity(0.24), in: RoundedRectangle(cornerRadius: 16))

                    Button(action: reanalyze) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.headline.weight(.bold))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("다시 분석하기")
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .liquidGlassCard(tint: Color.orange.opacity(0.07), cornerRadius: 22, interactive: false)
    }
}

struct AnalysisProgressCard: View {
    let phase: MealCapturePhase
    let currentStep: MealAnalysisStep
    let sourceStatuses: [MealAnalysisSourceStatus]
    let evidenceSummary: String?
    let usedFallback: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(phase == .ready ? "분석 완료" : "음식을 이해하는 중")
                    .font(.headline.weight(.black))
                Spacer()
                if phase == .analyzing {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            VStack(spacing: 8) {
                ForEach(MealAnalysisStep.allCases) { step in
                    HStack(spacing: 10) {
                        Image(systemName: step.systemImage)
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(stepIndex(step) <= stepIndex(currentStep) ? .orange : .primary.opacity(0.34))
                            .frame(width: 26, height: 26)
                            .background((stepIndex(step) <= stepIndex(currentStep) ? Color.orange : Color.gray).opacity(0.13), in: Circle())
                        Text(step.rawValue)
                            .font(.footnote.weight(.semibold))
                        Spacer()
                        if stepIndex(step) < stepIndex(currentStep) || phase == .ready {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.black))
                                .foregroundStyle(.green)
                        }
                    }
                }
            }

            if let evidenceSummary {
                Text(evidenceSummary)
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.64))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !sourceStatuses.isEmpty {
                VStack(spacing: 7) {
                    ForEach(sourceStatuses) { status in
                        HStack(spacing: 8) {
                            Image(systemName: statusIcon(status.state))
                                .font(.caption.weight(.black))
                                .foregroundStyle(statusColor(status.state))
                                .frame(width: 22, height: 22)
                                .background(statusColor(status.state).opacity(0.13), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(status.title)
                                    .font(.caption.weight(.black))
                                Text(status.message)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.primary.opacity(0.62))
                                    .lineLimit(2)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.top, 2)
            }

            if usedFallback {
                Text("부족한 연결은 앱 내 기준값으로 조용히 보완했어요.")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.orange)
            }
        }
        .padding(16)
        .liquidGlassCard(tint: Color.blue.opacity(0.07), cornerRadius: 22, interactive: false)
    }

    private func stepIndex(_ step: MealAnalysisStep) -> Int {
        MealAnalysisStep.allCases.firstIndex(of: step) ?? 0
    }

    private func statusIcon(_ state: MealAnalysisSourceStatus.State) -> String {
        switch state {
        case .live: "checkmark"
        case .fallback: "sparkles"
        case .failed: "exclamationmark"
        }
    }

    private func statusColor(_ state: MealAnalysisSourceStatus.State) -> Color {
        switch state {
        case .live: .green
        case .fallback: .orange
        case .failed: .red
        }
    }
}

struct DetectedFoodCard: View {
    let detectedFoods: [RecognizedFood]
    @Binding var isExpanded: Bool

    private var visibleFoods: [RecognizedFood] {
        isExpanded ? detectedFoods : Array(detectedFoods.prefix(2))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("AI가 본 음식")
                    .font(.headline.weight(.black))
                Spacer()
                if detectedFoods.count > 2 {
                    Button(isExpanded ? "접기" : "+\(detectedFoods.count - 2)개 더 보기") {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            isExpanded.toggle()
                        }
                    }
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.orange)
                }
            }

            ForEach(visibleFoods) { food in
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(food.name)
                            .font(.subheadline.weight(.bold))
                        Text("\(FoodCuisine.label(for: food.name)) · \(food.portion)")
                            .font(.footnote)
                            .foregroundStyle(.primary.opacity(0.62))
                    }
                    Spacer()
                    Text("\(Int(food.confidence * 100))%")
                        .font(.footnote.weight(.black))
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(16)
        .liquidGlassCard(tint: Color.green.opacity(0.07), cornerRadius: 22, interactive: false)
    }
}

struct AutoSelectedCandidateCard: View {
    let candidate: FoodMatchCandidate

    var body: some View {
        HStack(spacing: 14) {
            CandidateFoodImage(candidate: candidate)
                .frame(width: 104, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 20))

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text("자동 선택")
                        .font(.caption.weight(.black))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.14), in: Capsule())
                    VerificationBadge(candidate: candidate)
                }
                Text(candidate.title)
                    .font(.title3.weight(.black))
                    .lineLimit(2)
                Text("\(FoodCuisine.label(for: candidate.title)) · \(Int(candidate.confidence * 100))% 유사 · \(formatNumber(candidate.result.calories, unit: "kcal"))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary.opacity(0.64))
                    .fixedSize(horizontal: false, vertical: true)
                if let note = candidate.verificationNote {
                    Text(note)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(candidate.isConfident ? .green : .orange)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .liquidGlassCard(tint: candidate.isConfident ? Color.green.opacity(0.08) : Color.orange.opacity(0.10), cornerRadius: 24, interactive: false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("자동 선택 \(candidate.title), \(candidate.isConfident ? "확실함" : "확인 필요"), \(FoodCuisine.label(for: candidate.title)), 유사도 \(Int(candidate.confidence * 100)) 퍼센트, \(formatNumber(candidate.result.calories, unit: "kcal"))")
    }
}

struct VerificationBadge: View {
    let candidate: FoodMatchCandidate

    var body: some View {
        Text(candidate.isConfident ? "확실함" : "확인 필요")
            .font(.caption.weight(.black))
            .foregroundStyle(candidate.isConfident ? .green : .orange)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background((candidate.isConfident ? Color.green : Color.orange).opacity(0.14), in: Capsule())
    }
}

struct EstimateRealityCard: View {
    let candidate: FoodMatchCandidate
    let onAdjustPortion: () -> Void

    private var margin: Double {
        if candidate.isConfident { return 0.22 }
        return candidate.result.dishBreakdown.isEmpty ? 0.38 : 0.50
    }

    private var lowerCalories: Double {
        max(0, candidate.result.calories * (1 - margin)).rounded()
    }

    private var upperCalories: Double {
        (candidate.result.calories * (1 + margin)).rounded()
    }

    private var title: String {
        candidate.isConfident ? "정확도 높음" : "확인하면 더 정확해져요"
    }

    private var note: String {
        if candidate.isConfident {
            return "사진 근거와 영양 DB가 잘 맞는 편이지만, 실제 양념과 양에 따라 달라질 수 있어요."
        }
        if candidate.result.dishBreakdown.isEmpty {
            return "웹/DB 후보가 완전히 일치하지 않아 평균 1인분으로 계산했어요. 비슷한 사진을 고르거나 양을 조절하면 좋아요."
        }
        return "여러 음식이 찍힌 사진은 음식별 양 차이가 커요. 먹은 항목과 양을 한 번만 맞추면 기록이 훨씬 좋아져요."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: candidate.isConfident ? "checkmark.seal.fill" : "hand.tap.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(candidate.isConfident ? .green : .orange)
                    .frame(width: 34, height: 34)
                    .background((candidate.isConfident ? Color.green : Color.orange).opacity(0.13), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("현실적인 추정 정확도")
                        .font(.headline.weight(.black))
                    Text(title)
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(candidate.isConfident ? .green : .orange)
                }

                Spacer()
            }

            Text("\(formatNumber(candidate.result.calories, unit: "kcal")) 기준 · 예상 범위 \(formatNumber(lowerCalories, unit: "kcal"))~\(formatNumber(upperCalories, unit: "kcal"))")
                .font(.subheadline.weight(.black))
                .foregroundStyle(.primary)

            Text(note)
                .font(.footnote)
                .foregroundStyle(.primary.opacity(0.66))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                AccuracyTipPill(text: "후보 사진 확인", systemImage: "photo.on.rectangle")
                Button(action: onAdjustPortion) {
                    AccuracyTipPill(text: "먹은 양 조절", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .liquidGlassCard(tint: (candidate.isConfident ? Color.green : Color.orange).opacity(0.07), cornerRadius: 22, interactive: false)
    }
}

struct AccuracyTipPill: View {
    let text: String
    let systemImage: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.black))
            .foregroundStyle(.primary.opacity(0.74))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.white.opacity(0.38), in: Capsule())
            .overlay {
                Capsule()
                    .stroke(.white.opacity(0.44), lineWidth: 1)
            }
    }
}

struct CandidateStrip: View {
    let candidates: [FoodMatchCandidate]
    let selectedCandidateID: UUID?
    let onSelect: (FoodMatchCandidate) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("다른 가능성")
                .font(.headline.weight(.black))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(candidates) { candidate in
                        CandidateCompactCard(
                            candidate: candidate,
                            isSelected: candidate.id == selectedCandidateID
                        ) {
                            onSelect(candidate)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(16)
        .liquidGlassCard(tint: Color.white.opacity(0.08), cornerRadius: 22, interactive: false)
    }
}

struct CandidateCompactCard: View {
    let candidate: FoodMatchCandidate
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    CandidateFoodImage(candidate: candidate)
                        .frame(width: 148, height: 104)
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(isSelected ? Color.orange : Color.white.opacity(0.90))
                        .padding(8)
                        .shadow(color: .black.opacity(0.24), radius: 6, y: 2)
                }

                Text(candidate.title)
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.86)
                    .frame(width: 148, height: 38, alignment: .topLeading)

                Text("\(FoodCuisine.label(for: candidate.title)) · \(formatNumber(candidate.result.calories, unit: "kcal"))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.orange)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                    .frame(width: 148, alignment: .leading)
            }
            .padding(10)
            .frame(width: 168, height: 188, alignment: .top)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .stroke(isSelected ? Color.orange.opacity(0.84) : Color.white.opacity(0.34), lineWidth: isSelected ? 2 : 1)
            }
            .overlay(alignment: .topLeading) {
                VerificationBadge(candidate: candidate)
                    .padding(8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(candidate.title), \(FoodCuisine.label(for: candidate.title)), \(Int(candidate.confidence * 100))퍼센트 유사, \(formatNumber(candidate.result.calories, unit: "kcal"))")
    }
}

struct AnalysisFailureCard: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("분석을 다시 시도해볼까요?", systemImage: "exclamationmark.triangle.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(.red)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.primary.opacity(0.68))
            Button(action: retry) {
                Label("다시 분석하기", systemImage: "arrow.clockwise")
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
        .padding(16)
        .liquidGlassCard(tint: Color.red.opacity(0.09), cornerRadius: 22, interactive: false)
    }
}

struct CameraShutterButton: View {
    let title: String

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.92), Color.orange, Color.red.opacity(0.88)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 92, height: 92)
                    .overlay {
                        Circle()
                            .stroke(Color.white.opacity(0.82), lineWidth: 1.4)
                    }
                    .shadow(color: .white.opacity(0.28), radius: 8, x: -4, y: -4)
                    .shadow(color: .orange.opacity(0.34), radius: 18, y: 8)

                Circle()
                    .stroke(Color.white.opacity(0.86), lineWidth: 5)
                    .frame(width: 74, height: 74)

                Image(systemName: "camera.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
            }

            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(.primary)

            Text("음식 후보와 1인분 영양분을 자동 분류")
                .font(.footnote)
                .foregroundStyle(.primary.opacity(0.64))
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

struct PrimaryMealActionButton: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(Color.white.opacity(0.20), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline.weight(.black))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.82))
            }

            Spacer()

            Image(systemName: "arrow.right")
                .font(.headline.weight(.black))
                .foregroundStyle(.white)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color.orange, Color(red: 1.0, green: 0.45, blue: 0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.72), Color.white.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
        }
        .shadow(color: .white.opacity(0.18), radius: 6, x: -3, y: -3)
        .shadow(color: .orange.opacity(0.34), radius: 22, y: 10)
        .contentShape(RoundedRectangle(cornerRadius: 22))
    }
}

struct FoodCandidateRow: View {
    let candidate: FoodMatchCandidate
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                CandidateFoodImage(candidate: candidate)
                    .frame(width: 74, height: 62)
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(candidate.title)
                            .font(.headline.weight(.bold))
                            .lineLimit(1)
                        if isSelected {
                            Text("선택됨")
                                .font(.caption2.weight(.black))
                                .foregroundStyle(.orange)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.orange.opacity(0.14), in: Capsule())
                        }
                    }
                    Text(candidate.subtitle)
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.62))
                        .lineLimit(1)
                    Text("유사도 \(Int(candidate.confidence * 100))% · \(formatNumber(candidate.result.calories, unit: "kcal"))")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)
                }

                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.orange : Color.secondary.opacity(0.45))
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct FoodCandidatePickerSheet: View {
    let candidates: [FoodMatchCandidate]
    let selectedCandidateID: UUID?
    let onSelect: (FoodMatchCandidate) -> Void
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("비슷한 음식 사진")
                            .font(.title3.weight(.black))
                        Text("가장 가까운 후보를 자동 선택했어요. 다르면 직접 고르세요.")
                            .font(.subheadline)
                            .foregroundStyle(.primary.opacity(0.70))
                    }

                    VStack(spacing: 12) {
                        ForEach(candidates) { candidate in
                            FoodCandidatePhotoCard(
                                candidate: candidate,
                                isSelected: candidate.id == selectedCandidateID
                            ) {
                                onSelect(candidate)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.96, green: 0.99, blue: 0.98),
                        Color(red: 1.0, green: 0.94, blue: 0.84)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기", action: onDismiss)
                }
            }
        }
    }
}

struct FoodCandidatePhotoCard: View {
    let candidate: FoodMatchCandidate
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                ZStack(alignment: .topTrailing) {
                    CandidateFoodImage(candidate: candidate)
                        .frame(width: 118, height: 92)
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(isSelected ? Color.orange : Color.white.opacity(0.84))
                        .padding(8)
                        .shadow(color: .black.opacity(0.24), radius: 6, y: 2)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(candidate.title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)

                    Text("\(Int(candidate.confidence * 100))% 유사")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)

                    Text(formatNumber(candidate.result.calories, unit: "kcal"))
                        .font(.headline.weight(.black))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .stroke(
                        LinearGradient(
                            colors: [
                                isSelected ? Color.orange.opacity(0.90) : Color.white.opacity(0.72),
                                Color.white.opacity(0.14)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isSelected ? 2 : 1.2
                    )
            }
            .shadow(color: .white.opacity(0.20), radius: 6, x: -3, y: -3)
            .shadow(color: .black.opacity(0.16), radius: 18, y: 10)
        }
        .buttonStyle(.plain)
    }
}

struct CandidateFoodImage: View {
    let candidate: FoodMatchCandidate

    var body: some View {
        if let imageURL = candidate.imageURL {
            AsyncImage(url: imageURL, transaction: Transaction(animation: .easeInOut(duration: 0.25))) { phase in
                switch phase {
                case .empty:
                    ZStack {
                        fallback
                        ProgressView()
                            .tint(.white)
                            .controlSize(.small)
                    }
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "globe")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(5)
                                .background(.black.opacity(0.34), in: Circle())
                                .padding(5)
                        }
                default:
                    fallback
                }
            }
        } else {
            fallback
        }
    }

    private var fallback: some View {
        Text(FoodIcon.symbol(for: candidate.title, ingredients: candidate.result.ingredients))
            .font(.system(size: 30))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(FoodIcon.tint(for: candidate.title, ingredients: candidate.result.ingredients))
    }
}

struct CameraCaptureView: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: CameraCaptureView

        init(parent: CameraCaptureView) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onCapture(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

struct SearchEvidenceCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "globe.badge.chevron.backward")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 5) {
                Text("사진 → 음식 인식 → 웹 검색")
                    .font(.headline.weight(.bold))
                Text("음식명, 유사 이미지, 영양 DB 근거를 함께 비교해 가장 가까운 후보를 제안합니다.")
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.64))
            }
        }
        .padding(14)
        .liquidGlassCard(tint: Color.orange.opacity(0.12), cornerRadius: 18, interactive: false)
    }
}

struct MultiDishHandlingCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "square.grid.2x2.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(.orange)
                .frame(width: 26, height: 26)
                .background(Color.orange.opacity(0.13), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text("여러 음식은 한 끼 구성으로 계산")
                    .font(.footnote.weight(.bold))
                Text("밥, 국, 반찬처럼 같이 찍히면 음식별 평균 1인분을 합산합니다.")
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.64))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.42), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.08), radius: 10, y: 5)
    }
}

struct NutritionResultCard: View {
    let result: FoodAnalysisResult
    let currentTotals: NutritionTotals
    let goal: NutritionGoal

    private var projected: NutritionTotals {
        NutritionTotals(
            calories: currentTotals.calories + result.calories,
            carbs: currentTotals.carbs + result.carbs,
            protein: currentTotals.protein + result.protein,
            fat: currentTotals.fat + result.fat
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(result.mealName)
                    .font(.headline.weight(.black))
                Spacer()
                OverCaloriesText(
                    text: formatNumber(result.calories, unit: "kcal"),
                    isOver: projected.calories > goal.dailyCalories
                )
            }
            MacroRow(label: "칼로리", value: projected.calories, target: goal.dailyCalories, unit: "kcal", color: .orange)
            MacroRow(label: "탄수화물", value: projected.carbs, target: goal.dailyCarbs, unit: "g", color: .blue)
            MacroRow(label: "단백질", value: projected.protein, target: goal.dailyProtein, unit: "g", color: .green)
            MacroRow(label: "지방", value: projected.fat, target: goal.dailyFat, unit: "g", color: .pink)
            Text("재료: \(result.ingredients)")
                .font(.footnote)
                .foregroundStyle(.primary.opacity(0.64))
            Text("양념: \(result.seasonings)")
                .font(.footnote)
                .foregroundStyle(.primary.opacity(0.64))
            if projected.hasOverage(comparedTo: goal) {
                Text("기록하면 목표를 초과합니다.")
                    .font(.footnote.bold())
                    .foregroundStyle(.red)
            }
            Text(result.sourceSummary)
                .font(.footnote)
                .foregroundStyle(.primary.opacity(0.52))

            if !result.dishBreakdown.isEmpty {
                Divider()
                MultiDishHandlingCard()
                Text("자동 분류된 음식")
                    .font(.footnote.bold())
                ForEach(result.dishBreakdown) { dish in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dish.name)
                                .font(.footnote.weight(.semibold))
                            Text(dish.portion)
                                .font(.footnote)
                                .foregroundStyle(.primary.opacity(0.62))
                        }
                        Spacer()
                        Text(formatNumber(dish.calories, unit: "kcal"))
                            .font(.footnote.weight(.bold))
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 2)
    }
}

struct OverCaloriesText: View {
    let text: String
    let isOver: Bool
    @State private var pulse = false

    var body: some View {
        Text(text)
            .font(.title3.weight(.black))
            .foregroundStyle(isOver ? .red : .orange)
            .scaleEffect(isOver && pulse ? 1.06 : 1)
            .animation(
                isOver ? .easeInOut(duration: 1.65).repeatForever(autoreverses: true) : .default,
                value: pulse
            )
            .onAppear {
                guard isOver else { return }
                pulse = true
            }
    }
}

struct DishAdjustmentPreviewSheet: View {
    let result: FoodAnalysisResult
    let onApply: (FoodAnalysisResult) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var adjustments: [DishAdjustmentState]

    init(result: FoodAnalysisResult, onApply: @escaping (FoodAnalysisResult) -> Void) {
        self.result = result
        self.onApply = onApply
        let sourceDishes = result.dishBreakdown.isEmpty
            ? [
                DishEstimate(
                    name: result.mealName,
                    portion: "평균 1인분",
                    calories: result.calories,
                    carbs: result.carbs,
                    protein: result.protein,
                    fat: result.fat
                )
            ]
            : result.dishBreakdown
        _adjustments = State(initialValue: sourceDishes.map(DishAdjustmentState.init(dish:)))
    }

    private var adjustedResult: FoodAnalysisResult {
        let included = adjustments.filter(\.isIncluded)
        let adjustedDishes = included.map(\.adjustedDish)
        let calories = adjustedDishes.reduce(0) { $0 + $1.calories }
        let carbs = adjustedDishes.reduce(0) { $0 + $1.carbs }
        let protein = adjustedDishes.reduce(0) { $0 + $1.protein }
        let fat = adjustedDishes.reduce(0) { $0 + $1.fat }
        let ingredients = adjustedDishes.isEmpty
            ? "선택된 음식 없음"
            : adjustedDishes.map { "\($0.name)(\($0.portion))" }.joined(separator: ", ")

        return FoodAnalysisResult(
            mealName: result.mealName,
            calories: calories,
            carbs: carbs,
            protein: protein,
            fat: fat,
            ingredients: ingredients,
            seasonings: result.seasonings,
            sourceSummary: adjustedSourceSummary,
            dishBreakdown: adjustedDishes
        )
    }

    private var adjustedSourceSummary: String {
        let marker = "음식별 양 조절을 반영한 저장값입니다."
        return result.sourceSummary.contains(marker) ? result.sourceSummary : "\(result.sourceSummary) \(marker)"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("AI가 나눈 음식별 기준량이에요. 실제로 먹은 양과 다르면 항목별로 포함 여부와 양을 맞춰볼 수 있어요.")
                        .font(.subheadline)
                        .foregroundStyle(.primary.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach($adjustments) { $adjustment in
                        DishAdjustmentRow(adjustment: $adjustment)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("조절 후 예상")
                            .font(.headline.weight(.black))
                        Text("\(formatNumber(adjustedResult.calories, unit: "kcal")) · 탄 \(formatNumber(adjustedResult.carbs))g · 단 \(formatNumber(adjustedResult.protein))g · 지 \(formatNumber(adjustedResult.fat))g")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.orange)
                    }
                    .padding(14)
                    .liquidGlassCard(tint: Color.orange.opacity(0.08), cornerRadius: 18, interactive: false)
                }
                .padding(20)
            }
            .navigationTitle("음식별 양 조절")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("적용") {
                        onApply(adjustedResult)
                        dismiss()
                    }
                    .disabled(adjustedResult.calories <= 0)
                }
            }
        }
    }
}

struct DishAdjustmentState: Identifiable {
    let id: UUID
    let original: DishEstimate
    var isIncluded = true
    var servingScale = 1.0

    init(dish: DishEstimate) {
        id = dish.id
        original = dish
    }

    var adjustedDish: DishEstimate {
        DishEstimate(
            id: id,
            name: original.name,
            portion: "\(original.portion) · \(Int(servingScale * 100))%",
            calories: isIncluded ? original.calories * servingScale : 0,
            carbs: isIncluded ? original.carbs * servingScale : 0,
            protein: isIncluded ? original.protein * servingScale : 0,
            fat: isIncluded ? original.fat * servingScale : 0
        )
    }
}

struct DishAdjustmentRow: View {
    @Binding var adjustment: DishAdjustmentState

    private var adjustedDish: DishEstimate {
        adjustment.adjustedDish
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(FoodIcon.symbol(for: adjustment.original.name, ingredients: ""))
                    .font(.title2)
                    .frame(width: 46, height: 46)
                    .background(FoodIcon.tint(for: adjustment.original.name, ingredients: ""), in: RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 4) {
                    Text(adjustment.original.name)
                        .font(.headline.weight(.black))
                    Text(adjustment.original.portion)
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.62))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(formatNumber(adjustedDish.calories, unit: "kcal"))
                        .font(.subheadline.weight(.black))
                    Text("\(Int(adjustment.servingScale * 100))%")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.orange)
                }
            }

            Toggle("먹은 항목", isOn: $adjustment.isIncluded)
                .font(.footnote.weight(.bold))
            Stepper(value: $adjustment.servingScale, in: 0.25...2.0, step: 0.25) {
                Text("양 조절")
                    .font(.footnote.weight(.bold))
            }
            .disabled(!adjustment.isIncluded)
        }
        .padding(14)
        .liquidGlassCard(tint: Color.orange.opacity(0.06), cornerRadius: 18, interactive: false)
    }
}

private extension ProcessInfo {
    var demoFoodHint: String? {
        let args = arguments
        guard let index = args.firstIndex(of: "-demoFoodHint"), args.indices.contains(index + 1) else {
            return nil
        }
        let value = args[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

struct GoalEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var goal: NutritionGoal
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section("몸무게 목표") {
                Stepper(value: $goal.currentWeight, in: 30...200, step: 0.5) {
                    LabeledContent("현재", value: formatNumber(goal.currentWeight, unit: "kg"))
                }
                Stepper(value: $goal.targetWeight, in: 30...200, step: 0.5) {
                    LabeledContent("목표", value: formatNumber(goal.targetWeight, unit: "kg"))
                }
            }

            Section("하루 영양 목표") {
                Stepper(value: $goal.dailyCalories, in: 800...5000, step: 50) {
                    LabeledContent("칼로리", value: formatNumber(goal.dailyCalories, unit: "kcal"))
                }
                Stepper(value: $goal.dailyCarbs, in: 30...600, step: 5) {
                    LabeledContent("탄수화물", value: formatNumber(goal.dailyCarbs, unit: "g"))
                }
                Stepper(value: $goal.dailyProtein, in: 20...300, step: 5) {
                    LabeledContent("단백질", value: formatNumber(goal.dailyProtein, unit: "g"))
                }
                Stepper(value: $goal.dailyFat, in: 10...200, step: 5) {
                    LabeledContent("지방", value: formatNumber(goal.dailyFat, unit: "g"))
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("목표 설정")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("완료") {
                    goal.updatedAt = .now
                    dismiss()
                }
            }
        }
    }
}

struct MacroRow: View {
    let label: String
    let value: Double
    let target: Double
    let unit: String
    let color: Color
    @State private var pulse = false

    private var isOver: Bool {
        value > target
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(formatNumber(value, unit: unit)) / \(formatNumber(target, unit: unit))")
                    if isOver {
                        Text("+\(formatNumber(value - target, unit: unit))")
                            .font(.footnote.bold())
                    }
                }
                .foregroundStyle(isOver ? .red : .primary.opacity(0.62))
                .opacity(isOver && pulse ? 0.78 : 1)
            }
            ProgressView(value: min(value / max(target, 1), 1))
                .tint(isOver ? .red : color)
        }
        .font(.footnote)
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .background((isOver ? Color.red : color).opacity(isOver && pulse ? 0.13 : 0.08), in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(isOver ? Color.red.opacity(pulse ? 0.9 : 0.25) : Color.white.opacity(0.34), lineWidth: 1)
        }
        .shadow(color: .white.opacity(0.14), radius: 4, x: -2, y: -2)
        .shadow(color: (isOver ? Color.red : color).opacity(0.12), radius: 10, y: 5)
        .onAppear {
            guard isOver else { return }
            withAnimation(.easeInOut(duration: 1.65).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

extension NutritionTotals {
    init(calories: Double, carbs: Double, protein: Double, fat: Double) {
        self.calories = calories
        self.carbs = carbs
        self.protein = protein
        self.fat = fat
    }

    func hasOverage(comparedTo goal: NutritionGoal) -> Bool {
        calories > goal.dailyCalories || carbs > goal.dailyCarbs || protein > goal.dailyProtein || fat > goal.dailyFat
    }
}
