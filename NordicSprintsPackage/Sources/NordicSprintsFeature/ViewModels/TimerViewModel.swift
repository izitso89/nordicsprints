import Foundation
import SwiftUI
import Combine
import AVFoundation
import HealthKit

public enum WorkoutPhase {
    case notStarted
    case getReady
    case sprint
    case walk
    case rest  // Rest between rounds
    case completed
    case paused
}

@MainActor
public class TimerViewModel: ObservableObject {
    @Published public var currentPhase: WorkoutPhase = .notStarted
    @Published public var timeRemaining: TimeInterval = 0
    @Published public var currentRound: Int = 0
    @Published public var progress: Double = 0
    @Published public var heartRate: Int = 0
    @Published public var isInTargetZone: Bool = false
    @Published public var isPaused: Bool = false
    @Published public var totalElapsedTime: TimeInterval = 0
    @Published public var ringSweepToggle: Bool = false
    @Published public var ringSweepStrong: Bool = false
    private var actualPhaseBeforePause: WorkoutPhase = .notStarted  // Track the actual phase when paused
    private var lastEnergyKcal: Double = 0
    private var lastDistanceKm: Double = 0
    
    public var workout: WorkoutTemplate?
    private var timer: Timer?
    private var totalPhaseTime: TimeInterval = 0
    private var workoutStartTime: Date?
    private var phaseStartDate: Date?
    private var synthesizer = AVSpeechSynthesizer()
    private var audioSession = AVAudioSession.sharedInstance()
    private var healthKitManager = HealthKitManager.shared
    private var cancellables: Set<AnyCancellable> = []
    private let haptics = HapticsManager.shared
    private let audioManager = AudioManager.shared
    @Published public var highContrastMode: Bool = false
    @Published public var showEtaChips: Bool = true
    private var sessionId: String?
    private var sessionStartDate: Date?
    private var hrSum: Int = 0
    private var hrCount: Int = 0
    private var hrMax: Int = 0
    private var voiceEnabled: Bool = true
    private var countdownEnabled: Bool = true
    private var hapticEnabled: Bool = true
    private var hasPlayedHalfTimeAlert: Bool = false
    private var hasPlayedWorkoutMidpointAlert: Bool = false
    private var totalWorkoutDuration: TimeInterval = 0
    
    public var estimatedMaxHeartRate: Int { healthKitManager.estimatedMaxHeartRate }
    
    public var phaseText: String {
        switch currentPhase {
        case .notStarted:
            return "Ready to Start"
        case .getReady:
            return "Get Ready!"
        case .sprint:
            return "SPRINT!"
        case .walk:
            return "Walk"
        case .rest:
            return "Rest"
        case .completed:
            return "Workout Complete!"
        case .paused:
            return "Paused"
        }
    }
    
    public var phaseColor: Color {
        switch currentPhase {
        case .sprint:
            return .red
        case .walk:
            return .green
        case .rest:
            return .blue
        case .getReady:
            return .orange
        case .completed:
            return .blue
        default:
            return .gray
        }
    }
    
