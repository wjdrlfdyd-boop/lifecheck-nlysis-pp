import SwiftData
import SwiftUI

@main
struct LifeCheckApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [
            MealLog.self,
            NutritionGoal.self,
            ExerciseChoice.self
        ])
    }
}
