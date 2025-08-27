import SwiftUI

/// Focus mode timer with massive text for visibility from across the room
struct FocusTimerView: View {
    @ObservedObject var viewModel: TimerViewModel
    @State private var pulseAnimation = false
    
    private var phaseColor: Color {
        switch viewModel.currentPhase {
        case .sprint: return Color(hex: "78C7A1")
        case .walk: return Color(hex: "CDB8EF")
        case .rest: return Color(hex: "87CEEB")
        case .getReady: return Color(hex: "FFC107")
        case .completed: return Color(hex: "4CAF50")
        case .paused: return Color.gray
        case .notStarted: return Color.black
        }
    }
    
    private var isCountingDown: Bool {
        viewModel.timeRemaining <= 3 && viewModel.timeRemaining > 0 &&
        viewModel.currentPhase != .notStarted && viewModel.currentPhase != .completed
    }
    
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                Spacer(minLength: 20)
                
                // Phase indicator - minimal but clear
                Text(phaseLabel)
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundColor(phaseColor.opacity(0.9))
                    .textCase(.uppercase)
                    .tracking(2)
                
                Spacer(minLength: 10)
                
                // Massive timer display
                Text(viewModel.timeRemainingText)
                    .font(.system(size: min(150, geometry.size.width * 0.35), weight: .black, design: .rounded))
                    .foregroundColor(isCountingDown ? Color(hex: "FF4D4D") : .black)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .scaleEffect(pulseAnimation && isCountingDown ? 1.1 : 1.0)
                    .animation(
                        isCountingDown ? 
                        Animation.easeInOut(duration: 0.5).repeatForever(autoreverses: true) : 
                        .default,
                        value: pulseAnimation
                    )
                
                Spacer(minLength: 10)
                
                // Unified progress ring
                ZStack {
                    // Background ring
                    Circle()
                        .stroke(Color.gray.opacity(0.2), lineWidth: 8)
                        .frame(width: min(300, geometry.size.width * 0.7))
                    
                    // Progress ring
                    Circle()
                        .trim(from: 0, to: overallProgress)
                        .stroke(
                            LinearGradient(
                                colors: [phaseColor, phaseColor.opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .frame(width: min(300, geometry.size.width * 0.7))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.5), value: overallProgress)
                    
                    // Round counter in center of ring
                    if viewModel.currentRound > 0 && viewModel.currentPhase != .completed {
                        VStack(spacing: 2) {
                            Text("ROUND")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.gray)
                            Text("\(viewModel.currentRound)/\(viewModel.workout?.rounds ?? 0)")
                                .font(.system(size: 32, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                        }
                    }
                }
                
                Spacer(minLength: 10)
                
                // Next phase indicator (minimal)
                if viewModel.currentPhase == .sprint || viewModel.currentPhase == .walk {
                    Text(nextPhaseText)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.gray)
                }
                
                Spacer(minLength: 40)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            pulseAnimation = true
        }
    }
    
    private var phaseLabel: String {
        switch viewModel.currentPhase {
        case .sprint: return "WORK"
        case .walk: return "REST"
        case .rest: return "RECOVERY"
        case .getReady: return "GET READY"
        case .completed: return "COMPLETE"
        case .paused: return "PAUSED"
        case .notStarted: return "TAP TO START"
        }
    }
    
    private var nextPhaseText: String {
        switch viewModel.currentPhase {
        case .sprint:
            return "Next: Rest"
        case .walk:
            if viewModel.currentRound < (viewModel.workout?.rounds ?? 0) {
                return "Next: Work"
            } else {
                return "Next: Complete"
            }
        default:
            return ""
        }
    }
    
    private var overallProgress: Double {
        guard let workout = viewModel.workout else { return 0 }
        
        // Calculate total workout duration
        let roundDuration = workout.sprintDuration + workout.walkDuration
        let totalDuration = Double(workout.rounds) * roundDuration
        
        // Calculate elapsed time based on current round and phase
        var elapsed: Double = 0
        
        // Add time from completed rounds
        if viewModel.currentRound > 1 {
            elapsed = Double(viewModel.currentRound - 1) * roundDuration
        }
        
        // Add time from current phase
        if viewModel.currentPhase == .sprint {
            elapsed += workout.sprintDuration - viewModel.timeRemaining
        } else if viewModel.currentPhase == .walk {
            elapsed += workout.sprintDuration + (workout.walkDuration - viewModel.timeRemaining)
        }
        
        return min(1.0, max(0, elapsed / totalDuration))
    }
}