    public var timeRemainingText: String {
        let minutes = Int(timeRemaining) / 60
        let seconds = Int(timeRemaining) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    public var elapsedTimeText: String {
        let minutes = Int(totalElapsedTime) / 60
        let seconds = Int(totalElapsedTime) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    public var roundText: String {
        guard let workout = workout else { return "" }
        return "Round \(currentRound) of \(workout.rounds)"
    }
    
    public var targetHeartRateText: String {
        guard let workout = workout else { return "--" }
        let maxHR = estimatedMaxHeartRate
        
        let targetHR = currentPhase == .sprint ?
            Int(Double(maxHR) * workout.targetHeartRatePercentage) :
            Int(Double(maxHR) * workout.recoveryHeartRatePercentage)
        
        return "Target: \(targetHR) bpm"
    }
    
    public init() {
        setupAudioSession()
        setupHealthKit()
        loadSettings()
    }

    private func loadSettings() {
        let s = DatabaseManager.shared.getUserSettings()
        voiceEnabled = s.voiceEnabled
        countdownEnabled = s.countdownEnabled
        hapticEnabled = s.hapticEnabled
        highContrastMode = (s.theme == "high_contrast")
        showEtaChips = s.showEtaChips
    }
    
    private func setupAudioSession() {
        do {
            try audioSession.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try audioSession.setActive(true)
        } catch {
            print("Failed to setup audio session: \(error)")
        }
    }
    
    private func setupHealthKit() {
        print("⚙️ TimerViewModel: Setting up HealthKit...")
        
        // Subscribe to HealthKit heart rate updates
        healthKitManager.$currentHeartRate
            .receive(on: DispatchQueue.main)
            .sink { [weak self] rate in
                guard let self = self else { return }
                
                print("📱 TimerViewModel: Received heart rate update: \(rate) BPM")
                
                // Only use HealthKit data if we're getting real values
                if rate > 0 {
                    let oldRate = self.heartRate
                    self.heartRate = rate
                    self.updateTargetZoneStatus()
                    
                    print("📱 TimerViewModel: Heart rate changed: \(oldRate) → \(self.heartRate) BPM")
                    print("   In target zone: \(self.isInTargetZone)")
                    
                    // accumulate metrics during active phases
                    if self.currentPhase == .sprint || self.currentPhase == .walk {
                        self.hrSum += rate
                        self.hrCount += 1
                        self.hrMax = max(self.hrMax, rate)
                        print("   Metrics - Avg: \(self.hrSum/max(1, self.hrCount)), Max: \(self.hrMax)")
                    }
                } else {
                    // Keep heart rate at 0 if no real data
                    if self.heartRate != 0 {
                        print("📱 TimerViewModel: No heart rate data, resetting to 0")
                    }
                    self.heartRate = 0
                }
            }
            .store(in: &cancellables)

        // Mirror totals for UI convenience
        healthKitManager.$currentActiveEnergy
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        healthKitManager.$currentDistance
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        
        // Check if HealthKit is already authorized (should be from app startup)
        if healthKitManager.isAuthorized {
            print("✅ TimerViewModel: HealthKit already authorized")
        } else {
            print("⚠️ TimerViewModel: HealthKit not authorized - permissions should be requested on app startup")
        }
    }
    
    public func startWorkout(with template: WorkoutTemplate) {
        workout = template
        currentRound = 1
        currentPhase = .getReady
        totalPhaseTime = 3
        timeRemaining = totalPhaseTime
        phaseStartDate = Date()
        isPaused = false
        totalElapsedTime = 0
        workoutStartTime = nil  // Don't start counting elapsed time until actual workout begins
        sessionId = UUID().uuidString
        sessionStartDate = nil
        hrSum = 0; hrCount = 0; hrMax = 0
        lastEnergyKcal = HealthKitManager.shared.currentActiveEnergy
        lastDistanceKm = HealthKitManager.shared.currentDistance
        hasPlayedWorkoutMidpointAlert = false
        
        // Calculate total workout duration for midpoint alert
        totalWorkoutDuration = template.totalDuration
        
        // Start HealthKit workout session and heart rate monitoring
        Task {
            print("🏃 TimerViewModel: Starting HealthKit workout session...")
            await healthKitManager.startWorkoutSession(workoutType: .running)
            print("🏃 TimerViewModel: HealthKit workout session started")
            
            // Check current heart rate status
            let currentHR = healthKitManager.currentHeartRate
            print("🏃 TimerViewModel: Current heart rate after session start: \(currentHR) BPM")
        }
        
        speak("Get ready")
        startTimer()
    }
    
    public func pauseWorkout() {
        isPaused = true
        actualPhaseBeforePause = currentPhase  // Save the actual phase before pausing
        currentPhase = .paused
        timer?.invalidate()
        timer = nil
    }
    
    public func resumeWorkout() {
        isPaused = false
        // Restore the actual phase that was saved when paused
        currentPhase = actualPhaseBeforePause
        // Re-anchor the phase start based on remaining time
        if totalPhaseTime > 0 {
            phaseStartDate = Date().addingTimeInterval(-(totalPhaseTime - timeRemaining))
        }
        startTimer()
    }

    // MARK: - User actions
    public func toggleStartPause(with template: WorkoutTemplate) {
        switch currentPhase {
        case .notStarted, .completed:
            startWorkout(with: template)
        case .paused:
            resumeWorkout()
        default:
            pauseWorkout()
        }
    }

    public func skipPhase() {
        guard workout != nil else { return }
        
        // If paused, restore the actual phase temporarily for the transition
        let wasPaused = isPaused
        if currentPhase == .paused {
            currentPhase = actualPhaseBeforePause
        }
        
        // Now transition to the next phase
        transitionToNextPhase()
        
        // If we were paused, save the new phase and go back to paused state
        if wasPaused {
            actualPhaseBeforePause = currentPhase  // Save the new phase we just transitioned to
            currentPhase = .paused
            isPaused = true  // Ensure we stay paused
            // Don't let the new phase start counting time until resumed
            phaseStartDate = nil
        }
    }

    public func resetWorkout() {
        // Reset to not started state but keep workout reference
        timer?.invalidate()
        timer = nil
        currentPhase = .notStarted
        currentRound = 0
        timeRemaining = 0
        progress = 0
        isPaused = false
        totalElapsedTime = 0
        workoutStartTime = nil
        phaseStartDate = nil
    }

    public func nudgeTime(by seconds: TimeInterval) {
        guard totalPhaseTime > 0 else { return }
        timeRemaining = min(totalPhaseTime, max(0, timeRemaining + seconds))
        if timeRemaining == 0 {
            transitionToNextPhase()
        }
    }
    
    public func stopWorkout() {
        timer?.invalidate()
        timer = nil
        currentPhase = .notStarted
        currentRound = 0
        timeRemaining = 0
        progress = 0
        isPaused = false
        totalElapsedTime = 0
        workoutStartTime = nil
        phaseStartDate = nil
        heartRate = 0
        
        // End HealthKit workout session
        Task {
            await healthKitManager.endWorkoutSession()
        }
    }
    
    public func discardCompletedWorkout() {
        // If workout was already saved, we need to remove it from the database
        if let _ = self.workout, currentPhase == .completed {
            Task {
                // Remove the most recent workout entry for this template
                // Note: DatabaseManager doesn't have a delete method yet, 
                // so for now we just reset state without deleting from DB
                // TODO: Add delete functionality to DatabaseManager if needed
            }
        }
        
        // Reset all state
        timer?.invalidate()
        timer = nil
        currentPhase = .notStarted
        currentRound = 0
        timeRemaining = 0
        progress = 0
        isPaused = false
        totalElapsedTime = 0
        workoutStartTime = nil
        phaseStartDate = nil
        heartRate = 0
        
        // End HealthKit session without saving
        Task {
            await healthKitManager.endWorkoutSession()
        }
    }
    
    private func determinePhaseFromTimeRemaining() {
        guard let workout = workout, timeRemaining > 0 else { return }
        
        if currentRound > 0 && currentRound <= workout.rounds {
            currentPhase = timeRemaining > workout.walkDuration ? .sprint : .walk
        }
    }
    
    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            Task { @MainActor in
                self.updateTimer()
            }
        }
    }
    
