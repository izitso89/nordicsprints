import SwiftUI

struct PyramidTimerView: View {
    let workout: WorkoutTemplate
    @StateObject private var viewModel = TimerViewModel()
    @Environment(\.dismiss) private var dismiss
    
    @State private var pyramidPhases: [PyramidPhase] = []
    @State private var currentPhaseIndex = 0
    @State private var focusMode = false
    @State private var showingExitConfirmation = false
    
    init(workout: WorkoutTemplate) {
        self.workout = workout
    }
    
    struct PyramidPhase {
        let duration: TimeInterval
        let isWork: Bool
        let levelName: String
    }
    
    var body: some View {
        ZStack {
            // Dynamic gradient background
            LinearGradient(
                colors: backgroundColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.5), value: viewModel.currentPhase)
            
            VStack(spacing: 20) {
                // Header
                HStack {
                    Button(action: { 
                        if viewModel.currentPhase != .notStarted {
                            showingExitConfirmation = true
                        } else {
                            dismiss()
                        }
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing) {
                        Text("PYRAMID")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(.white.opacity(0.8))
                        Text("Level \(currentLevelNumber)")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                    }
                }
                .padding()
                
                // Pyramid visualization (hidden in focus mode)
                if !focusMode {
                    PyramidVisualization(
                        phases: pyramidPhases,
                        currentIndex: currentPhaseIndex
                    )
                    .frame(height: 120)
                    .padding(.horizontal)
                }
                
                Spacer()
                
                // Main timer display
                VStack(spacing: 10) {
                    Text(currentPhaseName)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                        .textCase(.uppercase)
                    
                    Text(viewModel.timeRemainingText)
                        .font(.system(size: focusMode ? 140 : 80, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    
                    // Current level indicator (simplified in focus mode)
                    if !focusMode {
                        Text(currentLevelDescription)
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
                
                Spacer()
                
                // Progress indicator
                VStack(spacing: 10) {
                    Text("Phase \(currentPhaseIndex + 1) of \(pyramidPhases.count)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                    
                    ProgressView(value: progressFraction)
                        .progressViewStyle(LinearProgressViewStyle(tint: .white))
                        .scaleEffect(y: 2)
                        .padding(.horizontal, 40)
                }
                
                // Heart rate (hidden in focus mode)
                if !focusMode && viewModel.heartRate > 0 {
                    HStack(spacing: 10) {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.red)
                        Text("\(viewModel.heartRate) BPM")
                            .font(.headline)
                            .monospacedDigit()
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.white.opacity(0.2)))
                }
                
                // Control buttons
                HStack(spacing: 40) {
                    Button(action: {
                        if viewModel.isPaused {
                            viewModel.resumeWorkout()
                        } else {
                            viewModel.pauseWorkout()
                        }
                    }) {
                        Image(systemName: viewModel.isPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(.white)
                            .frame(width: 70, height: 70)
                            .background(Circle().fill(Color.white.opacity(0.2)))
                    }
                    
                    Button(action: {
                        skipToNextPhase()
                    }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(.white)
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(Color.white.opacity(0.2)))
                    }
                }
                .padding(.bottom, 30)
            }
        }
        .preferredColorScheme(.dark)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: { focusMode.toggle() }) {
                    Image(systemName: focusMode ? "eye.circle.fill" : "eye.circle")
                        .font(.title3)
                        .foregroundStyle(focusMode ? .purple : .white.opacity(0.8))
                }
            }
        }
        .onAppear {
            setupPyramidPhases()
            startPyramidWorkout()
        }
        .onDisappear {
            if viewModel.currentPhase != .notStarted {
                viewModel.stopWorkout()
            }
        }
        .alert(viewModel.currentPhase == .completed ? "Pyramid Complete! 🏔️" : "Exit Pyramid?", isPresented: $showingExitConfirmation) {
            if viewModel.currentPhase == .completed {
                Button("Save Workout", role: .none) {
                    dismiss()
                }
                Button("Discard", role: .destructive) {
                    viewModel.discardCompletedWorkout()
                    dismiss()
                }
            } else {
                Button("Mark Complete", role: .none) {
                    viewModel.completeWorkout()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        dismiss()
                    }
                }
                Button("Continue Workout", role: .cancel) {}
                Button("Exit Without Saving", role: .destructive) {
                    viewModel.stopWorkout()
                    dismiss()
                }
            }
        } message: {
            if viewModel.currentPhase == .completed {
                Text("Incredible climb! You conquered all \(pyramidPhases.count) phases. Save to track your progress?")
            } else {
                Text("Phase \(currentPhaseIndex + 1) of \(pyramidPhases.count) - \(Int(progressFraction * 100))% complete")
            }
        }
        .onChange(of: viewModel.currentPhase) { oldValue, newValue in
            if newValue == .completed && currentPhaseIndex < pyramidPhases.count - 1 {
                // Move to next pyramid phase
                currentPhaseIndex += 1
                startNextPyramidPhase()
            }
        }
    }
    
    private func setupPyramidPhases() {
        guard let pyramidSteps = workout.pyramidSteps else { return }
        
        var phases: [PyramidPhase] = []
        let restDuration = workout.walkDuration
        
        // Build up phase (ascending)
        for (index, step) in pyramidSteps.enumerated() {
            let levelName = "Level \(index + 1)"
            phases.append(PyramidPhase(duration: step, isWork: true, levelName: levelName))
            if index < pyramidSteps.count - 1 || workout.pyramidIncludeRest {
                phases.append(PyramidPhase(duration: restDuration, isWork: false, levelName: "Rest"))
            }
        }
        
        // Peak rest (optional)
        if workout.pyramidIncludeRest {
            phases.append(PyramidPhase(duration: restDuration * 1.5, isWork: false, levelName: "Peak Rest"))
        }
        
        // Build down phase (descending)
        for (index, step) in pyramidSteps.reversed().enumerated() {
            let levelName = "Level \(pyramidSteps.count - index)"
            phases.append(PyramidPhase(duration: step, isWork: true, levelName: levelName))
            if index < pyramidSteps.count - 1 {
                phases.append(PyramidPhase(duration: restDuration, isWork: false, levelName: "Rest"))
            }
        }
        
        self.pyramidPhases = phases
    }
    
    private func startPyramidWorkout() {
        guard !pyramidPhases.isEmpty else { return }
        currentPhaseIndex = 0
        startNextPyramidPhase()
    }
    
    private func startNextPyramidPhase() {
        guard currentPhaseIndex < pyramidPhases.count else {
            viewModel.completeWorkout()
            return
        }
        
        let phase = pyramidPhases[currentPhaseIndex]
        
        // Create a modified workout template for this phase
        var phaseWorkout = workout
        if phase.isWork {
            phaseWorkout.sprintDuration = phase.duration
            phaseWorkout.walkDuration = 0
            phaseWorkout.rounds = 1
        } else {
            phaseWorkout.sprintDuration = 0
            phaseWorkout.walkDuration = phase.duration
            phaseWorkout.rounds = 1
        }
        
        viewModel.startWorkout(with: phaseWorkout)
    }
    
    private func skipToNextPhase() {
        if currentPhaseIndex < pyramidPhases.count - 1 {
            currentPhaseIndex += 1
            startNextPyramidPhase()
        } else {
            viewModel.completeWorkout()
        }
    }
    
    private var backgroundColors: [Color] {
        let phase = pyramidPhases.indices.contains(currentPhaseIndex) ? pyramidPhases[currentPhaseIndex] : nil
        
        if phase?.isWork == true {
            // Gradient changes based on pyramid level
            let intensity = Double(currentPhaseIndex) / Double(pyramidPhases.count)
            return [
                Color(red: 0.8 + intensity * 0.2, green: 0.3 - intensity * 0.1, blue: 0.3),
                Color(red: 0.9 + intensity * 0.1, green: 0.4 - intensity * 0.1, blue: 0.4)
            ]
        } else {
            return [
                Color(red: 0.2, green: 0.5, blue: 0.8),
                Color(red: 0.3, green: 0.6, blue: 0.9)
            ]
        }
    }
    
    private var currentPhaseName: String {
        guard pyramidPhases.indices.contains(currentPhaseIndex) else { return "" }
        let phase = pyramidPhases[currentPhaseIndex]
        
        if phase.isWork {
            return "🏔️ \(phase.levelName)"
        } else {
            return "💨 RECOVER"
        }
    }
    
    private var currentLevelNumber: String {
        guard pyramidPhases.indices.contains(currentPhaseIndex) else { return "0" }
        let phase = pyramidPhases[currentPhaseIndex]
        
        if phase.isWork {
            // Calculate actual level number
            let workPhases = pyramidPhases.enumerated().compactMap { $0.element.isWork ? $0.offset : nil }
            if let workIndex = workPhases.firstIndex(of: currentPhaseIndex) {
                let totalLevels = (workout.pyramidSteps?.count ?? 0)
                if workIndex < totalLevels {
                    return "\(workIndex + 1) ↑" // Ascending
                } else {
                    return "\(totalLevels - (workIndex - totalLevels)) ↓" // Descending
                }
            }
        }
        return "-"
    }
    
    private var currentLevelDescription: String {
        guard pyramidPhases.indices.contains(currentPhaseIndex) else { return "" }
        let phase = pyramidPhases[currentPhaseIndex]
        
        if phase.isWork {
            return "\(Int(phase.duration)) seconds"
        } else {
            return "Rest Phase"
        }
    }
    
    private var progressFraction: Double {
        guard !pyramidPhases.isEmpty else { return 0 }
        return Double(currentPhaseIndex) / Double(pyramidPhases.count)
    }
}

