import SwiftData
import SwiftUI

enum AppTab: Hashable, CaseIterable {
    case today
    case diary
    case goals
    case move

    var title: String {
        switch self {
        case .today: "오늘"
        case .diary: "기록"
        case .goals: "목표"
        case .move: "운동"
        }
    }

    var icon: String {
        switch self {
        case .today: "fork.knife.circle.fill"
        case .diary: "calendar"
        case .goals: "target"
        case .move: "figure.run.circle.fill"
        }
    }
}

struct ContentView: View {
    @State private var selectedTab: AppTab = .today
    @State private var showingCapture = false
    @State private var showingMoreMenu = false
    @State private var didShowCaptureDemo = false

    init() {
        let launchTab: AppTab = ProcessInfo.processInfo.arguments.contains("-showExercise") ? .move : .today
        _selectedTab = State(initialValue: launchTab)
    }

    var body: some View {
        ZStack {
            AppBackdrop()

            VStack(spacing: 0) {
                AppHomeHeader(
                    title: selectedTab.title,
                    onAdd: { showingCapture = true },
                    onMore: { showingMoreMenu = true }
                )

                tabContent(for: selectedTab)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                AppFloatingTabBar(selectedTab: $selectedTab)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
            }
            .safeAreaPadding(.top, 8)
        }
        .sheet(isPresented: $showingCapture) {
            NavigationStack {
                MealCaptureView()
            }
        }
        .sheet(isPresented: $showingMoreMenu) {
            AppMoreMenuView(selectedTab: $selectedTab) {
                showingMoreMenu = false
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-showMoreDemo") {
                showingMoreMenu = true
            }
            guard ProcessInfo.processInfo.arguments.contains("-showCaptureDemo"), !didShowCaptureDemo else {
                return
            }
            didShowCaptureDemo = true
            showingCapture = true
        }
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        switch tab {
        case .today:
            TodayDashboardView()
        case .diary:
            DiaryView()
        case .goals:
            GoalsView()
        case .move:
            ExerciseView()
        }
    }
}

struct AppBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.55, green: 0.72, blue: 0.88),
                    Color(red: 0.96, green: 0.79, blue: 0.48),
                    Color(red: 0.78, green: 0.88, blue: 0.84)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color.white.opacity(0.28))
                .frame(width: 340, height: 340)
                .blur(radius: 54)
                .offset(x: 150, y: 40)

            Circle()
                .fill(Color.orange.opacity(0.28))
                .frame(width: 420, height: 420)
                .blur(radius: 76)
                .offset(x: -150, y: 480)

            Rectangle()
                .fill(.ultraThinMaterial.opacity(0.34))
                .ignoresSafeArea()
        }
    }
}

struct AppHomeHeader: View {
    let title: String
    let onAdd: () -> Void
    let onMore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center) {
                Spacer()
                HStack(spacing: 18) {
                    Button(action: onAdd) {
                        HeaderCameraButton()
                    }
                    .accessibilityLabel("음식 촬영")
                    .accessibilityHint("카메라로 식탁을 촬영해 오늘의 기록을 추가합니다.")

                    Divider()
                        .frame(height: 22)
                        .overlay(Color.white.opacity(0.35))
                    Button(action: onMore) {
                        Image(systemName: "ellipsis")
                            .font(.title3.weight(.bold))
                            .frame(width: 40, height: 40)
                    }
                    .accessibilityLabel("관리 메뉴")
                    .accessibilityHint("목표 설정, 샘플 데이터, 오늘 기록 정리 메뉴를 엽니다.")
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay {
                    Capsule()
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.68), Color.white.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: .white.opacity(0.28), radius: 8, x: -4, y: -4)
                .shadow(color: .black.opacity(0.18), radius: 18, x: 0, y: 10)
            }

            Text(title)
                .font(.system(size: 36, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                .padding(.leading, 4)
        }
        .padding(.horizontal, 28)
        .padding(.top, 10)
        .padding(.bottom, 18)
    }
}

struct HeaderCameraButton: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.32),
                            Color.white.opacity(0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 44, height: 44)
                .overlay {
                    Circle()
                        .stroke(Color.white.opacity(0.38), lineWidth: 1)
                }

            Circle()
                .fill(Color.white.opacity(0.20))
                .frame(width: 28, height: 28)

            Image(systemName: "camera.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.18), radius: 5, y: 2)

            Circle()
                .fill(Color.orange.opacity(0.95))
                .frame(width: 7, height: 7)
                .offset(x: 13, y: -13)
        }
        .frame(width: 44, height: 44)
    }
}