    private func updateTimer() {
        guard !isPaused else { return }
        
        // Derive remaining time from wall-clock for accuracy
        if let phaseStart = phaseStartDate {
            let elapsed = Date().timeIntervalSince(phaseStart)
            let remaining = totalPhaseTime - elapsed
            timeRemaining = max(0, remaining)
            if totalPhaseTime > 0 {
                progress = min(1.0, max(0.0, elapsed / totalPhaseTime))
                
                // Check for half-time alert (50% completion)
                if !hasPlayedHalfTimeAlert && progress >= 0.5 && (currentPhase == .sprint || currentPhase == .walk) {
                    audioManager.playHalfTimeAlert()
                    hasPlayedHalfTimeAlert = true
                }
            } else {
                progress = 0
            }
        }

        // Update elapsed time only during actual workout (not during get ready)
        if currentPhase != .getReady, let startTime = workoutStartTime {
            totalElapsedTime = Date().timeIntervalSince(startTime)
            
            // Check for overall workout midpoint (50% of total workout)
            if !hasPlayedWorkoutMidpointAlert && totalWorkoutDuration > 0 {
                let overallProgress = totalElapsedTime / totalWorkoutDuration
                if overallProgress >= 0.5 {
                    audioManager.playHalfTimeAlert()
                    hasPlayedWorkoutMidpointAlert = true
                    // Announce midpoint reached
                    if voiceEnabled {
                        speak("Halfway there!")
                    }
                }
            }
        }
        
        if timeRemaining <= 0 {
            transitionToNextPhase()
        } else if timeRemaining <= 3 && timeRemaining.truncatingRemainder(dividingBy: 1) < 0.1 {
            // Countdown for last 3 seconds of any phase
            let countdown = Int(timeRemaining)
            
            // Use AudioManager for countdown beeps
            audioManager.playCountdownBeep(secondsRemaining: countdown)
            
            // Optionally still use voice for get ready phase
            if currentPhase == .getReady && voiceEnabled {
                speakCountdown(countdown + 1)
            }
        }
    }
    
