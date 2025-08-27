import SwiftUI

struct EMOMTimerView: View {
    let workout: WorkoutTemplate
    @StateObject private var viewModel = TimerViewModel()
    @Environment(\.dismiss) private var dismiss
    
    @State private var currentReps: Int = 0
    @State private var roundReps: [Int] = []
    @State private var showingRepCounter = false
    @State private var focusMode = false
    @State private var showingExitConfirmation = false
    
    init(workout: WorkoutTemplate) {
        self.workout = workout
    }
    
    var body: some View {
        ZStack {
            // Dark background for EMOM
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.05, blue: 0.1), Color(red: 0.1, green: 0.1, blue: 0.15)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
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
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing) {
                        Text("EMOM")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.green.opacity(0.8))
                        Text("Minute \(viewModel.currentRound)/\(workout.rounds)")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                    }
                }
                .padding()
                
                // Main content
                VStack(spacing: 30) {
                    // Circular minute timer
                    ZStack {
                        // Background circle
                        Circle()
                            .stroke(Color.white.opacity(0.1), lineWidth: 20)
                            .frame(width: 280, height: 280)
                        
                        // Progress circle
                        Circle()
                            .trim(from: 0, to: minuteProgress)
                            .stroke(
                                LinearGradient(
                                    colors: [Color.green, Color.green.opacity(0.6)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 20, lineCap: .round)
                            )
                            .frame(width: 280, height: 280)
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.1), value: minuteProgress)
                        
                        VStack(spacing: 10) {
                            Text(viewModel.timeRemainingText)
                                .font(.system(size: focusMode ? 120 : 72, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                            
                            if !focusMode {
                                Text("seconds remaining")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.6))
                                    .textCase(.uppercase)
                            }
                        }
                    }
                    
                    // Rep counter section (hidden in focus mode)
                    if !focusMode {
                        VStack(spacing: 15) {
                        if let targetReps = workout.emomTargetReps {
                            Text("Target: \(targetReps) reps")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        
                        HStack(spacing: 30) {
                            Button(action: decrementReps) {
                                Image(systemName: "minus.circle.fill")
                                    .font(.system(size: 44))
                                    .foregroundStyle(Color.red.opacity(0.8))
                            }
                            
                            VStack(spacing: 5) {
                                Text("\(currentReps)")
                                    .font(.system(size: 64, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .contentTransition(.numericText())
                                
                                Text("REPS")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            
                            Button(action: incrementReps) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 44))
                                    .foregroundStyle(Color.green)
                            }
                        }
                        .padding(.vertical, 20)
                        .padding(.horizontal, 40)
                        .background(
                            RoundedRectangle(cornerRadius: 20)
                                .fill(Color.white.opacity(0.05))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20)
                                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                )
                        )
                        }
                    }
                    
                    // Round history (hidden in focus mode)
                    if !focusMode && !roundReps.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 15) {
                                ForEach(Array(roundReps.enumerated()), id: \.offset) { index, reps in
                                    VStack(spacing: 5) {
                                        Text("\(reps)")
                                            .font(.title2)
                                            .fontWeight(.bold)
                                            .foregroundStyle(repsColor(reps))
                                        Text("Min \(index + 1)")
                                            .font(.caption2)
                                            .foregroundStyle(.white.opacity(0.5))
                                    }
                                    .frame(width: 60)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color.white.opacity(0.05))
                                    )
                                }
                            }
                            .padding(.horizontal)
                        }
                        .frame(height: 70)
                    }
                }
                .padding(.top, 20)
                
                Spacer()
                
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
                    .background(Capsule().fill(Color.white.opacity(0.1)))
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
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    
                    Button(action: {
                        saveCurrentRoundReps()
                        viewModel.skipPhase()
                    }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(.white)
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(Color.white.opacity(0.1)))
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
                        .foregroundStyle(focusMode ? .green : .white.opacity(0.6))
                }
            }
        }
        .onAppear {
            viewModel.startWorkout(with: workout)
        }
        .onDisappear {
            if viewModel.currentPhase != .notStarted {
                viewModel.stopWorkout()
            }
        }
        .alert(viewModel.currentPhase == .completed ? "EMOM Complete! 💪" : "Exit EMOM?", isPresented: $showingExitConfirmation) {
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
                    saveCurrentRoundReps()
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
                let totalReps = roundReps.reduce(0, +)
                return Text("Great work! You completed \(workout.rounds) minutes with \(totalReps) total reps. Save to track your progress?")
            } else {
                return Text("Minute \(viewModel.currentRound) of \(workout.rounds) - \(currentReps) reps completed this round")
            }
        }
        .onChange(of: viewModel.currentRound) { oldValue, newValue in
            if newValue > oldValue && oldValue > 0 {
                saveCurrentRoundReps()
                currentReps = 0
            }
        }
    }
    
    private var minuteProgress: Double {
        guard viewModel.currentPhase == .sprint || viewModel.currentPhase == .walk else { return 0 }
        
        let totalMinuteDuration: TimeInterval = 60
        let elapsed = totalMinuteDuration - viewModel.timeRemaining
        return max(0, min(1, elapsed / totalMinuteDuration))
    }
    
    private func incrementReps() {
        currentReps += 1
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    
    private func decrementReps() {
        if currentReps > 0 {
            currentReps -= 1
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
    
    private func saveCurrentRoundReps() {
        roundReps.append(currentReps)
    }
    
    private func repsColor(_ reps: Int) -> Color {
        guard let target = workout.emomTargetReps else { return .white }
        
        if reps >= target {
            return .green
        } else if reps >= Int(Double(target) * 0.8) {
            return .yellow
        } else {
            return .red.opacity(0.8)
        }
    }
}