struct AppMoreMenuView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MealLog.createdAt, order: .reverse) private var meals: [MealLog]
    @Query private var goals: [NutritionGoal]
    @Query(sort: \ExerciseChoice.createdAt, order: .reverse) private var exerciseChoices: [ExerciseChoice]
    @Binding var selectedTab: AppTab
    let onClose: () -> Void
    @State private var showingDeleteTodayConfirm = false
    @State private var showingResetSampleConfirm = false
    @State private var showingHelp = false

    private var todayMeals: [MealLog] {
        meals.filter { $0.day == Date.now.appDay }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("관리 메뉴")
                            .font(.title3.weight(.black))
                        Text("목표와 기록을 빠르게 정리합니다.")
                            .font(.subheadline)
                            .foregroundStyle(.primary.opacity(0.72))
                    }

                    VStack(spacing: 12) {
                        MoreMenuActionRow(
                            title: "목표 칼로리 설정",
                            subtitle: "몸무게와 하루 영양 목표 조정",
                            systemImage: "target",
                            tint: .orange
                        ) {
                            selectedTab = .goals
                            onClose()
                        }

                        MoreMenuActionRow(
                            title: "오늘 기록 전체 삭제",
                            subtitle: todayMeals.isEmpty ? "오늘 기록 없음" : "음식 \(todayMeals.count)개 삭제",
                            systemImage: "trash",
                            tint: .red
                        ) {
                            showingDeleteTodayConfirm = true
                        }

                        MoreMenuActionRow(
                            title: "샘플 데이터 초기화",
                            subtitle: "테스트용 식사와 목표값 복원",
                            systemImage: "arrow.clockwise.circle",
                            tint: .mint
                        ) {
                            showingResetSampleConfirm = true
                        }

                        MoreMenuActionRow(
                            title: "음식 분석 도움말",
                            subtitle: "사진 업로드, 영양 DB, 정확도 안내",
                            systemImage: "questionmark.circle",
                            tint: .blue
                        ) {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                showingHelp.toggle()
                            }
                        }
                    }

                    if showingHelp {
                        MoreMenuHelpCard()
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(20)
            }
            .liquidBackground()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기", action: onClose)
                }
            }
            .confirmationDialog("오늘 기록을 삭제할까요?", isPresented: $showingDeleteTodayConfirm, titleVisibility: .visible) {
                Button("오늘 기록 삭제", role: .destructive) {
                    deleteTodayRecords()
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("오늘 음식 기록과 오늘 선택한 운동 기록만 삭제합니다.")
            }
            .confirmationDialog("샘플 데이터로 초기화할까요?", isPresented: $showingResetSampleConfirm, titleVisibility: .visible) {
                Button("샘플 데이터 초기화", role: .destructive) {
                    resetSampleData()
                    selectedTab = .today
                    onClose()
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("기존 식사/운동 기록을 지우고 테스트용 데이터와 기본 목표값을 넣습니다.")
            }
        }
    }

    private func deleteTodayRecords() {
        let today = Date.now.appDay
        meals.filter { $0.day == today }.forEach(modelContext.delete)
        exerciseChoices.filter { $0.day == today }.forEach(modelContext.delete)
    }

    private func resetSampleData() {
        meals.forEach(modelContext.delete)
        exerciseChoices.forEach(modelContext.delete)

        let goal = goals.first ?? NutritionGoal()
        if goals.isEmpty {
            modelContext.insert(goal)
        }
        goal.currentWeight = 72
        goal.targetWeight = 68
        goal.dailyCalories = 1800
        goal.dailyCarbs = 210
        goal.dailyProtein = 110
        goal.dailyFat = 55
        goal.updatedAt = .now

        modelContext.insert(
            MealLog(
                mealName: "한식 1인 상차림",
                mealType: .lunch,
                calories: 790,
                carbs: 96,
                protein: 49,
                fat: 24,
                ingredients: "밥, 국, 김치, 장조림, 계란말이",
                seasonings: "간장, 마늘, 참기름, 국물 양념",
                sourceSummary: "샘플 데이터"
            )
        )
        modelContext.insert(
            MealLog(
                mealName: "토마토 파스타",
                mealType: .dinner,
                calories: 720,
                carbs: 108,
                protein: 28,
                fat: 20,
                ingredients: "파스타면, 토마토소스, 올리브오일",
                seasonings: "마늘, 소금, 후추, 허브",
                sourceSummary: "샘플 데이터"
            )
        )
    }
}

struct MoreMenuActionRow: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(tint)
                    .frame(width: 44, height: 44)
                    .background(tint.opacity(0.13), in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.64))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassCard(tint: tint.opacity(0.08), cornerRadius: 20, interactive: true)
        }
        .buttonStyle(.plain)
    }
}