    private func transitionToNextPhase() {
        guard let workout = workout else { return }
        
        // Reset half-time alert flag for new phase
        hasPlayedHalfTimeAlert = false
        
        switch currentPhase {
        case .getReady:
            currentPhase = .sprint
            timeRemaining = workout.sprintDuration
            totalPhaseTime = workout.sprintDuration
            workoutStartTime = Date()  // Start counting elapsed time when actual workout begins
            phaseStartDate = Date()
            progress = 0
            if sessionStartDate == nil { sessionStartDate = Date() }
            
            // Use AudioManager for phase transition sounds
            audioManager.playPhaseTransition(to: .sprint)
            if voiceEnabled { speak("Go!") }
            
            ringSweepStrong = false
            ringSweepToggle.toggle()
        
        case .sprint:
            currentPhase = .walk
            timeRemaining = workout.walkDuration
            totalPhaseTime = workout.walkDuration
            phaseStartDate = Date()
            progress = 0
            
            // Use AudioManager for phase transition sounds
            audioManager.playPhaseTransition(to: .walk)
            if voiceEnabled { speak("Walk") }
            
            ringSweepStrong = false
            ringSweepToggle.toggle()
        
        case .walk:
            if currentRound < workout.rounds {
                // Check if there's rest between rounds
                if workout.restBetweenRounds > 0 {
                    // Transition to rest phase
                    currentPhase = .rest
                    timeRemaining = workout.restBetweenRounds
                    totalPhaseTime = workout.restBetweenRounds
                    phaseStartDate = Date()
                    progress = 0
                    
                    // Use AudioManager for phase transition sounds
                    audioManager.playPhaseTransition(to: .rest)
                    if voiceEnabled { speak("Rest between rounds") }
                    
                    ringSweepStrong = false
                    ringSweepToggle.toggle()
                } else {
                    // No rest, go directly to next sprint
                    startNextRound()
                }
            } else {
                completeWorkout()
            }
        
        case .rest:
            // After rest, start the next round
            startNextRound()
            
        default:
            break
        }
    }
    
    private func startNextRound() {
        guard let workout = workout else { return }
        
        // Update tracking values for the next round
        let nowKcal = HealthKitManager.shared.currentActiveEnergy
        let nowKm = HealthKitManager.shared.currentDistance
        lastEnergyKcal = nowKcal
        lastDistanceKm = nowKm
        
        // Visual and haptic feedback for round transition
        ringSweepToggle.toggle()
        currentRound += 1
        currentPhase = .sprint
        timeRemaining = workout.sprintDuration
        totalPhaseTime = workout.sprintDuration
        phaseStartDate = Date()
        progress = 0
        
        // Use AudioManager for phase transition sounds
        audioManager.playPhaseTransition(to: .sprint)
        if voiceEnabled { speak("Sprint!") }
        
        ringSweepStrong = false
        ringSweepToggle.toggle()
    }
    
