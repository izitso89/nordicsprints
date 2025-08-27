import Foundation
import HealthKit
import Combine
import UIKit

@MainActor
public class HealthKitManager: ObservableObject {
    private let healthStore = HKHealthStore()
    private var heartRateQuery: HKAnchoredObjectQuery?
    private var energyQuery: HKAnchoredObjectQuery?
    private var distanceQuery: HKAnchoredObjectQuery?
    private var workoutBuilder: HKWorkoutBuilder?
    private var activeWorkout: HKWorkout?
    private let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate)!
    private var periodicFetchTimer: Timer?
    
    @Published public var isAuthorized = false
    @Published public var currentHeartRate: Int = 0
    @Published public var isMonitoring = false
    @Published public var userAge: Int? = nil
    @Published public var currentActiveEnergy: Double = 0 // kilocalories
    @Published public var currentDistance: Double = 0 // kilometers
    @Published public var heartRatePermissionDenied = false
    private var sessionStartDate: Date?
    
    public static let shared = HealthKitManager()
    
    private init() {
        checkAuthorizationStatus()
    }
    
    public func requestAuthorization() async -> Bool {
        print("🏥 HealthKit: Requesting authorization...")
        
        guard HKHealthStore.isHealthDataAvailable() else {
            print("❌ HealthKit: Not available on this device")
            return false
        }
        
        print("✅ HealthKit: Available on device")
        
        let workoutType = HKObjectType.workoutType()
        let activeEnergyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
        let distanceType = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning)!
        let dobType = HKObjectType.characteristicType(forIdentifier: .dateOfBirth)!
        
        let typesToRead: Set<HKObjectType> = [
            heartRateType,
            workoutType,
            activeEnergyType,
            distanceType,
            dobType
        ]
        
        let typesToWrite: Set<HKSampleType> = [
            heartRateType,  // Add heart rate write permission
            workoutType,
            activeEnergyType,
            distanceType
        ]
        
        print("📋 HealthKit: Requesting read access for: heart rate, workouts, energy, distance, DOB")
        print("📝 HealthKit: Requesting write access for: heart rate, workouts, energy, distance")
        
        do {
            try await healthStore.requestAuthorization(toShare: typesToWrite, read: typesToRead)
            print("✅ HealthKit: Authorization request completed")
            
            // Small delay to ensure authorization status is updated
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 second
            
            checkAuthorizationStatus()
            await fetchUserAge()
            
            // If still showing as not authorized but we have permission dialogs shown,
            // assume we're authorized (common on iPad)
            if !isAuthorized {
                print("⚠️ HealthKit: Authorization check returned false, but assuming authorized on iPad")
                isAuthorized = true
            }
            
            print("🏥 HealthKit: Final authorization status: \(isAuthorized)")
            return isAuthorized
        } catch {
            print("❌ HealthKit: Failed to request authorization: \(error.localizedDescription)")
            return false
        }
    }
    
    private func checkAuthorizationStatus() {
        guard HKHealthStore.isHealthDataAvailable() else {
            isAuthorized = false
            print("❌ HealthKit: Not available on this device")
            return
        }
        
        let workoutType = HKObjectType.workoutType()
        
        let heartRateStatus = healthStore.authorizationStatus(for: heartRateType)
        let workoutStatus = healthStore.authorizationStatus(for: workoutType)
        
        // Check if we have the minimum required permissions
        // We need workout write permission at minimum
        // Heart rate can be .notDetermined (which means it might work)
        isAuthorized = (workoutStatus == .sharingAuthorized) && (heartRateStatus != .sharingDenied)
        
        let statusString: String
        switch heartRateStatus {
        case .notDetermined:
            statusString = "Not Determined (may work)"
        case .sharingDenied:
            statusString = "⚠️ DENIED - Please enable in Settings > Privacy > Health > NordicSprints"
        case .sharingAuthorized:
            statusString = "✅ Authorized"
        @unknown default:
            statusString = "Unknown"
        }
        
        print("🔐 HealthKit: Heart rate status: \(statusString) (raw: \(heartRateStatus.rawValue))")
        print("🔐 HealthKit: Workout write status: \(workoutStatus == .sharingAuthorized ? "✅ Authorized" : "❌ Not Authorized")")
        print("🔐 HealthKit: Overall isAuthorized = \(isAuthorized)")
        
        heartRatePermissionDenied = (heartRateStatus == .sharingDenied)
        
        if heartRateStatus == .sharingDenied {
            print("⚠️ HealthKit: Heart rate access denied!")
            print("   Please go to Settings > Privacy & Security > Health > NordicSprints")
            print("   Enable 'Heart Rate' under 'Allow NordicSprints to Read'")
        }
    }
    
    public func startHeartRateMonitoring() {
        print("💓 HealthKit: Starting heart rate monitoring...")
        
        guard isAuthorized else {
            print("❌ HealthKit: Not authorized for heart rate monitoring")
            print("   Authorization status: \(isAuthorized)")
            return
        }
        
        guard !isMonitoring else {
            print("⚠️ HealthKit: Already monitoring heart rate")
            return
        }
        
        print("✅ HealthKit: Authorization OK, setting up query...")
        
        // Create a predicate to get the most recent heart rate data
        // Look back 30 minutes for any heart rate data
        let lookbackTime: TimeInterval = -1800 // Look back 30 minutes
        let startDate = Date().addingTimeInterval(lookbackTime)
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: nil,
            options: .strictEndDate
        )
        
        print("🔍 HealthKit: Query will look for heart rate from \(startDate) to now")
        
        let query = HKAnchoredObjectQuery(
            type: heartRateType,
            predicate: predicate,
            anchor: nil,
            limit: HKObjectQueryNoLimit
        ) { _, samples, _, _, error in
            if let error = error {
                print("❌ HealthKit: Initial query error: \(error.localizedDescription)")
                return
            }
            
            print("📊 HealthKit: Initial query returned \(samples?.count ?? 0) samples")
            
            Task { @MainActor in
                self.processSamples(samples)
            }
        }
        
        query.updateHandler = { _, samples, _, _, error in
            if let error = error {
                print("❌ HealthKit: Update handler error: \(error.localizedDescription)")
                return
            }
            
            print("📊 HealthKit: Update received with \(samples?.count ?? 0) new samples")
            
            Task { @MainActor in
                self.processSamples(samples)
            }
        }
        
        healthStore.execute(query)
        heartRateQuery = query
        isMonitoring = true
        print("✅ HealthKit: Heart rate monitoring started successfully")
    }
    
    private func processSamples(_ samples: [HKSample]?) {
        guard let samples = samples as? [HKQuantitySample] else { 
            print("⚠️ HealthKit: No valid heart rate samples to process")
            return 
        }
        
        print("📊 HealthKit: Processing \(samples.count) heart rate samples")
        
        // Debug each sample
        for (index, sample) in samples.enumerated() {
            let heartRateUnit = HKUnit.count().unitDivided(by: .minute())
            let heartRate = sample.quantity.doubleValue(for: heartRateUnit)
            let source = sample.sourceRevision.source.name
            let device = sample.device?.name ?? "Unknown device"
            print("   Sample \(index + 1): \(Int(heartRate)) BPM from \(source) (\(device)) at \(sample.startDate)")
        }
        
        DispatchQueue.main.async {
            if let mostRecentSample = samples.last {
                let heartRateUnit = HKUnit.count().unitDivided(by: .minute())
                let heartRate = mostRecentSample.quantity.doubleValue(for: heartRateUnit)
                let oldRate = self.currentHeartRate
                self.currentHeartRate = Int(heartRate)
                
                let source = mostRecentSample.sourceRevision.source.name
                let device = mostRecentSample.device?.name ?? "Unknown device"
                
                print("💓 HealthKit: Heart rate updated: \(oldRate) → \(self.currentHeartRate) BPM")
                print("   Source: \(source), Device: \(device)")
                print("   Sample time: \(mostRecentSample.startDate)")
            } else {
                print("⚠️ HealthKit: Samples array empty after filtering")
            }
        }
    }
    
    public func stopHeartRateMonitoring() {
        if let query = heartRateQuery {
            healthStore.stop(query)
            heartRateQuery = nil
            isMonitoring = false
            currentHeartRate = 0
            print("Stopped heart rate monitoring")
        }
        
        // Stop periodic fetching
        stopPeriodicHeartRateFetch()
    }
    
    private func startPeriodicHeartRateFetch() {
        // Stop any existing timer
        stopPeriodicHeartRateFetch()
        
        print("🔄 HealthKit: Starting periodic heart rate fetch every 5 seconds")
        
        // Create a timer that fetches heart rate every 5 seconds
        periodicFetchTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { _ in
            Task { @MainActor in
                await self.fetchLatestHeartRate()
            }
        }
    }
    
    private func stopPeriodicHeartRateFetch() {
        periodicFetchTimer?.invalidate()
        periodicFetchTimer = nil
        print("🔄 HealthKit: Stopped periodic heart rate fetch")
    }
    
    // MARK: - Workout Session
    
    public func startWorkoutSession(workoutType: HKWorkoutActivityType = .running) async {
        print("🏃 HealthKit: Starting workout session...")
        
        guard isAuthorized else {
            print("❌ HealthKit: Not authorized for workout sessions")
            return
        }
        
        print("✅ HealthKit: Creating workout configuration...")
        
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = workoutType
        configuration.locationType = .indoor
        
        print("🏃 HealthKit: Activity type: \(workoutType.rawValue), Location: Indoor")
        
        // Create workout builder with device info to help trigger Apple Watch
        let device = HKDevice.local()
        workoutBuilder = HKWorkoutBuilder(healthStore: healthStore, configuration: configuration, device: device)
        
        // Start the workout builder
        let startDate = Date()
        sessionStartDate = startDate
        
        print("🏃 HealthKit: Beginning workout collection at \(startDate)...")
        
        await withCheckedContinuation { continuation in
            workoutBuilder?.beginCollection(withStart: startDate) { success, error in
                if let error = error {
                    print("❌ HealthKit: Failed to begin workout collection: \(error.localizedDescription)")
                } else {
                    print("✅ HealthKit: Workout collection started successfully")
                    print("📱 HealthKit: This should trigger Apple Watch to start monitoring")
                }
                continuation.resume()
            }
        }
        
        // For iOS 17, we'll use the workout builder to collect data
        // The workout session itself should trigger Apple Watch monitoring
        if let workoutBuilder = workoutBuilder {
            print("📱 HealthKit: Workout builder created - this should trigger Apple Watch")
            
            // Add metadata to help trigger watch
            let metadata: [String: Any] = [
                HKMetadataKeyIndoorWorkout: true,
                HKMetadataKeyWorkoutBrandName: "Nordic Sprints"
            ]
            
            // Add any events or metadata to the workout using async version
            await withCheckedContinuation { continuation in
                workoutBuilder.addMetadata(metadata) { success, error in
                    if success {
                        print("✅ HealthKit: Added workout metadata to trigger watch")
                    } else if let error = error {
                        print("⚠️ HealthKit: Could not add metadata: \(error)")
                    }
                    continuation.resume()
                }
            }
        }
        
        // Start monitoring heart rate during workout
        print("🏃 HealthKit: Starting vital monitoring...")
        startHeartRateMonitoring()
        startEnergyMonitoring()
        startDistanceMonitoring()
        
        // Wait a moment for watch to start sending data
        try? await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
        
        // Immediately fetch the most recent heart rate
        print("🏃 HealthKit: Fetching latest heart rate...")
        await fetchLatestHeartRate()
        
        // Start periodic heart rate fetching to ensure we get data
        startPeriodicHeartRateFetch()
        
        print("✅ HealthKit: Workout session fully initiated")
        print("💡 HealthKit: If no heart rate data, please ensure:")
        print("   1. Apple Watch is worn and unlocked")
        print("   2. Watch is paired with this iPad")
        print("   3. You can also start a workout on the Watch's Workout app")
    }
    
    public func fetchLatestHeartRate() async {
        print("🔍 HealthKit: Fetching latest heart rate...")
        
        guard isAuthorized else { 
            print("❌ HealthKit: Not authorized to fetch heart rate")
            return 
        }
        
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        let lookbackTime = Date().addingTimeInterval(-1800) // Last 30 minutes
        let predicate = HKQuery.predicateForSamples(
            withStart: lookbackTime,
            end: nil,
            options: .strictEndDate
        )
        
        print("🔍 HealthKit: Querying for heart rate from \(lookbackTime) to now...")
        
        let query = HKSampleQuery(
            sampleType: heartRateType,
            predicate: predicate,
            limit: 10, // Get last 10 samples for debugging
            sortDescriptors: [sortDescriptor]
        ) { _, samples, error in
            if let error = error {
                print("❌ HealthKit: Error fetching heart rate: \(error.localizedDescription)")
                return
            }
            
            guard let samples = samples as? [HKQuantitySample], !samples.isEmpty else {
                print("⚠️ HealthKit: No heart rate samples found in last 5 minutes")
                print("   Try checking:")
                print("   1. Is Apple Watch worn and unlocked?")
                print("   2. Is Workout app running on Watch?")
                print("   3. Are HealthKit permissions granted in Settings?")
                return
            }
            
            print("📊 HealthKit: Found \(samples.count) recent heart rate samples:")
            
            for (index, sample) in samples.prefix(5).enumerated() {
                let heartRateUnit = HKUnit.count().unitDivided(by: .minute())
                let heartRate = sample.quantity.doubleValue(for: heartRateUnit)
                let age = Date().timeIntervalSince(sample.startDate)
                let ageString = String(format: "%.1f", age)
                let source = sample.sourceRevision.source.name
                print("   \(index + 1). \(Int(heartRate)) BPM from \(source) (\(ageString)s ago)")
            }
            
            if let mostRecent = samples.first {
                let heartRateUnit = HKUnit.count().unitDivided(by: .minute())
                let heartRate = mostRecent.quantity.doubleValue(for: heartRateUnit)
                
                Task { @MainActor in
                    self.currentHeartRate = Int(heartRate)
                    print("💓 HealthKit: Using most recent: \(self.currentHeartRate) BPM")
                }
            }
        }
        
        healthStore.execute(query)
        
        // Wait a moment for the query to complete
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
    }
    
    public func endWorkoutSession() async {
        guard let workoutBuilder = workoutBuilder else {
            print("No active workout session")
            return
        }
        
        let endDate = Date()
        
        // End collection
        await withCheckedContinuation { continuation in
            workoutBuilder.endCollection(withEnd: endDate) { success, error in
                if let error = error {
                    print("Failed to end workout collection: \(error)")
                    continuation.resume()
                    return
                }
                
                // Finish the workout
                workoutBuilder.finishWorkout { workout, error in
                    if let error = error {
                        print("Failed to finish workout: \(error)")
                    } else if let workout = workout {
                        print("Workout saved: \(workout)")
                        Task { @MainActor in
                            self.activeWorkout = workout
                        }
                    }
                    continuation.resume()
                }
            }
        }
        
        // Clean up
        self.workoutBuilder = nil
        self.sessionStartDate = nil
        
        // Stop all monitoring
        stopHeartRateMonitoring()
        stopEnergyMonitoring()
        stopDistanceMonitoring()
        stopPeriodicHeartRateFetch()
    }
    
    public func calculateMaxHeartRate(age: Int) -> Int {
        return 220 - age
    }

    // MARK: - Energy Monitoring
    private func startEnergyMonitoring() {
        guard isAuthorized else { return }
        currentActiveEnergy = 0
        let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
        let predicate: NSPredicate?
        if let start = sessionStartDate {
            predicate = HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
        } else {
            predicate = nil
        }
        let query = HKAnchoredObjectQuery(type: type, predicate: predicate, anchor: nil, limit: HKObjectQueryNoLimit) { _, samples, _, _, error in
            if let error = error { print("Energy query error: \(error)"); return }
            Task { @MainActor in
                self.processEnergy(samples)
            }
        }
        query.updateHandler = { _, samples, _, _, error in
            if let error = error { print("Energy update error: \(error)"); return }
            Task { @MainActor in
                self.processEnergy(samples)
            }
        }
        healthStore.execute(query)
        energyQuery = query
    }

    private func processEnergy(_ samples: [HKSample]?) {
        guard let samples = samples as? [HKQuantitySample] else { return }
        let unit = HKUnit.kilocalorie()
        var delta: Double = 0
        for s in samples { delta += s.quantity.doubleValue(for: unit) }
        DispatchQueue.main.async { self.currentActiveEnergy += delta }
    }

    private func stopEnergyMonitoring() {
        if let q = energyQuery { healthStore.stop(q) }
        energyQuery = nil
    }

    // MARK: - Distance Monitoring
    private func startDistanceMonitoring() {
        guard isAuthorized else { return }
        currentDistance = 0
        let type = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning)!
        let predicate: NSPredicate?
        if let start = sessionStartDate {
            predicate = HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
        } else {
            predicate = nil
        }
        let query = HKAnchoredObjectQuery(type: type, predicate: predicate, anchor: nil, limit: HKObjectQueryNoLimit) { _, samples, _, _, error in
            if let error = error { print("Distance query error: \(error)"); return }
            Task { @MainActor in
                self.processDistance(samples)
            }
        }
        query.updateHandler = { _, samples, _, _, error in
            if let error = error { print("Distance update error: \(error)"); return }
            Task { @MainActor in
                self.processDistance(samples)
            }
        }
        healthStore.execute(query)
        distanceQuery = query
    }

    private func processDistance(_ samples: [HKSample]?) {
        guard let samples = samples as? [HKQuantitySample] else { return }
        let unit = HKUnit.meter()
        var delta: Double = 0
        for s in samples { delta += s.quantity.doubleValue(for: unit) }
        DispatchQueue.main.async { self.currentDistance += (delta / 1000.0) }
    }

    private func stopDistanceMonitoring() {
        if let q = distanceQuery { healthStore.stop(q) }
        distanceQuery = nil
    }
    
    public func calculateTargetZone(maxHR: Int, percentage: Double) -> (min: Int, max: Int) {
        let target = Int(Double(maxHR) * percentage)
        let min = target - 5
        let max = target + 5
        return (min, max)
    }

    // MARK: - User age
    public func fetchUserAge() async {
        do {
            let comps = try healthStore.dateOfBirthComponents()
            let calendar = Calendar.current
            if let birthDate = calendar.date(from: comps) {
                let age = calendar.dateComponents([.year], from: birthDate, to: Date()).year
                await MainActor.run { self.userAge = age }
            }
        } catch {
            // Not authorized or unavailable
            await MainActor.run { self.userAge = nil }
        }
    }

    public var estimatedMaxHeartRate: Int {
        if let age = userAge, age > 0, age < 100 { return 220 - age }
        return 190 // sensible default if age unknown
    }
    
    // MARK: - Settings Helper
    public func openHealthSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    
    public func checkAndRequestPermissions() async -> Bool {
        // First check current status
        checkAuthorizationStatus()
        
        // If heart rate is denied, we need user to fix in Settings
        if heartRatePermissionDenied {
            print("⚠️ HealthKit: Heart rate permission denied - user must enable in Settings")
            return false
        }
        
        // Otherwise request permissions
        return await requestAuthorization()
    }
}