struct MoreMenuHelpCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("여러 음식 사진 처리 방식", systemImage: "sparkle.magnifyingglass")
                .font(.headline.weight(.bold))
            Text("한 장에 여러 음식이 있으면 먼저 한 끼 상차림으로 묶고, 음식별 평균 1인분을 합산합니다.")
                .font(.subheadline)
                .foregroundStyle(.primary.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
            Text("후보가 다르면 가장 비슷한 사진을 직접 선택하세요.")
                .font(.subheadline)
                .foregroundStyle(.primary.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            Label("판매용 분석 방식", systemImage: "lock.shield")
                .font(.headline.weight(.bold))
            Text("실제 서비스에서는 사진을 분석 서버로 보내고, 서버가 AI 인식과 영양 DB 검색을 처리합니다. 외부 연결 정보는 앱에 저장하지 않습니다.")
                .font(.subheadline)
                .foregroundStyle(.primary.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
            Text("칼로리와 영양소는 식단 관리를 돕는 추정값이며 의료 진단이나 처방이 아닙니다.")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .liquidGlassCard(tint: Color.blue.opacity(0.08), cornerRadius: 20, interactive: false)
    }
}

struct AppFloatingTabBar: View {
    @Binding var selectedTab: AppTab

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.title3.weight(.semibold))
                        Text(tab.title)
                            .font(.caption.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .foregroundStyle(selectedTab == tab ? Color.orange : Color.primary.opacity(0.82))
                    .background {
                        if selectedTab == tab {
                            Capsule()
                                .fill(Color.orange.opacity(0.20))
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay {
            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.72), Color.white.opacity(0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
        }
        .shadow(color: .white.opacity(0.24), radius: 10, x: -4, y: -4)
        .shadow(color: .black.opacity(0.22), radius: 28, y: 14)
    }
}

struct TodayDashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MealLog.createdAt, order: .reverse) private var meals: [MealLog]
    @Query private var goals: [NutritionGoal]
    @State private var showingCapture = false

    private var goal: NutritionGoal {
        goals.first ?? NutritionGoal()
    }

    private var todayMeals: [MealLog] {
        meals.filter { $0.day == Date.now.appDay }
    }

    private var totals: NutritionTotals {
        NutritionTotals(meals: todayMeals)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DailyScoreCard(totals: totals, goal: goal)

                EssentialNutritionCard(goal: goal)

                SectionHeader("오늘 먹은 음식")
                if todayMeals.isEmpty {
                    ContentUnavailableView(
                        "아직 기록이 없어요",
                        systemImage: "camera.viewfinder",
                        description: Text("음식 사진을 선택하고 AI 분석으로 가볍게 시작하세요.")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .background(.background.opacity(0.76), in: RoundedRectangle(cornerRadius: 24))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(todayMeals.enumerated()), id: \.element.id) { index, meal in
                            MealRow(meal: meal)
                                .padding(.vertical, 10)
                            if index < todayMeals.count - 1 {
                                Divider()
                                    .padding(.leading, 66)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.background.opacity(0.84), in: RoundedRectangle(cornerRadius: 24))
                }

                if totals.calories > goal.dailyCalories {
                    SectionHeader("오늘 저녁 추천")
                    OverageWarningCard(
                        title: "목표 초과",
                        message: "목표보다 \(formatNumber(totals.calories - goal.dailyCalories, unit: "kcal")) 더 먹었어요. 운동 탭에서 가볍게 상쇄할 코스를 고를 수 있어요.",
                        color: .red
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 24)
        }
        .toolbar {
            Button {
                showingCapture = true
            } label: {
                Label("음식 추가", systemImage: "camera.fill")
            }
        }
        .sheet(isPresented: $showingCapture) {
            NavigationStack {
                MealCaptureView()
            }
        }
        .onAppear {
            ensureGoal()
            seedTwoMonthSimulationIfNeeded()
            seedDemoOverageIfNeeded()
        }
    }

    private func ensureGoal() {
        if goals.isEmpty {
            modelContext.insert(NutritionGoal())
        }
    }

    private func deleteMeals(at offsets: IndexSet) {
        offsets.map { todayMeals[$0] }.forEach(modelContext.delete)
    }

    private func seedDemoOverageIfNeeded() {
        guard ProcessInfo.processInfo.arguments.contains("-demoOverage"),
              !ProcessInfo.processInfo.arguments.contains("-demoTwoMonths"),
              todayMeals.isEmpty else {
            return
        }
        modelContext.insert(
            MealLog(
                mealName: "비빔밥",
                mealType: .lunch,
                calories: 640,
                carbs: 92,
                protein: 24,
                fat: 19,
                ingredients: "밥, 나물, 달걀, 소고기, 참기름",
                seasonings: "고추장, 간장, 마늘, 참깨",
                sourceSummary: "데모 데이터"
            )
        )
        modelContext.insert(
            MealLog(
                mealName: "양념 치킨",
                mealType: .dinner,
                calories: 1320,
                carbs: 78,
                protein: 68,
                fat: 74,
                ingredients: "닭고기, 튀김옷, 식용유",
                seasonings: "고추장 양념, 설탕, 마늘, 간장",
                sourceSummary: "데모 데이터"
            )
        )
    }

    private func seedTwoMonthSimulationIfNeeded() {
        guard ProcessInfo.processInfo.arguments.contains("-demoTwoMonths"), meals.isEmpty else {
            return
        }

        let calendar = Calendar.current
        let today = Date.now.appDay
        let breakfastPool = [
            DemoMeal("그릭요거트 볼", .breakfast, 360, 48, 24, 9, "그릭요거트, 블루베리, 그래놀라, 꿀", "꿀, 시나몬"),
            DemoMeal("아보카도 토스트", .breakfast, 430, 42, 18, 22, "통밀빵, 아보카도, 달걀, 토마토", "소금, 후추, 올리브오일"),
            DemoMeal("단백질 쉐이크", .breakfast, 310, 26, 36, 7, "우유, 단백질 파우더, 바나나", "코코아 파우더")
        ]
        let lunchPool = [
            DemoMeal("비빔밥", .lunch, 640, 92, 24, 19, "밥, 나물, 달걀, 소고기, 참기름", "고추장, 간장, 마늘, 참깨"),
            DemoMeal("닭가슴살 샐러드", .lunch, 420, 30, 43, 14, "닭가슴살, 채소, 달걀, 병아리콩", "발사믹, 올리브오일"),
            DemoMeal("토마토 파스타", .lunch, 720, 108, 28, 20, "파스타면, 토마토, 새우, 양파", "마늘, 올리브오일, 바질")
        ]
        let dinnerPool = [
            DemoMeal("양념 치킨", .dinner, 980, 62, 54, 52, "닭고기, 튀김옷, 식용유", "고추장 양념, 설탕, 마늘, 간장"),
            DemoMeal("불고기 정식", .dinner, 780, 88, 42, 28, "밥, 소고기, 양파, 버섯, 상추", "간장, 설탕, 마늘, 참기름"),
            DemoMeal("마르게리타 피자", .dinner, 860, 98, 34, 36, "도우, 토마토소스, 모차렐라, 바질", "올리브오일, 소금")
        ]
        let snackPool = [
            DemoMeal("아메리카노와 견과", .snack, 180, 12, 6, 12, "아메리카노, 아몬드, 호두", "무가당"),
            DemoMeal("초콜릿 쿠키", .snack, 260, 36, 4, 12, "밀가루, 초콜릿, 버터", "설탕, 바닐라"),
            DemoMeal("프로틴 바", .snack, 230, 24, 20, 7, "단백질 크리스프, 견과, 코코아", "알룰로스")
        ]

        for offset in stride(from: 59, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else {
                continue
            }
            let index = 59 - offset
            let multiplier = 0.92 + Double((index * 7) % 17) / 100
            let isWeekend = calendar.isDateInWeekend(day)
            let hasSnack = index % 3 != 1 || isWeekend

            let mealsForDay = [
                breakfastPool[index % breakfastPool.count],
                lunchPool[(index / 2) % lunchPool.count],
                dinnerPool[(index + (isWeekend ? 2 : 0)) % dinnerPool.count]
            ] + (hasSnack ? [snackPool[(index + 1) % snackPool.count]] : [])

            var dayCalories = 0.0
            for meal in mealsForDay {
                let adjusted = meal.scaled(by: meal.mealType == .dinner && isWeekend ? multiplier + 0.12 : multiplier)
                dayCalories += adjusted.calories
                modelContext.insert(
                    MealLog(
                        mealName: adjusted.name,
                        mealType: adjusted.mealType,
                        day: day,
                        calories: adjusted.calories,
                        carbs: adjusted.carbs,
                        protein: adjusted.protein,
                        fat: adjusted.fat,
                        ingredients: adjusted.ingredients,
                        seasonings: adjusted.seasonings,
                        sourceSummary: "2달 가상 시뮬레이션 데이터",
                        createdAt: day,
                        updatedAt: day
                    )
                )
            }

            if dayCalories > goal.dailyCalories, index % 2 == 0 {
                let excess = dayCalories - goal.dailyCalories
                modelContext.insert(
                    ExerciseChoice(
                        day: day,
                        title: index % 4 == 0 ? "실내 자전거" : "빠른 걷기",
                        minutes: Int(ceil(excess / (index % 4 == 0 ? 8.0 : 5.2))),
                        caloriesBurned: excess,
                        note: "가상 시뮬레이션 운동 보정",
                        isCompleted: index % 5 != 0,
                        createdAt: day
                    )
                )
            }
        }
    }
}

struct DailyScoreCard: View {
    let totals: NutritionTotals
    let goal: NutritionGoal
    @State private var pulse = false

    private var isCalorieOver: Bool {
        totals.calories > goal.dailyCalories
    }

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 18) {
                    cardContent
                        .glassEffect(.regular.tint(glassTint).interactive(), in: .rect(cornerRadius: 26))
                }
            } else {
                cardContent
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26))
            }
        }
        .onAppear {
            guard isCalorieOver else { return }
            withAnimation(.easeInOut(duration: 0.90).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("AI 칼로리 코치", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.64))
                    Text(statusText)
                        .font(.title3.weight(.black))
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(formatNumber(totals.calories, unit: "kcal"))
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundStyle(isCalorieOver ? .red : .orange)
                        .opacity(isCalorieOver && pulse ? 0.42 : 1)
                        .scaleEffect(isCalorieOver && pulse ? 1.08 : 1)
                    if isCalorieOver {
                        Text("+\(formatNumber(totals.calories - goal.dailyCalories, unit: "kcal"))")
                            .font(.caption.weight(.black))
                            .foregroundStyle(.red)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.red.opacity(pulse ? 0.22 : 0.12), in: Capsule())
                            .opacity(pulse ? 0.45 : 1)
                            .scaleEffect(pulse ? 1.12 : 1)
                    }
                }
            }

            GoalProgressBar(
                value: totals.calories,
                target: goal.dailyCalories,
                color: isCalorieOver ? .red : .orange
            )

            HStack {
                NutrientStatusPill(title: "탄수", value: totals.carbs, target: goal.dailyCarbs, color: .blue)
                NutrientStatusPill(title: "단백질", value: totals.protein, target: goal.dailyProtein, color: .green)
                NutrientStatusPill(title: "지방", value: totals.fat, target: goal.dailyFat, color: .pink)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(18)
    }

    private var glassTint: Color {
        isCalorieOver ? Color.red.opacity(pulse ? 0.26 : 0.10) : Color.orange.opacity(0.12)
    }

    private var statusText: String {
        if totals.calories == 0 {
            return "첫 식사를 기록해볼까요?"
        }
        if totals.calories > goal.dailyCalories {
            return "저녁 운동으로 균형 맞추기"
        }
        return "오늘 흐름 좋아요"
    }
}

