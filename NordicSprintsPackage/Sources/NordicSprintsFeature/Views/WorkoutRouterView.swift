import SwiftUI

public struct WorkoutRouterView: View {
    public let workout: WorkoutTemplate
    
    public init(workout: WorkoutTemplate) {
        self.workout = workout
    }
    
    public var body: some View {
        switch workout.workoutType {
        case .tabata:
            TabataTimerView(workout: workout)
        case .emom:
            EMOMTimerView(workout: workout)
        case .pyramid:
            PyramidTimerView(workout: workout)
        default:
            WorkoutTimerView(workout: workout)
        }
    }
}