    public func completeWorkout() {
        timer?.invalidate()
        timer = nil
        currentPhase = .completed
        timeRemaining = 0
        progress = 1.0
        // Visual feedback for completion
        ringSweepStrong = true
        ringSweepToggle.toggle()
        
        // Use AudioManager for completion sounds
        audioManager.playPhaseTransition(to: .completed)
        if voiceEnabled { speak("Workout complete! Great job!") }
        
        // Save to local database
        saveWorkoutSession()
        
        // Save to HealthKit
        Task {
            print("💾 Saving workout to HealthKit...")
            await healthKitManager.endWorkoutSession()
            print("✅ Workout saved to HealthKit")
        }
    }
    
    private func saveWorkoutSession() {
        guard let template = workout,
              let started = sessionStartDate else { return }
        let completed = Date()
        let avgHR: Double? = hrCount > 0 ? Double(hrSum) / Double(hrCount) : nil
        let maxHR: Double? = hrCount > 0 ? Double(hrMax) : nil
        let kcal = HealthKitManager.shared.currentActiveEnergy
        _ = DatabaseManager.shared.insertWorkoutSession(
            templateId: template.id,
            startedAt: started,
            completedAt: completed,
            totalDuration: totalElapsedTime,
            roundsCompleted: currentRound,
            averageHeartRate: avgHR,
            maxHeartRate: maxHR,
            caloriesBurned: kcal,
            distanceKm: HealthKitManager.shared.currentDistance,
            notes: nil
        )
    }
    
    private func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.5
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        
        synthesizer.speak(utterance)
    }

    // Escalating countdown tones via speech pitch
    private func speakCountdown(_ value: Int) {
        let utterance = AVSpeechUtterance(string: "\(value)")
        utterance.rate = 0.5
        // escalate pitch slightly as countdown approaches 1
        let base: Float = 0.9
        let step: Float = 0.05
        let pitch = base + step * Float(max(0, 4 - value))
        utterance.pitchMultiplier = pitch
        utterance.volume = 1.0
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synthesizer.speak(utterance)
    }

    private func updateTargetZoneStatus() {
        guard let workout = workout else { return }
        let maxHR = estimatedMaxHeartRate
        
        let targetMin: Double
        let targetMax: Double
        
        if currentPhase == .sprint {
            targetMin = Double(maxHR) * (workout.targetHeartRatePercentage - 0.05)
            targetMax = Double(maxHR) * (workout.targetHeartRatePercentage + 0.05)
        } else if currentPhase == .walk {
            targetMin = Double(maxHR) * (workout.recoveryHeartRatePercentage - 0.05)
            targetMax = Double(maxHR) * (workout.recoveryHeartRatePercentage + 0.05)
        } else {
            isInTargetZone = false
            return
        }
        
        isInTargetZone = Double(heartRate) >= targetMin && Double(heartRate) <= targetMax
    }
    
    public func updateHeartRate(_ newRate: Int) {
        heartRate = newRate
        
        guard let workout = workout else { return }
        let maxHR = estimatedMaxHeartRate
        
        let targetMin: Double
        let targetMax: Double
        
        if currentPhase == .sprint {
            targetMin = Double(maxHR) * (workout.targetHeartRatePercentage - 0.05)
            targetMax = Double(maxHR) * (workout.targetHeartRatePercentage + 0.05)
        } else {
            targetMin = Double(maxHR) * (workout.recoveryHeartRatePercentage - 0.05)
            targetMax = Double(maxHR) * (workout.recoveryHeartRatePercentage + 0.05)
        }
        
        isInTargetZone = Double(heartRate) >= targetMin && Double(heartRate) <= targetMax
    }
}