struct EssentialNutritionCard: View {
    let goal: NutritionGoal

    private var items: [EssentialNutrient] {
        [
            EssentialNutrient(title: "칼로리", value: formatNumber(goal.dailyCalories, unit: "kcal"), note: "하루 에너지", color: .orange),
            EssentialNutrient(title: "탄수화물", value: formatNumber(goal.dailyCarbs, unit: "g"), note: "활동 연료", color: .blue),
            EssentialNutrient(title: "단백질", value: formatNumber(goal.dailyProtein, unit: "g"), note: "근육 유지", color: .green),
            EssentialNutrient(title: "지방", value: formatNumber(goal.dailyFat, unit: "g"), note: "호르몬/포만감", color: .pink)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("하루 필수 영양소")
                        .font(.title3.weight(.black))
                    Text("오늘 기준으로 챙길 영양 목표")
                        .font(.subheadline)
                        .foregroundStyle(.primary.opacity(0.68))
                }
                Spacer()
                Image(systemName: "checklist.checked")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.orange)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(items) { item in
                    EssentialNutrientTile(item: item)
                }
            }

            HStack(spacing: 8) {
                EssentialMiniNutrientPill(title: "식이섬유", value: "25g+")
                EssentialMiniNutrientPill(title: "수분", value: "2L 전후")
            }
        }
        .padding(16)
        .liquidGlassCard(tint: Color.white.opacity(0.10), cornerRadius: 22, interactive: false)
    }
}

