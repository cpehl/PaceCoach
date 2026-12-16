import Foundation
import CoreLocation
import Combine

@MainActor
final class RunTrackerManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var isRunning: Bool = false
    @Published var isPaused: Bool = false
    @Published var elapsedSeconds: TimeInterval = 0
    @Published var totalDistanceMeters: Double = 0
    @Published var currentPaceSecondsPerUnit: Double = 0
    @Published var liveBannerText: String = ""
    @Published var isBehindTargetPace: Bool? = nil
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    
    private let locationManager = CLLocationManager()
    private var timer: Timer?
    private var config: RunConfiguration = RunConfiguration()
    private let audioCoach = AudioCoachManager()
    
    private var lastValidLocation: CLLocation?
    private var recentLocations: [CLLocation] = []
    
    // Trigger Tracking
    private var nextTimeTriggerSeconds: TimeInterval = 0
    private var nextDistanceTriggerUnits: Double = 0
    private var lastPaceAlertTimestamp: TimeInterval = -999
    
    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.activityType = .fitness
        locationManager.distanceFilter = 3
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false
        locationManager.showsBackgroundLocationIndicator = true
        authorizationStatus = locationManager.authorizationStatus
    }
    
    func requestPermissions() {
        locationManager.requestWhenInUseAuthorization()
        locationManager.requestAlwaysAuthorization()
    }
    
    func startRun(with configuration: RunConfiguration) {
        config = configuration
        elapsedSeconds = 0
        totalDistanceMeters = 0
        currentPaceSecondsPerUnit = 0
        lastValidLocation = nil
        recentLocations.removeAll()
        isBehindTargetPace = nil
        lastPaceAlertTimestamp = -999
        
        // Set first interval milestones
        nextTimeTriggerSeconds = TimeInterval(config.feedback.timeIntervalMinutes * 60)
        nextDistanceTriggerUnits = config.feedback.distanceIntervalUnits
        
        liveBannerText = CoachPhraseBank.randomBanner(persona: config.persona, isBehindPace: false)
        
        isRunning = true
        isPaused = false
        
        requestPermissions()
        locationManager.startUpdatingLocation()
        startTimer()
        
        let intro = config.persona == .encouraging
            ? "Run started. Have a great workout!"
            : "Clock is running! Let's get to work!"
        audioCoach.speak(text: intro, persona: config.persona)
    }
    
    func pauseRun() {
        isPaused = true
        timer?.invalidate()
        locationManager.stopUpdatingLocation()
        audioCoach.speak(text: "Run paused.", persona: config.persona)
    }
    
    func resumeRun() {
        isPaused = false
        lastValidLocation = nil
        recentLocations.removeAll()
        locationManager.startUpdatingLocation()
        startTimer()
        audioCoach.speak(text: "Resuming run.", persona: config.persona)
    }
    
    func stopRun() {
        isRunning = false
        isPaused = false
        timer?.invalidate()
        locationManager.stopUpdatingLocation()
        audioCoach.speak(text: "Workout complete. Great effort!", persona: config.persona)
    }
    
    func triggerManualTestCue() {
        liveBannerText = CoachPhraseBank.randomBanner(persona: config.persona, isBehindPace: isBehindTargetPace)
        let message = buildSpokenUpdate(includePaceWarning: isBehindTargetPace ?? false)
        audioCoach.speak(text: message, persona: config.persona)
    }
    
    // MARK: - Computed Metrics
    
    var distanceInSelectedUnits: Double {
        totalDistanceMeters / config.unit.metersPerUnit
    }
    
    var averagePaceSecondsPerUnit: Double {
        guard distanceInSelectedUnits > 0.01 else { return 0 }
        return elapsedSeconds / distanceInSelectedUnits
    }
    
    var goalProgressFraction: Double {
        switch config.goalType {
        case .distance, .paceTarget:
            guard config.targetDistance > 0 else { return 0 }
            return min(1.0, distanceInSelectedUnits / config.targetDistance)
        case .time:
            let totalGoalSec = Double(config.targetMinutes * 60)
            guard totalGoalSec > 0 else { return 0 }
            return min(1.0, elapsedSeconds / totalGoalSec)
        case .open:
            return 0
        }
    }
    
    var remainingGoalSummary: String {
        switch config.goalType {
        case .distance:
            let rem = max(0, config.targetDistance - distanceInSelectedUnits)
            return String(format: "%.2f %@ left", rem, config.unit.shortLabel)
        case .time:
            let rem = max(0, Double(config.targetMinutes * 60) - elapsedSeconds)
            return "\(PaceFormatter.formatDuration(seconds: rem)) left"
        case .paceTarget:
            let remDist = max(0, config.targetDistance - distanceInSelectedUnits)
            let remTime = max(0, Double(config.targetMinutes * 60) - elapsedSeconds)
            return String(format: "%.2f %@ in %@", remDist, config.unit.shortLabel, PaceFormatter.formatDuration(seconds: remTime))
        case .open:
            return "Open Run"
        }
    }
    
    // MARK: - Timer & Triggers
    
    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }
    
    private func tick() {
        guard isRunning, !isPaused else { return }
        elapsedSeconds += 1
        evaluatePaceStatus()
        checkFeedbackTriggers()
    }
    
    private func evaluatePaceStatus() {
        guard let targetPace = config.requiredPaceSecondsPerUnit, currentPaceSecondsPerUnit > 0 else {
            isBehindTargetPace = nil
            return
        }
        let diff = currentPaceSecondsPerUnit - targetPace
        if diff > config.feedback.paceToleranceSeconds {
            isBehindTargetPace = true
        } else if diff < -config.feedback.paceToleranceSeconds {
            isBehindTargetPace = false
        }
    }
    
    private func checkFeedbackTriggers() {
        var shouldSpeak = false
        var paceAlertTriggered = false
        
        // 1. Time Interval Trigger
        if config.feedback.enableTimeInterval && config.feedback.timeIntervalMinutes > 0 {
            if elapsedSeconds >= nextTimeTriggerSeconds {
                shouldSpeak = true
                nextTimeTriggerSeconds += TimeInterval(config.feedback.timeIntervalMinutes * 60)
            }
        }
        
        // 2. Distance Interval Trigger
        if config.feedback.enableDistanceInterval && config.feedback.distanceIntervalUnits > 0 {
            if distanceInSelectedUnits >= nextDistanceTriggerUnits {
                shouldSpeak = true
                nextDistanceTriggerUnits += config.feedback.distanceIntervalUnits
            }
        }
        
        // 3. Target Pace Alert Trigger (45-second cooldown so coach doesn't repeat constantly)
        if config.feedback.enablePaceAlerts,
           config.goalType == .paceTarget,
           isBehindTargetPace == true,
           (elapsedSeconds - lastPaceAlertTimestamp) >= 45 {
            shouldSpeak = true
            paceAlertTriggered = true
            lastPaceAlertTimestamp = elapsedSeconds
        }
        
        if shouldSpeak {
            liveBannerText = CoachPhraseBank.randomBanner(persona: config.persona, isBehindPace: isBehindTargetPace)
            let spoken = buildSpokenUpdate(includePaceWarning: paceAlertTriggered)
            audioCoach.speak(text: spoken, persona: config.persona)
        }
    }
    
    private func buildSpokenUpdate(includePaceWarning: Bool) -> String {
        var parts: [String] = []
        let fb = config.feedback
        
        if fb.speakDistance {
            let unitName = config.unit == .miles ? "miles" : "kilometers"
            parts.append(String(format: "Distance: %.2f %@.", distanceInSelectedUnits, unitName))
        }
        
        if fb.speakElapsedTime {
            let mins = Int(elapsedSeconds) / 60
            let secs = Int(elapsedSeconds) % 60
            parts.append("Time: \(mins) minutes \(secs) seconds.")
        }
        
        if fb.speakCurrentPace {
            let paceText = PaceFormatter.spokenPace(secondsPerUnit: currentPaceSecondsPerUnit, unit: config.unit)
            parts.append("Current pace: \(paceText).")
        }
        
        if fb.speakAveragePace {
            let avgText = PaceFormatter.spokenPace(secondsPerUnit: averagePaceSecondsPerUnit, unit: config.unit)
            parts.append("Average pace: \(avgText).")
        }
        
        if fb.speakRemainingGoal && config.goalType != .open {
            parts.append("Remaining: \(remainingGoalSummary).")
        }
        
        if fb.speakCoachPhrases || includePaceWarning {
            parts.append(CoachPhraseBank.spokenPhrase(persona: config.persona, isBehindPace: isBehindTargetPace))
        }
        
        return parts.joined(separator: " ")
    }
    
    // MARK: - CLLocationManagerDelegate
    
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
        }
    }
    
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            self.processLocations(locations)
        }
    }
    
    private func processLocations(_ locations: [CLLocation]) {
        guard isRunning, !isPaused else { return }
        
        for location in locations {
            // Ignore inaccurate GPS points
            guard location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= 25 else { continue }
            
            if let last = lastValidLocation {
                let delta = location.distance(from: last)
                if delta > 0.5 && delta < 100 {
                    totalDistanceMeters += delta
                }
            }
            lastValidLocation = location
            
            // Maintain a 20-second rolling window for smooth current pace
            recentLocations.append(location)
            let cutoff = location.timestamp.addingTimeInterval(-20)
            recentLocations.removeAll { $0.timestamp < cutoff }
            
            if recentLocations.count >= 2,
               let first = recentLocations.first,
               let newest = recentLocations.last {
                let windowSeconds = newest.timestamp.timeIntervalSince(first.timestamp)
                var windowMeters: Double = 0
                for i in 1..<recentLocations.count {
                    windowMeters += recentLocations[i].distance(from: recentLocations[i - 1])
                }
                let windowUnits = windowMeters / config.unit.metersPerUnit
                if windowSeconds >= 5 && windowUnits > 0.002 {
                    currentPaceSecondsPerUnit = windowSeconds / windowUnits
                }
            }
        }
    }
}
