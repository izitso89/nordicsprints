import SwiftUI

public struct WorkoutTimerView: View {
    @StateObject private var viewModel = TimerViewModel()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) var verticalSizeClass
    public let workout: WorkoutTemplate
    @State private var useVitalsBand = false
    @State private var bandLoaded = false
    @State private var titlePulse = false
    @State private var showEtaEndInBand = false
    @State private var focusMode = false
    @State private var showingExitConfirmation = false
    
    private func baseBackground() -> Color { Color(hex: "FFF8F1") }
    private func phaseWash() -> Color {
        switch viewModel.currentPhase {
        case .sprint: return Color(hex: "78C7A1").opacity(0.14)
        case .walk: return Color(hex: "CDB8EF").opacity(0.14)
        case .rest: return Color(hex: "87CEEB").opacity(0.14)
        case .getReady: return Color(hex: "FFC107").opacity(0.14)
        case .completed: return Color(hex: "4CAF50").opacity(0.14)
        case .paused, .notStarted: return Color.black.opacity(0.04)
        }
    }

    private func phaseIcon() -> String {
        switch viewModel.currentPhase {
        case .sprint: return "bolt.fill"
        case .walk: return "leaf.fill"
        case .rest: return "pause.circle.fill"
        case .getReady: return "hourglass"
        case .completed: return "checkmark.seal.fill"
        case .paused: return "pause.fill"
        case .notStarted: return "play.fill"
        }
    }

    public var body: some View {
        ZStack {
            baseBackground().ignoresSafeArea()
            phaseWash().ignoresSafeArea()
            // Subtle flowing overlay synced to progress
            Rectangle()
                .fill(flowGradient())
                .opacity(flowOpacity())
                .scaleEffect(flowScale())
                .rotationEffect(.degrees(viewModel.progress * 180))
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.25), value: viewModel.progress)
                .animation(.easeInOut(duration: flowAnimDuration()), value: viewModel.heartRate)
            
            if verticalSizeClass == .compact {
                // Optimized landscape layout - 70% screen for timer
                GeometryReader { geometry in
                    HStack(spacing: 0) {
                        // Timer takes up 70% of width
                        if focusMode {
                            FocusTimerView(viewModel: viewModel)
                                .frame(width: geometry.size.width * 0.75)
                                .onTapGesture {
                                    viewModel.toggleStartPause(with: workout)
                                }
                        } else {
                            CircularTimerView(viewModel: viewModel)
                                .frame(width: geometry.size.width * 0.7)
                                .onTapGesture {
                                    viewModel.toggleStartPause(with: workout)
                                }
                        }
                        
                        // Controls in side panel - 30% of width
                        VStack(spacing: 20) {
                            if !focusMode {
                                Text(workout.name)
                                    .font(.system(size: 24, weight: .black, design: .default))
                                    .foregroundColor(.primary)
                                    .tracking(-0.5)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.7)
                            }
                            
                            Spacer()
                            
                            // Compact control buttons for landscape
                            VStack(spacing: 12) {
                                if viewModel.currentPhase == .notStarted {
                                    Button(action: {
                                        viewModel.startWorkout(with: workout)
                                    }) {
                                        VStack(spacing: 4) {
                                            Image(systemName: "play.fill")
                                                .font(.system(size: 28, weight: .bold))
                                            Text("START")
                                                .font(.system(size: 16, weight: .heavy))
                                        }
                                        .foregroundColor(.black)
                                        .frame(width: 100, height: 100)
                                        .background(Circle().fill(Color.white))
                                        .shadow(color: .white.opacity(0.25), radius: 12)
                                    }
                                } else if viewModel.currentPhase != .completed {
                                    // Pause/Resume
                                    Button(action: { viewModel.toggleStartPause(with: workout) }) {
                                        Image(systemName: viewModel.isPaused ? "play.fill" : "pause.fill")
                                            .font(.system(size: 32, weight: .bold))
                                            .foregroundColor(.white)
                                            .frame(width: 80, height: 80)
                                            .background(Circle().fill(Color.black))
                                    }
                                    
                                    // Skip
                                    Button(action: { viewModel.skipPhase() }) {
                                        HStack(spacing: 4) {
                                            Image(systemName: "forward.fill")
                                                .font(.system(size: 14))
                                            Text("Skip")
                                                .font(.system(size: 14, weight: .semibold))
                                        }
                                        .foregroundColor(.black)
                                        .frame(width: 90, height: 36)
                                        .background(
                                            RoundedRectangle(cornerRadius: 18)
                                                .stroke(Color.black.opacity(0.3), lineWidth: 2)
                                        )
                                    }
                                }
                            }
                            
                            Spacer()
                        }
                        .frame(width: geometry.size.width * 0.25)
                        .padding()
                    }
                }
            } else if UIDevice.current.userInterfaceIdiom == .pad {
                // iPad split layout (hero + vitals stack)
                VStack(spacing: 12) {
                    HStack(alignment: .top, spacing: 24) {
                        CircularTimerView(viewModel: viewModel)
                            .frame(maxWidth: .infinity, maxHeight: 600)
                            .padding()

                        VStack(alignment: .leading, spacing: 16) {
                            if useVitalsBand {
                                vitalsBand
                            } else {
                                vitalsChip
                                elapsedChip
                                totalChip
                                energyChip
                                distanceChip
                            }
                            Spacer()
                            controlButtons
                        }
                        .frame(width: 360)
                        .padding(.trailing)
                    }
                    .padding(.horizontal)
                    Spacer(minLength: 12)
                }
            } else {
                // Portrait layout - responsive for all iPhone sizes
                GeometryReader { geometry in
                    let isSmallScreen = geometry.size.height < 700 // iPhone 12 mini, SE, etc.
                    let isVerySmallScreen = geometry.size.height < 600 // Very compact screens
                    let timerSize = isVerySmallScreen ?
                        min(geometry.size.width * 0.65, geometry.size.height * 0.30) :
                        isSmallScreen ? 
                        min(geometry.size.width * 0.75, geometry.size.height * 0.35) :
                        min(geometry.size.width * 0.85, geometry.size.height * 0.40)
                    
                    VStack(spacing: isVerySmallScreen ? 4 : isSmallScreen ? 8 : 12) {
                        // Vitals band - more compact on small screens (hidden in focus mode)
                        if !focusMode && useVitalsBand {
                            vitalsBand
                                .padding(.top, isSmallScreen ? 4 : 8)
                                .padding(.horizontal, isSmallScreen ? 10 : 16)
                        } else {
                            // Vitals chips - stack vertically on very small screens
                            if isVerySmallScreen {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        vitalsChip
                                        energyChip
                                        elapsedChip
                                    }
                                }
                                .padding(.top, 4)
                                .padding(.horizontal, 10)
                            } else if !focusMode {
                                HStack(alignment: .center, spacing: 8) {
                                    vitalsChip
                                    Spacer()
                                    energyChip
                                    elapsedChip
                                }
                                .padding(.top, 8)
                                .padding(.horizontal)
                            }
                        }

                        // Workout name - hidden in focus mode
                        if !focusMode {
                            Text(workout.name)
                                .font(.system(size: isVerySmallScreen ? 20 : isSmallScreen ? 24 : 28, weight: .heavy, design: .default))
                                .foregroundColor(titleColor())
                                .tracking(-0.5)
                                .scaleEffect(titlePulse ? 1.06 : 1.0)
                                .animation(.easeInOut(duration: 0.22), value: titlePulse)
                                .padding(.vertical, isVerySmallScreen ? 2 : isSmallScreen ? 4 : 8)
                        }
                        
                        // Enhanced timer for focus mode
                        Group {
                            if focusMode {
                                FocusTimerView(viewModel: viewModel)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .padding(.horizontal, 20)
                            } else {
                                // Circular timer - responsive sizing
                                CircularTimerView(viewModel: viewModel)
                                    .frame(width: timerSize, height: timerSize)
                                    .frame(maxWidth: .infinity)
                                    .contentShape(Rectangle())
                            }
                        }
                        .onTapGesture {
                            viewModel.toggleStartPause(with: workout)
                        }
                        .simultaneousGesture(
                            LongPressGesture(minimumDuration: 1.0).onEnded { _ in
                                viewModel.skipPhase()
                            }
                        )
                        .gesture(
                            DragGesture(minimumDistance: 30).onEnded { value in
                                if abs(value.translation.width) > abs(value.translation.height) {
                                    if value.translation.width > 0 {
                                        viewModel.nudgeTime(by: 5)
                                    } else {
                                        viewModel.nudgeTime(by: -5)
                                    }
                                }
                            }
                        )
                        
                        Spacer(minLength: isVerySmallScreen ? 4 : isSmallScreen ? 8 : 16)
                        
                        // Control buttons - smaller on compact screens
                        controlButtons
                            .padding(.bottom, isVerySmallScreen ? 8 : isSmallScreen ? 12 : 20)
                            .padding(.horizontal, isSmallScreen ? 10 : 16)
                        
                        Spacer(minLength: isVerySmallScreen ? 4 : 8)
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: {
                    // Show confirmation if workout is active or completed
                    if viewModel.currentPhase != .notStarted {
                        showingExitConfirmation = true
                    } else {
                        // If not started, just exit
                        viewModel.stopWorkout()
                        dismiss()
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 18))
                    }
                    .foregroundColor(.black)
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    focusMode.toggle()
                }) {
                    Image(systemName: focusMode ? "eye.circle.fill" : "eye.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(focusMode ? .blue : .black)
                        .accessibilityLabel("Toggle Focus Mode")
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    viewModel.highContrastMode.toggle()
                }) {
                    Image(systemName: viewModel.highContrastMode ? "eye.slash" : "eye")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.black)
                        .accessibilityLabel("Toggle Always-On High Contrast")
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    useVitalsBand.toggle()
                    var s = DatabaseManager.shared.getUserSettings()
                    s.useVitalsBand = useVitalsBand
                    _ = DatabaseManager.shared.saveUserSettings(s)
                }) {
                    Image(systemName: useVitalsBand ? "rectangle.topthird.inset.filled" : "rectangle.topthird.inset")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.black)
                        .accessibilityLabel("Toggle Vitals Header Style")
                }
            }
        }
        .onAppear {
            if !bandLoaded {
                let saved = DatabaseManager.shared.getUserSettings().useVitalsBand
                showEtaEndInBand = DatabaseManager.shared.getUserSettings().showEtaEndInBand
                if UIDevice.current.userInterfaceIdiom == .pad {
                    useVitalsBand = true
                    if saved != true {
                        var s = DatabaseManager.shared.getUserSettings()
                        s.useVitalsBand = true
                        _ = DatabaseManager.shared.saveUserSettings(s)
                    }
                } else {
                    useVitalsBand = saved
                }
                bandLoaded = true
            }
        }
        .onChange(of: viewModel.currentPhase) { _, _ in
            titlePulse = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                titlePulse = false
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            // Only stop if not already stopped
            if viewModel.currentPhase != .notStarted {
                viewModel.stopWorkout()
            }
        }
        .alert(viewModel.currentPhase == .completed ? "Workout Complete!" : "Exit Workout?", isPresented: $showingExitConfirmation) {
            if viewModel.currentPhase == .completed {
                // Workout is complete - ask if they want to save
                Button("Save Workout", role: .none) {
                    // Already saved, just exit
                    dismiss()
                }
                Button("Discard Workout", role: .destructive) {
                    // Delete the saved workout and exit
                    viewModel.discardCompletedWorkout()
                    dismiss()
                }
            } else {
                // Workout is still active
                Button("Mark Complete", role: .none) {
                    // Mark workout as complete and save
                    viewModel.completeWorkout()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        dismiss()
                    }
                }
                Button("Continue Workout", role: .cancel) {
                    // Just dismiss alert and continue
                }
                Button("Exit Without Saving", role: .destructive) {
                    // Stop and exit without saving
                    viewModel.stopWorkout()
                    dismiss()
                }
            }
        } message: {
            if viewModel.currentPhase == .completed {
                Text("Great job! You completed \(viewModel.currentRound) rounds. Save this workout to your history and Apple Health?")
            } else {
                Text("You're \(Int(viewModel.progress * 100))% through this workout. What would you like to do?")
            }
        }
    }
    
    @ViewBuilder
    private var controlButtons: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width
            let buttonMaxWidth = min(availableWidth - 32, 320) // Max width for buttons
            
            VStack(spacing: 12) {
                if viewModel.currentPhase == .notStarted {
                    // START button - large and centered
                    Button(action: {
                        viewModel.startWorkout(with: workout)
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 22, weight: .bold))
                            Text("START")
                                .font(.system(size: 24, weight: .heavy))
                        }
                        .foregroundColor(.black)
                        .frame(width: buttonMaxWidth, height: 72)
                        .background(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(Color.white)
                        )
                        .shadow(color: .white.opacity(0.25), radius: 18, x: 0, y: 8)
                    }
                } else if viewModel.currentPhase == .completed {
                    // RESTART button - large and centered
                    Button(action: {
                        viewModel.startWorkout(with: workout)
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: "gobackward")
                                .font(.system(size: 20, weight: .bold))
                            Text("RESTART")
                                .font(.system(size: 22, weight: .heavy))
                        }
                        .foregroundColor(.black)
                        .frame(width: buttonMaxWidth, height: 66)
                        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
                        .shadow(color: .white.opacity(0.2), radius: 14, x: 0, y: 6)
                    }
                } else {
                    // Active workout - stacked layout
                    VStack(spacing: 10) {
                        // Large pause/resume button on top
                        Button(action: { viewModel.toggleStartPause(with: workout) }) {
                            HStack(spacing: 10) {
                                Image(systemName: viewModel.isPaused ? "play.fill" : "pause.fill")
                                    .font(.system(size: 22, weight: .bold))
                                    .frame(width: 24) // Fixed width to prevent jumping
                                Text(viewModel.isPaused ? "RESUME" : "PAUSE")
                                    .font(.system(size: 24, weight: .heavy))
                            }
                            .foregroundColor(.white)
                            .frame(width: buttonMaxWidth, height: 66)
                            .background(RoundedRectangle(cornerRadius: 20).fill(Color.black))
                            .shadow(color: .black.opacity(0.2), radius: 12, x: 0, y: 6)
                        }
                        .id("pause-button")
                        
                        // Skip and Reset buttons side by side below
                        HStack(spacing: 10) {
                            Button(action: { viewModel.skipPhase() }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "forward.fill")
                                        .font(.system(size: 16, weight: .bold))
                                    Text("SKIP")
                                        .font(.system(size: 16, weight: .bold))
                                }
                                .foregroundColor(.black)
                                .frame(width: (buttonMaxWidth - 10) / 2, height: 48)
                                .background(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(Color.black.opacity(0.3), lineWidth: 2)
                                )
                            }
                            
                            Button(action: { viewModel.resetWorkout() }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "gobackward")
                                        .font(.system(size: 16, weight: .bold))
                                    Text("RESET")
                                        .font(.system(size: 16, weight: .bold))
                                }
                                .foregroundColor(.black)
                                .frame(width: (buttonMaxWidth - 10) / 2, height: 48)
                                .background(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(Color.black.opacity(0.3), lineWidth: 2)
                                )
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(height: viewModel.currentPhase != .notStarted && viewModel.currentPhase != .completed ? 130 : 80)
    }
    
    public init(workout: WorkoutTemplate) {
        self.workout = workout
    }
    
    // MARK: - Subviews & helpers
    @ViewBuilder private var vitalsChip: some View {
        HStack(spacing: 8) {
            Image(systemName: "heart.fill")
                .font(.system(size: 22, weight: .bold))
            
            // Always show the number, even when it's 0
            Text("\(viewModel.heartRate)")
                .font(.system(size: 42, weight: .heavy))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(minWidth: 60)  // Ensure enough space for 3 digits
            
            Text("BPM")
                .font(.system(size: 18, weight: .semibold))
        }
        .foregroundColor(hrZoneColor())
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Capsule().fill(hrZoneColor().opacity(0.12)))
        .overlay(
            Capsule().stroke(hrZoneColor().opacity(0.3), lineWidth: 1)
        )
        .frame(minWidth: 180)  // Increased minimum width for better display
    }

    private var elapsedChip: some View {
        HStack(spacing: 6) {
            Image(systemName: "timer")
            Text(viewModel.elapsedTimeText)
                .monospacedDigit()
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundColor(.black.opacity(0.7))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.black.opacity(0.06)))
    }

    private var energyChip: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
            Text(String(format: "%.0f kcal", viewModelActiveEnergy()))
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundColor(.black.opacity(0.7))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.black.opacity(0.06)))
    }

    private var distanceChip: some View {
        HStack(spacing: 6) {
            Image(systemName: "figure.walk")
            Text(String(format: "%.2f km", viewModelDistance()))
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundColor(.black.opacity(0.7))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.black.opacity(0.06)))
    }

    private func viewModelActiveEnergy() -> Double {
        // TimerViewModel mirrors updates via objectWillChange; access via HealthKit manager estimate through the view model
        // To avoid exposing internals, rely on KVO-like refresh and read from HealthKitManager singleton
        return HealthKitManager.shared.currentActiveEnergy
    }

    private func viewModelDistance() -> Double {
        return HealthKitManager.shared.currentDistance
    }

    private var totalChip: some View {
        HStack(spacing: 6) {
            Image(systemName: "hourglass.bottomhalf.fill")
            Text(workout.totalDurationFormatted)
                .monospacedDigit()
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundColor(.black.opacity(0.7))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.black.opacity(0.06)))
    }

    private func flowGradient() -> AngularGradient {
        // Blend phase wash with HR zone tint to increase color intensity in higher zones
        let phase = phaseWash().opacity(1.0)
        let hr = hrZoneColor()
        let maxHR = max(100, viewModel.estimatedMaxHeartRate)
        let pct = min(1.0, max(0.0, Double(viewModel.heartRate) / Double(maxHR)))
        let hrOpacity = 0.12 + 0.28 * pct // 0.12..0.40
        return AngularGradient(
            gradient: Gradient(colors: [
                phase.opacity(0.0),
                hr.opacity(hrOpacity),
                phase.opacity(0.0),
                hr.opacity(hrOpacity)
            ]),
            center: .center
        )
    }
    private func flowOpacity() -> Double {
        let maxHR = max(100, viewModel.estimatedMaxHeartRate)
        let pct = min(1.0, max(0.0, Double(viewModel.heartRate) / Double(maxHR)))
        return 0.06 + 0.12 * pct
    }
    private func flowScale() -> CGFloat {
        let maxHR = max(100, viewModel.estimatedMaxHeartRate)
        let pct = min(1.0, max(0.0, Double(viewModel.heartRate) / Double(maxHR)))
        let mod = 0.5 - abs(0.5 - viewModel.progress)
        return CGFloat(1.0 + 0.03 * pct * mod)
    }

    private var vitalsBand: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                // Heart Rate
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 14, weight: .semibold))
                    
                    // Always show the number, even when it's 0
                    Text("\(viewModel.heartRate)")
                        .font(.system(size: 16, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(minWidth: 35)  // Fixed width for 3 digits
                    
                    Text("BPM")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundColor(hrZoneColor())
                .frame(minWidth: 95)  // Increased to ensure no truncation
                
                Divider()
                    .frame(height: 16)
                
                // Elapsed Time
                HStack(spacing: 2) {
                    Image(systemName: "timer")
                        .font(.system(size: 12))
                    Text(viewModel.elapsedTimeText)
                        .font(.system(size: 14, weight: .medium))
                        .monospacedDigit()
                }
                .foregroundColor(.black.opacity(0.7))
                
                Divider()
                    .frame(height: 16)
                
                // Calories
                HStack(spacing: 2) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 12))
                    Text(String(format: "%.0f", viewModelActiveEnergy()))
                        .font(.system(size: 14, weight: .medium))
                    Text("kcal")
                        .font(.system(size: 10))
                }
                .foregroundColor(.black.opacity(0.7))
                
                Divider()
                    .frame(height: 16)
                
                // Distance
                HStack(spacing: 2) {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 12))
                    Text(String(format: "%.2f", viewModelDistance()))
                        .font(.system(size: 14, weight: .medium))
                    Text("km")
                        .font(.system(size: 10))
                }
                .foregroundColor(.black.opacity(0.7))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(height: 36)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.black.opacity(0.05))
        )
    }

    
    private func etaEndText() -> String {
        let total = max(0, Int(workout.totalDuration - viewModel.totalElapsedTime))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%02d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
    private func hrZoneColor() -> Color {
        let hr = viewModel.heartRate
        let maxHR = max(100, viewModel.estimatedMaxHeartRate)
        let pct = max(0.0, min(1.2, Double(hr) / Double(maxHR)))
        switch pct {
        case 0..<0.6: return Color(hex: "8BC34A")
        case 0.6..<0.7: return Color(hex: "4CAF50")
        case 0.7..<0.8: return Color(hex: "FFC107")
        case 0.8..<0.9: return Color(hex: "FF9800")
        default: return Color(hex: "F44336")
        }
    }


    private func titleColor() -> Color {
        switch viewModel.currentPhase {
        case .sprint: return Color(hex: "78C7A1")
        case .walk: return Color(hex: "CDB8EF")
        case .getReady: return Color(hex: "FFC107")
        case .completed: return Color(hex: "4CAF50")
        default: return .black
        }
    }
    private func flowAnimDuration() -> Double {
        let maxHR = max(100, viewModel.estimatedMaxHeartRate)
        let pct = min(1.0, max(0.0, Double(viewModel.heartRate) / Double(maxHR)))
        // Faster animation at higher HR: 0.6s at low HR -> 0.22s at high HR
        return 0.6 - 0.38 * pct
    }

}