struct EssentialNutrient: Identifiable {
    let id = UUID()
    let title: String
    let value: String
    let note: String
    let color: Color
}

struct EssentialNutrientTile: View {
    let item: EssentialNutrient

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(item.title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary.opacity(0.62))
                .lineLimit(1)
            Text(item.value)
                .font(.headline.weight(.black))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Text(item.note)
                .font(.footnote)
                .foregroundStyle(item.color)
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .background(item.color.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.42), lineWidth: 1)
        }
        .shadow(color: .white.opacity(0.18), radius: 4, x: -2, y: -2)
        .shadow(color: item.color.opacity(0.14), radius: 10, y: 6)
    }
}

struct EssentialMiniNutrientPill: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary.opacity(0.62))
            Text(value)
                .font(.footnote.weight(.black))
                .foregroundStyle(.primary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.86)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(.white.opacity(0.18), in: Capsule())
        .overlay {
            Capsule()
                .stroke(Color.white.opacity(0.38), lineWidth: 1)
        }
    }
}

struct GoalProgressBar: View {
    let value: Double
    let target: Double
    let color: Color
    @State private var pulse = false

    private var progress: Double {
        min(value / max(target, 1), 1)
    }

    private var isOver: Bool {
        value > target
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ProgressView(value: progress)
                .tint(color)
            HStack {
                Text("목표 \(formatNumber(target, unit: "kcal"))")
                Spacer()
                Text(isOver ? "초과 \(formatNumber(value - target, unit: "kcal"))" : "남음 \(formatNumber(target - value, unit: "kcal"))")
                    .foregroundStyle(isOver ? .red : .primary.opacity(0.58))
                    .fontWeight(isOver ? .black : .regular)
                    .opacity(isOver && pulse ? 0.45 : 1)
                    .scaleEffect(isOver && pulse ? 1.10 : 1, anchor: .trailing)
            }
            .font(.footnote.weight(.semibold))
        }
        .onAppear {
            guard isOver else { return }
            withAnimation(.easeInOut(duration: 0.95).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

struct SectionHeader: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.title3.weight(.black))
            .foregroundStyle(.primary.opacity(0.72))
            .textCase(nil)
            .padding(.top, 4)
    }
}

struct NutrientStatusPill: View {
    let title: String
    let value: Double
    let target: Double
    let color: Color
    @State private var pulse = false

