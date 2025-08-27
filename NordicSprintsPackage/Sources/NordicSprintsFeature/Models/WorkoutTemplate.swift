import Foundation
import SwiftUI

public enum WorkoutType: String, Codable, CaseIterable {
    case hiit = "HIIT"
    case tabata = "Tabata"
    case emom = "EMOM"
    case pyramid = "Pyramid"
    case circuit = "Circuit"
    
    var defaultIcon: String {
        switch self {
        case .hiit: return "figure.run"
        case .tabata: return "flame.fill"
        case .emom: return "clock.fill"
        case .pyramid: return "triangle.fill"
        case .circuit: return "arrow.triangle.2.circlepath"
        }
    }
    
    var defaultColor: String {
        switch self {
        case .hiit: return "blue"
        case .tabata: return "red"
        case .emom: return "green"
        case .pyramid: return "purple"
        case .circuit: return "orange"
        }
    }
}

public struct WorkoutTemplate: Identifiable, Codable, Hashable {
    public let id: String
    public var name: String
    public var workoutType: WorkoutType
    public var sprintDuration: TimeInterval
    public var walkDuration: TimeInterval
    public var rounds: Int
    public var workRestRatio: String
    public var targetHeartRatePercentage: Double
    public var recoveryHeartRatePercentage: Double
    public var icon: String
    public var color: String
    public var description: String
    public var isCustom: Bool
    
    // EMOM specific
    public var emomDuration: TimeInterval? // Duration for each minute
    public var emomTargetReps: Int? // Target reps for EMOM
    
    // Rest between rounds
    public var restBetweenRounds: TimeInterval = 0 // Rest period between rounds (0 = no rest)
    
    // Pyramid specific
    public var pyramidSteps: [TimeInterval]? // Duration for each pyramid level
    public var pyramidIncludeRest: Bool = true // Whether to include rest at peak
    
    public init(
        id: String = UUID().uuidString,
        name: String,
        workoutType: WorkoutType = .hiit,
        sprintDuration: TimeInterval,
        walkDuration: TimeInterval,
        rounds: Int,
        targetHeartRatePercentage: Double = 0.85,
        recoveryHeartRatePercentage: Double = 0.55,
        icon: String? = nil,
        color: String? = nil,
        description: String = "",
        isCustom: Bool = false,
        emomDuration: TimeInterval? = nil,
        emomTargetReps: Int? = nil,
        restBetweenRounds: TimeInterval = 0,
        pyramidSteps: [TimeInterval]? = nil,
        pyramidIncludeRest: Bool = true
    ) {
        self.id = id
        self.name = name
        self.workoutType = workoutType
        self.sprintDuration = sprintDuration
        self.walkDuration = walkDuration
        self.rounds = rounds
        self.targetHeartRatePercentage = targetHeartRatePercentage
        self.recoveryHeartRatePercentage = recoveryHeartRatePercentage
        self.icon = icon ?? workoutType.defaultIcon
        self.color = color ?? workoutType.defaultColor
        self.description = description
        self.isCustom = isCustom
        self.emomDuration = emomDuration
        self.emomTargetReps = emomTargetReps
        self.restBetweenRounds = restBetweenRounds
        self.pyramidSteps = pyramidSteps
        self.pyramidIncludeRest = pyramidIncludeRest
        
        let ratio = sprintDuration / walkDuration
        if ratio < 1 {
            self.workRestRatio = "1:\(Int(1/ratio))"
        } else {
            self.workRestRatio = "\(Int(ratio)):1"
        }
    }
    
    // Convenience initializer for Tabata
    public static func tabata(name: String = "Tabata") -> WorkoutTemplate {
        WorkoutTemplate(
            name: name,
            workoutType: .tabata,
            sprintDuration: 20,
            walkDuration: 10,
            rounds: 8,
            targetHeartRatePercentage: 0.90,
            recoveryHeartRatePercentage: 0.60,
            description: "Classic Tabata: 20s all-out effort, 10s rest × 8 rounds (4 minutes total)"
        )
    }
    
    // Convenience initializer for EMOM
    public static func emom(
        name: String = "EMOM",
        rounds: Int = 10,
        targetReps: Int = 10
    ) -> WorkoutTemplate {
        WorkoutTemplate(
            name: name,
            workoutType: .emom,
            sprintDuration: 40, // Work duration within the minute
            walkDuration: 20,   // Rest duration within the minute
            rounds: rounds,
            targetHeartRatePercentage: 0.80,
            recoveryHeartRatePercentage: 0.65,
            description: "Every Minute on the Minute: \(targetReps) reps then rest",
            emomDuration: 60,
            emomTargetReps: targetReps
        )
    }
    
    // Convenience initializer for Pyramid
    public static func pyramid(
        name: String = "Pyramid",
        steps: [TimeInterval] = [20, 30, 40, 50, 40, 30, 20],
        restDuration: TimeInterval = 15,
        includeRest: Bool = true
    ) -> WorkoutTemplate {
        let totalSteps = steps.count * 2 - 1 // Up and down
        return WorkoutTemplate(
            name: name,
            workoutType: .pyramid,
            sprintDuration: steps.first ?? 30,
            walkDuration: restDuration,
            rounds: totalSteps,
            targetHeartRatePercentage: 0.85,
            recoveryHeartRatePercentage: 0.60,
            description: "Pyramid intervals: Build up and back down",
            pyramidSteps: steps,
            pyramidIncludeRest: includeRest
        )
    }
    
    public var totalDuration: TimeInterval {
        let roundDuration = sprintDuration + walkDuration
        let totalRoundTime = Double(rounds) * roundDuration
        let totalRestTime = Double(max(0, rounds - 1)) * restBetweenRounds
        return totalRoundTime + totalRestTime
    }
    
    public var totalDurationFormatted: String {
        let minutes = Int(totalDuration) / 60
        let seconds = Int(totalDuration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}