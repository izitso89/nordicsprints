import UIKit

public enum HapticStyle {
    case tick
    case success
    case warning
    case error
}

@MainActor
public struct HapticsManager: Sendable {
    public static let shared = HapticsManager()
    private init() {}

    public func tick() {
        Task { @MainActor in
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.prepare()
            generator.impactOccurred()
        }
    }

    public func notify(_ style: HapticStyle) {
        Task { @MainActor in
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            switch style {
            case .success:
                generator.notificationOccurred(.success)
            case .warning:
                generator.notificationOccurred(.warning)
            case .error:
                generator.notificationOccurred(.error)
            case .tick:
                let impact = UIImpactFeedbackGenerator(style: .medium)
                impact.prepare()
                impact.impactOccurred()
            }
        }
    }

    public func successPulse() {
        Task { @MainActor in
            let medium = UIImpactFeedbackGenerator(style: .medium)
            let light = UIImpactFeedbackGenerator(style: .light)
            medium.prepare()
            light.prepare()
            medium.impactOccurred()
            
            Task {
                try? await Task.sleep(nanoseconds: 120_000_000) // 0.12 seconds
                await MainActor.run {
                    light.impactOccurred()
                }
            }
        }
    }
    
    public func notification(type: UINotificationFeedbackGenerator.FeedbackType) {
        Task { @MainActor in
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(type)
        }
    }
    
    public func impact(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Task { @MainActor in
            let generator = UIImpactFeedbackGenerator(style: style)
            generator.prepare()
            generator.impactOccurred()
        }
    }
}