    private var isOver: Bool {
        value > target
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary.opacity(0.64))
                .lineLimit(1)
            Text("\(formatNumber(value)) / \(formatNumber(target))g")
                .font(.footnote.weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if isOver {
                Text("+\(formatNumber(value - target))g")
                    .font(.footnote.weight(.black))
                    .foregroundStyle(.red)
                    .opacity(pulse ? 0.45 : 1)
                    .scaleEffect(pulse ? 1.10 : 1)
            }
            ProgressView(value: min(value / max(target, 1), 1))
                .tint(isOver ? .red : color)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .background(statusBackground, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(isOver ? Color.red.opacity(pulse ? 0.70 : 0.25) : Color.white.opacity(0.18), lineWidth: isOver ? 1.8 : 1)
        }
        .shadow(color: isOver ? Color.red.opacity(pulse ? 0.24 : 0.06) : .clear, radius: pulse ? 10 : 2)
        .onAppear {
            guard isOver else { return }
            withAnimation(.easeInOut(duration: 0.95).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private var statusBackground: Color {
        isOver ? Color.red.opacity(pulse ? 0.22 : 0.08) : color.opacity(0.10)
    }
}

struct MealRow: View {
    let meal: MealLog

    var body: some View {
        HStack(spacing: 12) {
            FoodAvatar(meal: meal)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(meal.mealName)
                        .font(.headline.weight(.bold))
                    Text(meal.mealType)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.orange.opacity(0.14), in: Capsule())
                }
                Text("재료: \(meal.ingredients)")
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.64))
                    .lineLimit(1)
                Text("탄 \(formatNumber(meal.carbs))g · 단 \(formatNumber(meal.protein))g · 지 \(formatNumber(meal.fat))g")
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.52))
            }
            Spacer()
            Text(formatNumber(meal.calories, unit: "kcal"))
                .font(.subheadline.bold())
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 2)
    }
}

struct FoodAvatar: View {
    let meal: MealLog

    var body: some View {
        if let imageData = meal.imageData, let uiImage = UIImage(data: imageData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        } else {
            Text(FoodIcon.symbol(for: meal.mealName, ingredients: meal.ingredients))
                .font(.system(size: 30))
                .frame(width: 52, height: 52)
                .background(FoodIcon.tint(for: meal.mealName, ingredients: meal.ingredients), in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(.white.opacity(0.55), lineWidth: 1)
                }
                .accessibilityLabel(Text("\(meal.mealName) 아이콘"))
        }
    }
}

enum FoodIcon {
    static func symbol(for name: String, ingredients: String) -> String {
        let text = "\(name) \(ingredients)".lowercased()

        if text.contains("햄버거") || text.contains("버거") {
            return "🍔"
        }
        if text.contains("치킨") || text.contains("닭") {
            return "🍗"
        }
        if text.contains("콜라") || text.contains("사이다") || text.contains("주스") || text.contains("쥬스") || text.contains("음료") {
            return "🥤"
        }
        if text.contains("커피") || text.contains("아메리카노") {
            return "☕️"
        }
        if text.contains("라떼") || text.contains("우유") {
            return "🥛"
        }
        if text.contains("김치") {
            return "🥬"
        }
        if text.contains("삼겹살") || text.contains("고기") {
            return "🥩"
        }
        if text.contains("찌개") || text.contains("국") {
            return "🍲"
        }
        if text.contains("김") || text.contains("나물") || text.contains("콩나물") {
            return "🥬"
        }
        if text.contains("비빔밥") || text.contains("밥") || text.contains("정식") {
            return "🍚"
        }
        if text.contains("피자") {
            return "🍕"
        }
        if text.contains("파스타") || text.contains("스파게티") || text.contains("면") {
            return "🍝"
        }
        if text.contains("샐러드") || text.contains("채소") {
            return "🥗"
        }
        if text.contains("요거트") || text.contains("그릭") {
            return "🥣"
        }
        if text.contains("토스트") || text.contains("빵") {
            return "🥑"
        }
        if text.contains("쉐이크") { return "🥤" }
        if text.contains("쿠키") || text.contains("초콜릿") {
            return "🍪"
        }
        return "🍽️"
    }

