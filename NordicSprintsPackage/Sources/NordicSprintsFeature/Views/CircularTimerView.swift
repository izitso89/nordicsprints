import SwiftUI

public struct CircularTimerView: View {
    @ObservedObject var viewModel: TimerViewModel
    @State private var isAnimating = false
    @State private var sweepProgress: CGFloat = 0
    @State private var phasePulse = false
    @State private var countdownProgress: CGFloat = 0
    
    private var isWarning: Bool {
        viewModel.currentPhase != .notStarted && 
        viewModel.currentPhase != .completed && 
        viewModel.timeRemaining <= 3 && 
        viewModel.timeRemaining > 0
    }
    
    private func hrZoneColor() -> Color {
        let hr = viewModel.heartRate
        let maxHR = max(100, viewModel.estimatedMaxHeartRate)
        let pct = max(0.0, min(1.2, Double(hr) / Double(maxHR)))
        switch pct {
        case 0..<0.6: return Color(hex: "8BC34A") // Zone 1
        case 0.6..<0.7: return Color(hex: "4CAF50") // Zone 2
        case 0.7..<0.8: return Color(hex: "FFC107") // Zone 3
        case 0.8..<0.9: return Color(hex: "FF9800") // Zone 4
        default: return Color(hex: "F44336") // Zone 5
        }
    }
    
    private var gradientColors: [Color] {
        switch viewModel.currentPhase {
        case .sprint: return [Color(hex: "78C7A1"), Color(hex: "78C7A1").opacity(0.8)] // Work Mint
        case .walk: return [Color(hex: "CDB8EF"), Color(hex: "CDB8EF").opacity(0.8)] // Rest Lilac
        case .getReady: return [Color(hex: "FFC107"), Color(hex: "FF9800")]
        case .completed: return [Color(hex: "4CAF50"), Color(hex: "8BC34A")]
        default: return [Color.gray.opacity(0.8), Color.gray]
        }
    }

