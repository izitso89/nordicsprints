import SwiftUI

struct TabataTimerView: View {
    let workout: WorkoutTemplate
    @StateObject private var viewModel = TimerViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var focusMode = false
    @State private var showingExitConfirmation = false
    
    init(workout: WorkoutTemplate) {
        self.workout = workout
    }
    
    var body: some View {
        ZStack {
            // Gradient background that changes based on phase
            LinearGradient(
                colors: backgroundColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.5), value: viewModel.currentPhase)
            
            VStack(spacing: 20) {
                // Header with workout info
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
                        Text("TABATA")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(.white.opacity(0.8))
                        Text("Round \(viewModel.currentRound)/\(workout.rounds)")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                    }
                }
                .padding()
                
                Spacer()
                
                // Main timer display
                VStack(spacing: 10) {
                    Text(phaseText)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                        .textCase(.uppercase)
                    
                    Text(viewModel.timeRemainingText)
                        .font(.system(size: focusMode ? 150 : 96, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    
                    // Progress bar
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(.white.opacity(0.2))
                                .frame(height: 12)
                                .cornerRadius(6)
                            
                            Rectangle()
                                .fill(.white)
                                .frame(width: geometry.size.width * progressFraction, height: 12)
                                .cornerRadius(6)
                                .animation(.linear(duration: 0.1), value: progressFraction)
                        }
                    }
                    .frame(height: 12)
                    .padding(.horizontal, 40)
                    .padding(.top, 20)
                }
                
                Spacer()
                
                // Heart rate display (hidden in focus mode)
                if !focusMode && viewModel.heartRate > 0 {
                    HStack(spacing: 12) {
                        Image(systemName: "heart.fill")
                            .font(.title2)
                        Text("\(viewModel.heartRate)")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text("BPM")
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 15)
                    .background(Capsule().fill(.white.opacity(0.2)))
                }
                
                // Control buttons (simplified in focus mode)
                HStack(spacing: focusMode ? 60 : 40) {
                    Button(action: { 
                        if viewModel.isPaused {
                            viewModel.resumeWorkout()
                        } else {
                            viewModel.pauseWorkout()
                        }
                    }) {
                        Image(systemName: viewModel.isPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(.white)
                            .frame(width: 80, height: 80)
                            .background(Circle().fill(.white.opacity(0.2)))
                    }
                    
                    Button(action: viewModel.skipPhase) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.white)
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(.white.opacity(0.2)))
                    }
                }
                .padding(.bottom, 40)
            }
        }
        .preferredColorScheme(.dark)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: { focusMode.toggle() }) {
                    Image(systemName: focusMode ? "eye.circle.fill" : "eye.circle")
                        .font(.title3)
                        .foregroundStyle(focusMode ? .yellow : .white.opacity(0.8))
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
        .alert(viewModel.currentPhase == .completed ? "Tabata Complete! 🔥" : "Exit Tabata?", isPresented: $showingExitConfirmation) {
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
                Text("Amazing! You crushed all \(workout.rounds) rounds. Save to track your progress?")
            } else {
                Text("Round \(viewModel.currentRound) of \(workout.rounds) - \(Int(viewModel.progress * 100))% complete")
            }
        }
    }
    
    private var backgroundColors: [Color] {
        switch viewModel.currentPhase {
        case .sprint:
            return [Color(red: 0.9, green: 0.2, blue: 0.2), Color(red: 1.0, green: 0.4, blue: 0.3)]
        case .walk:
            return [Color(red: 0.2, green: 0.6, blue: 0.9), Color(red: 0.3, green: 0.7, blue: 1.0)]
        case .rest:
            return [Color(red: 0.4, green: 0.5, blue: 0.8), Color(red: 0.5, green: 0.6, blue: 0.9)]
        case .getReady:
            return [Color(red: 0.5, green: 0.5, blue: 0.6), Color(red: 0.6, green: 0.6, blue: 0.7)]
        case .completed:
            return [Color(red: 0.2, green: 0.8, blue: 0.4), Color(red: 0.3, green: 0.9, blue: 0.5)]
        default:
            return [Color(red: 0.3, green: 0.3, blue: 0.4), Color(red: 0.4, green: 0.4, blue: 0.5)]
        }
    }
    
    private var phaseText: String {
        switch viewModel.currentPhase {
        case .sprint:
            return "🔥 ALL OUT!"
        case .walk:
            return "💨 RECOVER"
        case .rest:
            return "⏸️ REST"
        case .getReady:
            return "GET READY"
        case .completed:
            return "✅ COMPLETE!"
        default:
            return ""
        }
    }
    
    private var progressFraction: Double {
        guard viewModel.currentPhase == .sprint || viewModel.currentPhase == .walk else { return 0 }
        
        let phaseDuration = viewModel.currentPhase == .sprint ? workout.sprintDuration : workout.walkDuration
        let elapsed = phaseDuration - viewModel.timeRemaining
        return max(0, min(1, elapsed / phaseDuration))
    }
}