    static func tint(for name: String, ingredients: String) -> LinearGradient {
        let text = "\(name) \(ingredients)".lowercased()
        let colors: [Color]

        if text.contains("콜라") || text.contains("사이다") || text.contains("주스") || text.contains("쥬스") || text.contains("음료") || text.contains("커피") || text.contains("라떼") || text.contains("우유") {
            colors = [Color.blue.opacity(0.18), Color.cyan.opacity(0.16)]
        } else if text.contains("치킨") || text.contains("피자") || text.contains("햄버거") || text.contains("버거") || text.contains("삼겹살") {
            colors = [Color.orange.opacity(0.22), Color.red.opacity(0.16)]
        } else if text.contains("샐러드") || text.contains("아보카도") || text.contains("채소") || text.contains("김치") || text.contains("나물") || text.contains("콩나물") || text.contains("김") {
            colors = [Color.green.opacity(0.22), Color.mint.opacity(0.16)]
        } else if text.contains("파스타") || text.contains("토마토") {
            colors = [Color.red.opacity(0.18), Color.orange.opacity(0.16)]
        } else if text.contains("비빔밥") || text.contains("밥") || text.contains("정식") {
            colors = [Color.yellow.opacity(0.20), Color.orange.opacity(0.14)]
        } else {
            colors = [Color.orange.opacity(0.16), Color.white.opacity(0.22)]
        }

        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct DiaryView: View {
    @Query(sort: \MealLog.day, order: .reverse) private var meals: [MealLog]

    private var days: [Date] {
        Array(Set(meals.map(\.day))).sorted(by: >)
    }

    var body: some View {
        List {
            if days.isEmpty {
                ContentUnavailableView("월간 기록이 비어 있어요", systemImage: "calendar", description: Text("오늘 탭에서 첫 음식을 기록하세요."))
            } else {
                ForEach(days, id: \.self) { day in
                    let dayMeals = meals.filter { $0.day == day }
                    let totals = NutritionTotals(meals: dayMeals)
                    Section(day.formatted(date: .abbreviated, time: .omitted)) {
                        HStack {
                            Text("\(dayMeals.count)개 음식")
                            Spacer()
                            Text(formatNumber(totals.calories, unit: "kcal"))
                                .font(.headline)
                        }
                        ForEach(dayMeals) { meal in
                            MealRow(meal: meal)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }
}

struct GoalsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var goals: [NutritionGoal]
    @State private var editingGoal: NutritionGoal?

    private var goal: NutritionGoal {
        goals.first ?? NutritionGoal()
    }

    var body: some View {
        List {
            Section("몸무게") {
                GoalMetricRow(title: "현재 몸무게", value: formatNumber(goal.currentWeight, unit: "kg"))
                GoalMetricRow(title: "목표 몸무게", value: formatNumber(goal.targetWeight, unit: "kg"))
                Text(goal.currentWeight > goal.targetWeight ? "목표까지 \(formatNumber(goal.currentWeight - goal.targetWeight, unit: "kg")) 남았어요." : "목표에 도달했어요. 유지 목표로 전환해도 좋아요.")
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.68))
            }

            Section("하루 목표 영양") {
                GoalMetricRow(title: "칼로리", value: formatNumber(goal.dailyCalories, unit: "kcal"))
                GoalMetricRow(title: "탄수화물", value: formatNumber(goal.dailyCarbs, unit: "g"))
                GoalMetricRow(title: "단백질", value: formatNumber(goal.dailyProtein, unit: "g"))
                GoalMetricRow(title: "지방", value: formatNumber(goal.dailyFat, unit: "g"))
            }

            Section("앱 방향") {
                Text("사진으로 식사를 기록하고, 하루·월 단위로 목표 달성을 확인하는 다이어트 코치 앱입니다.")
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.68))
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .toolbar {
            Button("수정") {
                ensureGoal()
                editingGoal = goals.first
            }
        }
        .sheet(item: $editingGoal) { goal in
            NavigationStack {
                GoalEditorView(goal: goal)
            }
        }
        .onAppear(perform: ensureGoal)
    }

    private func ensureGoal() {
        if goals.isEmpty {
            modelContext.insert(NutritionGoal())
        }
    }
}

struct GoalMetricRow: View {
    let title: String
    let value: String

    var body: some View {
        LabeledContent(title, value: value)
    }
}

struct ExerciseView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MealLog.createdAt, order: .reverse) private var meals: [MealLog]
    @Query private var goals: [NutritionGoal]
    @Query(sort: \ExerciseChoice.createdAt, order: .reverse) private var choices: [ExerciseChoice]

    private var goal: NutritionGoal {
        goals.first ?? NutritionGoal()
    }

    private var todayMeals: [MealLog] {
        meals.filter { $0.day == Date.now.appDay }
    }

    private var todayChoices: [ExerciseChoice] {
        choices.filter { $0.day == Date.now.appDay }
    }

    private var excessCalories: Double {
        max(NutritionTotals(meals: todayMeals).calories - goal.dailyCalories, 0)
    }

    var body: some View {
        List {
            Section("오늘 균형") {
                if excessCalories <= 0 {
                    ContentUnavailableView("운동 보정이 필요 없어요", systemImage: "checkmark.seal", description: Text("목표 안에서 잘 관리 중입니다."))
                } else {
                    Text("목표보다 \(formatNumber(excessCalories, unit: "kcal")) 초과했어요. 추천 운동으로 균형을 맞춰보세요.")
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.68))
                }
            }

            if excessCalories > 0 {
                Section("추천 운동 · 빠른 순") {
                    ForEach(Array(ExercisePlanner.recommendations(for: excessCalories).enumerated()), id: \.element.id) { index, recommendation in
                        Button {
                            choose(recommendation)
                        } label: {
                            ExerciseRecommendationRow(rank: index + 1, recommendation: recommendation)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !todayChoices.isEmpty {
                Section("선택한 운동") {
                    ForEach(todayChoices) { choice in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(choice.title)
                                    .font(.headline)
                                Text("\(choice.minutes)분 · \(formatNumber(choice.caloriesBurned, unit: "kcal"))")
                                    .font(.footnote)
                                    .foregroundStyle(.primary.opacity(0.62))
                            }
                            Spacer()
                            Button(choice.isCompleted ? "완료" : "하기") {
                                choice.isCompleted.toggle()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private func choose(_ recommendation: ExerciseRecommendation) {
        modelContext.insert(
            ExerciseChoice(
                title: recommendation.title,
                minutes: recommendation.minutes,
                caloriesBurned: recommendation.caloriesBurned,
                note: recommendation.note
            )
        )
    }
}

struct ExerciseRecommendationRow: View {
    let rank: Int
    let recommendation: ExerciseRecommendation

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(spacing: 2) {
                Text("\(rank)")
                    .font(.headline.weight(.black))
                Text("순위")
                    .font(.caption2.weight(.bold))
            }
                .foregroundStyle(rank == 1 ? .red : .orange)
                .frame(width: 38, height: 38)
                .background((rank == 1 ? Color.red : Color.orange).opacity(0.13), in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(recommendation.title)
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    if rank == 1 {
                        Text("최고효율")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(.red)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.red.opacity(0.12), in: Capsule())
                    }
                }
                Text("\(formatNumber(recommendation.caloriesBurned, unit: "kcal")) 소비 · 분당 \(formatNumber(recommendation.caloriesPerMinute, unit: "kcal"))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(rank == 1 ? .red : .orange)
                Text(recommendation.note)
                    .font(.footnote)
                    .foregroundStyle(.primary.opacity(0.62))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Text("\(recommendation.minutes)분")
                .font(.subheadline.weight(.black))
                .foregroundStyle(.orange)
                .frame(minWidth: 50, alignment: .trailing)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

struct NutritionTotals {
    let calories: Double
    let carbs: Double
    let protein: Double
    let fat: Double

    init(meals: [MealLog]) {
        calories = meals.reduce(0) { $0 + $1.calories }
        carbs = meals.reduce(0) { $0 + $1.carbs }
        protein = meals.reduce(0) { $0 + $1.protein }
        fat = meals.reduce(0) { $0 + $1.fat }
    }
}

private struct DemoMeal {
    let name: String
    let mealType: MealType
    let calories: Double
    let carbs: Double
    let protein: Double
    let fat: Double
    let ingredients: String
    let seasonings: String

    init(
        _ name: String,
        _ mealType: MealType,
        _ calories: Double,
        _ carbs: Double,
        _ protein: Double,
        _ fat: Double,
        _ ingredients: String,
        _ seasonings: String
    ) {
        self.name = name
        self.mealType = mealType
        self.calories = calories
        self.carbs = carbs
        self.protein = protein
        self.fat = fat
        self.ingredients = ingredients
        self.seasonings = seasonings
    }

    func scaled(by multiplier: Double) -> DemoMeal {
        DemoMeal(
            name,
            mealType,
            calories * multiplier,
            carbs * multiplier,
            protein * multiplier,
            fat * multiplier,
            ingredients,
            seasonings
        )
    }
}

struct OverageWarningCard: View {
    let title: String
    let message: String
    let color: Color
    @State private var pulse = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(color)
                .font(.title3)
                .opacity(pulse ? 0.42 : 1)
                .scaleEffect(pulse ? 1.10 : 1)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(color)
                    .lineLimit(1)
                Text(message)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.primary.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .liquidGlassCard(tint: color.opacity(pulse ? 0.26 : 0.10), cornerRadius: 18, interactive: false)
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(color.opacity(pulse ? 0.70 : 0.25), lineWidth: 2)
        }
        .shadow(color: color.opacity(pulse ? 0.24 : 0.08), radius: pulse ? 12 : 3)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.65).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

extension View {
    @ViewBuilder
    func liquidGlassCard(tint: Color = .white.opacity(0.08), cornerRadius: CGFloat = 22, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.tint(tint).interactive(), in: .rect(cornerRadius: cornerRadius))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .stroke(.white.opacity(0.34), lineWidth: 1)
                    }
                    .shadow(color: .white.opacity(0.18), radius: 8, x: -4, y: -4)
                    .shadow(color: .black.opacity(0.16), radius: 24, y: 12)
            } else {
                self.glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .stroke(.white.opacity(0.34), lineWidth: 1)
                    }
                    .shadow(color: .white.opacity(0.18), radius: 8, x: -4, y: -4)
                    .shadow(color: .black.opacity(0.14), radius: 22, y: 11)
            }
        } else {
            self
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.78), Color.white.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                }
                .shadow(color: .white.opacity(0.22), radius: 8, x: -4, y: -4)
                .shadow(color: .black.opacity(0.16), radius: 24, y: 12)
        }
    }

    func liquidBackground() -> some View {
        self
            .background(
                LinearGradient(
                    colors: [
                        Color.orange.opacity(0.14),
                        Color.mint.opacity(0.10),
                        Color(.systemBackground)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [MealLog.self, NutritionGoal.self, ExerciseChoice.self], inMemory: true)
}
