import AVFoundation
import UIKit

@MainActor
public class AudioManager: NSObject, ObservableObject {
    static let shared = AudioManager()
    
    private var audioPlayer: AVAudioPlayer?
    private var systemSoundID: SystemSoundID = 0
    
    @Published var isCountdownEnabled: Bool = true
    @Published var isHalfTimeAlertEnabled: Bool = true
    @Published var countdownVolume: Float = 0.8
    
    override init() {
        super.init()
        setupAudioSession()
        loadSounds()
        loadSettings()
    }
    
    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Failed to setup audio session: \(error)")
        }
    }
    
    private func loadSounds() {
        // Use system sounds for countdown
        // 1103 is a gentle beep/ping sound
        systemSoundID = 1103
    }
    
    private func loadSettings() {
        let defaults = UserDefaults.standard
        isCountdownEnabled = defaults.object(forKey: "countdown_enabled") as? Bool ?? true
        isHalfTimeAlertEnabled = defaults.object(forKey: "halftime_alert_enabled") as? Bool ?? true
        countdownVolume = defaults.object(forKey: "countdown_volume") as? Float ?? 0.8
    }
    
    public func saveSettings() {
        let defaults = UserDefaults.standard
        defaults.set(isCountdownEnabled, forKey: "countdown_enabled")
        defaults.set(isHalfTimeAlertEnabled, forKey: "halftime_alert_enabled")
        defaults.set(countdownVolume, forKey: "countdown_volume")
    }
    
    // MARK: - Countdown Sounds
    
    public func playCountdownBeep(secondsRemaining: Int) {
        guard isCountdownEnabled else { return }
        
        switch secondsRemaining {
        case 3:
            playTickSound()
            HapticsManager.shared.notification(type: .warning)
        case 2:
            playTickSound()
            HapticsManager.shared.notification(type: .warning)
        case 1:
            playTickSound()
            HapticsManager.shared.notification(type: .error)
        case 0:
            playGoSound()
            HapticsManager.shared.notification(type: .success)
        default:
            break
        }
    }
    
    private func playTickSound() {
        AudioServicesPlaySystemSound(systemSoundID)
    }
    
    private func playGoSound() {
        // Use a slightly different ping for "GO" to indicate start
        AudioServicesPlaySystemSound(1104) // Gentle completion ping
    }
    
    // MARK: - Half-Time Alert
    
    public func playHalfTimeAlert() {
        guard isHalfTimeAlertEnabled else { return }
        
        // Play a bell sound for half-time (midpoint reached!)
        // 1005 is a pleasant bell/chime sound that's not too harsh
        AudioServicesPlaySystemSound(1005) // Bell chime
        
        // Triple haptic tap to make it noticeable
        HapticsManager.shared.impact(style: .heavy)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            HapticsManager.shared.impact(style: .medium)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            HapticsManager.shared.impact(style: .light)
        }
    }
    
    // MARK: - Phase Transition Sounds
    
    public func playPhaseTransition(to phase: WorkoutPhase) {
        switch phase {
        case .sprint:
            // Quick buzz for sprint start
            AudioServicesPlaySystemSound(1519) // Subtle buzz
            HapticsManager.shared.notification(type: .success)
        case .walk:
            // Gentle ping for recovery
            AudioServicesPlaySystemSound(1103) // Soft ping
            HapticsManager.shared.impact(style: .light)
        case .rest:
            // Double ping for rest between rounds
            AudioServicesPlaySystemSound(1103)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                AudioServicesPlaySystemSound(1103)
            }
            HapticsManager.shared.impact(style: .medium)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                HapticsManager.shared.impact(style: .medium)
            }
        case .completed:
            // Triple ping for completion
            AudioServicesPlaySystemSound(1104) // Completion ping
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                AudioServicesPlaySystemSound(1104)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                AudioServicesPlaySystemSound(1104)
            }
            HapticsManager.shared.notification(type: .success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                HapticsManager.shared.notification(type: .success)
            }
        default:
            break
        }
    }
    
    // MARK: - Voice Announcements (Future)
    
    public func announcePhase(_ phase: WorkoutPhase, round: Int? = nil) {
        // This could be expanded to use AVSpeechSynthesizer for voice announcements
        // For now, we'll just use sounds
        playPhaseTransition(to: phase)
    }
}

// Extension to integrate with WorkoutPhase
extension WorkoutPhase {
    var announcementText: String {
        switch self {
        case .sprint:
            return "Sprint!"
        case .walk:
            return "Recover"
        case .rest:
            return "Rest"
        case .getReady:
            return "Get Ready"
        case .completed:
            return "Workout Complete!"
        case .paused:
            return "Paused"
        case .notStarted:
            return ""
        }
    }
}