// Pyramid visualization component
struct PyramidVisualization: View {
    let phases: [PyramidTimerView.PyramidPhase]
    let currentIndex: Int
    
    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 2) {
                ForEach(Array(phases.enumerated()), id: \.offset) { index, phase in
                    PyramidBar(
                        phase: phase,
                        isCurrent: index == currentIndex,
                        isCompleted: index < currentIndex,
                        totalPhases: phases.count,
                        index: index
                    )
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

struct PyramidBar: View {
    let phase: PyramidTimerView.PyramidPhase
    let isCurrent: Bool
    let isCompleted: Bool
    let totalPhases: Int
    let index: Int
    
    private var barHeight: CGFloat {
        if phase.isWork {
            // Calculate height based on duration
            let maxDuration: TimeInterval = 60 // Assume 60s is max
            let normalizedHeight = CGFloat(phase.duration / maxDuration)
            return 20 + (normalizedHeight * 80) // Min 20, max 100
        } else {
            return 15 // Rest bars are shorter
        }
    }
    
    private var barColor: Color {
        if isCompleted {
            return Color.green.opacity(0.8)
        } else if isCurrent {
            return Color.white
        } else if phase.isWork {
            return Color.white.opacity(0.3)
        } else {
            return Color.blue.opacity(0.3)
        }
    }
    
    var body: some View {
        VStack {
            Spacer()
            
            RoundedRectangle(cornerRadius: 2)
                .fill(barColor)
                .frame(height: barHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: 2)
                        .strokeBorder(Color.white.opacity(isCurrent ? 1 : 0.2), lineWidth: isCurrent ? 2 : 1)
                )
                .animation(.easeInOut(duration: 0.3), value: isCurrent)
            
            if phase.isWork {
                Text("\(Int(phase.duration))")
                    .font(.system(size: 8))
                    .foregroundStyle(barColor)
            }
        }
    }
}