    public var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width * 0.85, geometry.size.height * 0.85)
            let lineWidth: CGFloat = viewModel.currentPhase == .walk ? 
                max(14, size * 0.05) * 0.9 : 
                max(14, size * 0.05)
            
            ZStack {
                // Background circle (subtle)
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: lineWidth)
                
                // HR Zone arc (first 30 degrees) – hidden in high-contrast mode
                if !viewModel.highContrastMode {
                    Circle()
                        .trim(from: 0, to: 30.0/360.0)
                        .stroke(hrZoneColor(), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .opacity(viewModel.heartRate > 0 ? 1 : 0)
                }

                // Apple Fitness-style countdown for Get Ready phase
                if viewModel.currentPhase == .getReady {
                    // Show countdown segments that disappear instantly like Apple Fitness
                    // Each segment represents one second
                    Circle()
                        .trim(from: 0, to: countdownProgress)
                        .stroke(
                            Color(hex: "FFC107"),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        // No animation - instant transitions like Apple Fitness
                        .animation(.none, value: countdownProgress)
                } else {
                    // Normal progress for other phases
                    // Glow ring
                    if !viewModel.highContrastMode {
                        Circle()
                            .trim(from: 0, to: viewModel.progress)
                            .stroke(
                                AngularGradient(gradient: Gradient(colors: gradientColors), center: .center),
                                style: StrokeStyle(lineWidth: lineWidth * 1.15, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .opacity(0.25)
                            .shadow(color: gradientColors.first?.opacity(0.6) ?? .clear, radius: 16, x: 0, y: 0)
                    }

                    // Progress circle (gradient or high-contrast mono)
                    if viewModel.highContrastMode {
                        Circle()
                            .trim(from: 0, to: viewModel.progress)
                            .stroke(Color.black, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.1), value: viewModel.progress)
                    } else {
                        Circle()
                            .trim(from: 0, to: viewModel.progress)
                            .stroke(
                                AngularGradient(gradient: Gradient(colors: gradientColors), center: .center),
                                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.1), value: viewModel.progress)
                    }
                }
                
                // Ring sweep overlay
                if sweepProgress > 0.001 {
                    let accent = viewModel.highContrastMode ? Color.black : (gradientColors.first ?? .black)
                    Circle()
                        .trim(from: 0, to: sweepProgress)
                        .stroke(
                            LinearGradient(colors: [Color.white, accent], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: lineWidth * (viewModel.ringSweepStrong ? 0.85 : 0.7), lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: accent.opacity(0.6), radius: viewModel.ringSweepStrong ? 18 : 12, x: 0, y: 0)
                        .blendMode(.screen)
                        .opacity(viewModel.ringSweepStrong ? 0.95 : 0.9)
                }

                // Content inside the circle - properly constrained
                VStack(spacing: size < 250 ? 3 : size < 300 ? 5 : 7) {
                    // Phase badge (capsule) with pop
                    Text(viewModel.phaseText.uppercased())
                        .font(.system(size: max(11, size * 0.035), weight: .heavy, design: .default))
                        .foregroundColor(.black.opacity(0.85))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule().fill((gradientColors.first ?? .gray).opacity(0.18))
                        )
                        .overlay(
                            Capsule().stroke((gradientColors.first ?? .gray).opacity(0.35), lineWidth: 1)
                        )
                        .scaleEffect(phasePulse ? 1.06 : 1.0)
                        .animation(.easeInOut(duration: 0.22), value: phasePulse)
                    
                    // Main timer with warning animation
                    if viewModel.currentPhase == .getReady {
                        // Show countdown number for Get Ready phase (3, 2, 1)
                        Text("\(Int(max(0, ceil(viewModel.timeRemaining))))")
                            .font(.system(size: max(60, size * 0.22), weight: .black, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(Color(hex: "FFC107"))
                            .scaleEffect(isWarning && isAnimating ? 1.1 : 1.0)
                            .animation(
                                isWarning ? Animation.easeInOut(duration: 0.5).repeatForever(autoreverses: true) : .default,
                                value: isAnimating
                            )
                    } else {
                        // Normal timer display for other phases
                        Text(viewModel.timeRemainingText)
                            .font(.system(size: max(32, size * 0.14), weight: .black, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(isWarning ? Color(hex: "FF4D4D") : (viewModel.highContrastMode ? .black : .black))
                            .scaleEffect(isWarning && isAnimating ? 1.1 : 1.0)
                            .animation(
                                isWarning ? Animation.easeInOut(duration: 0.5).repeatForever(autoreverses: true) : .default,
                                value: isAnimating
                            )
                    }
                    
                    // Phase label under the number - only show for sprint/walk phases, not completed
                    if viewModel.currentPhase == .sprint || viewModel.currentPhase == .walk {
                        Text(viewModel.currentPhase == .sprint ? "WORK" : "REST")
                            .font(.system(size: max(12, size * 0.04), weight: .semibold))
                            .foregroundColor(.black.opacity(0.7))
                            .scaleEffect(phasePulse ? 1.08 : 1.0)
                            .animation(.easeInOut(duration: 0.22), value: phasePulse)
                    } else if viewModel.currentPhase == .completed {
                        // Don't show redundant text, it's already in the badge above
                    }
                    
                    // Elapsed time - smaller and more compact
                    HStack(spacing: 2) {
                        Image(systemName: "stopwatch.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.black.opacity(0.6))
                        Text(viewModel.elapsedTimeText)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundColor(.black.opacity(0.7))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.06))
                    )
                    
                    // Round info or completion stats
                    if viewModel.currentPhase == .completed {
                        // Show workout summary when completed
                        VStack(spacing: 8) {
                            HStack(spacing: 12) {
                                VStack(spacing: 2) {
                                    Text("\(viewModel.workout?.rounds ?? 0)")
                                        .font(.system(size: max(24, size * 0.08), weight: .heavy, design: .rounded))
                                        .foregroundColor(.black.opacity(0.9))
                                    Text("ROUNDS")
                                        .font(.system(size: max(10, size * 0.03), weight: .semibold))
                                        .foregroundColor(.black.opacity(0.5))
                                }
                                
                                Divider()
                                    .frame(height: 30)
                                
                                VStack(spacing: 2) {
                                    Text(viewModel.elapsedTimeText)
                                        .font(.system(size: max(24, size * 0.08), weight: .heavy, design: .rounded))
                                        .foregroundColor(.black.opacity(0.9))
                                        .monospacedDigit()
                                    Text("TOTAL")
                                        .font(.system(size: max(10, size * 0.03), weight: .semibold))
                                        .foregroundColor(.black.opacity(0.5))
                                }
                            }
                        }
                    } else if viewModel.currentPhase != .notStarted {
                        if viewModel.currentPhase == .getReady {
                            // Show upcoming round info during Get Ready phase
                            VStack(spacing: 2) {
                                Text("ROUND")
                                    .font(.system(size: max(12, size * 0.04), weight: .semibold))
                                    .foregroundColor(.black.opacity(0.5))
                                    .tracking(1.5)
                                
                                HStack(spacing: 8) {
                                    Text("1")
                                        .font(.system(size: max(28, size * 0.1), weight: .black, design: .rounded))
                                        .foregroundColor(.black.opacity(0.9))
                                    
                                    Text("/")
                                        .font(.system(size: max(20, size * 0.07), weight: .medium))
                                        .foregroundColor(.black.opacity(0.4))
                                    
                                    Text("\(viewModel.workout?.rounds ?? 0)")
                                        .font(.system(size: max(28, size * 0.1), weight: .black, design: .rounded))
                                        .foregroundColor(.black.opacity(0.9))
                                }
                            }
                        } else if viewModel.currentRound > 0 {
                            // Show current round during workout
                            VStack(spacing: 2) {
                                Text("ROUND")
                                    .font(.system(size: max(12, size * 0.04), weight: .semibold))
                                    .foregroundColor(.black.opacity(0.5))
                                    .tracking(1.5)
                                
                                HStack(spacing: 8) {
                                    Text("\(viewModel.currentRound)")
                                        .font(.system(size: max(28, size * 0.1), weight: .black, design: .rounded))
                                        .foregroundColor(.black.opacity(0.9))
                                    
                                    Text("/")
                                        .font(.system(size: max(20, size * 0.07), weight: .medium))
                                        .foregroundColor(.black.opacity(0.4))
                                    
                                    Text("\(viewModel.workout?.rounds ?? 0)")
                                        .font(.system(size: max(28, size * 0.1), weight: .black, design: .rounded))
                                        .foregroundColor(.black.opacity(0.9))
                                }
                            }
                        }
                    }

                    // Only show ETA chip during Get Ready if space allows
                    if size > 280 && viewModel.showEtaChips && viewModel.currentPhase == .getReady, let w = viewModel.workout {
                        HStack(spacing: 4) {
                            Image(systemName: "hourglass")
                                .font(.system(size: size * 0.03))
                            Text("Next: WORK \(formatMMSS(w.sprintDuration))")
                                .font(.system(size: size * 0.035, weight: .semibold))
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.06)))
                        .foregroundColor(.black.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    }

                    // Heart rate display - only show when there's space
                    if size > 250 {
                        VStack(spacing: 1) {
                            if viewModel.heartRate > 0 {
                                HStack(spacing: 2) {
                                    Image(systemName: "heart.fill")
                                        .foregroundColor(viewModel.isInTargetZone ? .green : .orange)
                                        .font(.system(size: max(14, size * 0.04)))
                                        .scaleEffect(isAnimating ? 1.1 : 0.9)
                                        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isAnimating)
                                    
                                    Text("\(viewModel.heartRate)")
                                        .font(.system(size: max(18, size * 0.06), weight: .black))
                                        .foregroundColor(viewModel.isInTargetZone ? .green : .orange)
                                    
                                    Text("BPM")
                                        .font(.system(size: max(10, size * 0.03), weight: .bold))
                                        .foregroundColor(.black.opacity(0.6))
                                }
                                
                                if size > 300 {
                                    Text(viewModel.targetHeartRateText)
                                        .font(.system(size: max(10, size * 0.025), weight: .semibold))
                                        .foregroundColor(.black.opacity(0.6))
                                }
                            } else {
                                HStack(spacing: 2) {
                                    Image(systemName: "heart")
                                        .foregroundColor(.black.opacity(0.4))
                                        .font(.system(size: max(12, size * 0.035)))
                                    
                                    Text("Waiting for data...")
                                        .font(.system(size: max(11, size * 0.032), weight: .semibold))
                                        .foregroundColor(.black.opacity(0.5))
                                }
                                
                                if HealthKitManager.shared.heartRatePermissionDenied {
                                    Button(action: {
                                        HealthKitManager.shared.openHealthSettings()
                                    }) {
                                        Text("Enable in Settings")
                                            .font(.system(size: max(10, size * 0.025), weight: .medium))
                                            .foregroundColor(.blue)
                                            .underline()
                                    }
                                } else {
                                    Text("Connect Apple Watch")
                                        .font(.system(size: max(10, size * 0.025), weight: .medium))
                                        .foregroundColor(.black.opacity(0.4))
                                }
                            }
                        }
                        .padding(.top, 2)
                    }
                }
                .frame(width: size * 0.65, height: size * 0.65) // Constrain content to inner circle area
            }
            .frame(width: size, height: size)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
            .onAppear {
                isAnimating = true
                // Set initial countdown state if starting in Get Ready
                if viewModel.currentPhase == .getReady {
                    countdownProgress = 1.0
                }
            }
            .onChange(of: viewModel.currentPhase) { _, newPhase in
                phasePulse = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    phasePulse = false
                }
                // Initialize countdown when entering Get Ready phase
                if newPhase == .getReady {
                    // Start with full circle for 3-second countdown
                    countdownProgress = 1.0
                }
            }
            .onChange(of: viewModel.ringSweepToggle) {
                let dur = viewModel.ringSweepStrong ? 0.55 : 0.35
                withAnimation(.easeInOut(duration: dur)) { sweepProgress = 1.0 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    sweepProgress = 0
                }
            }
            .onChange(of: viewModel.timeRemaining) { _, newValue in
                // Apple Fitness-style countdown - instant segment changes
                if viewModel.currentPhase == .getReady {
                    // Each second removes 1/3 of the circle instantly
                    // 3 seconds = full circle (3/3)
                    // 2 seconds = 2/3 circle
                    // 1 second = 1/3 circle  
                    // 0 seconds = empty
                    let secondsRemaining = Int(ceil(newValue))
                    switch secondsRemaining {
                    case 3:
                        countdownProgress = 3.0 / 3.0  // Full circle
                    case 2:
                        countdownProgress = 2.0 / 3.0  // 2/3 remaining
                    case 1:
                        countdownProgress = 1.0 / 3.0  // 1/3 remaining
                    default:
                        countdownProgress = 0  // Empty
                    }
                } else {
                    // Reset for other phases
                    countdownProgress = 0
                }
            }
        }
    }

    private func formatMMSS(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        let m = s / 60
        let r = s % 60
        return String(format: "%02d:%02d", m, r)
    }
    
    private func getNextPhaseInfo() -> String {
        switch viewModel.currentPhase {
        case .sprint:
            return "Next: Recovery"
        case .walk:
            return "Next: Sprint"
        default:
            return ""
        }
    }
    
    public init(viewModel: TimerViewModel) {
        self.viewModel = viewModel
    }
}
