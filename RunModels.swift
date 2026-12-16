import Foundation
import SwiftUI

enum DistanceUnit: String, CaseIterable, Identifiable {
    case miles = "Miles"
    case kilometers = "KM"
    
    var id: String { rawValue }
    var shortLabel: String { self == .miles ? "mi" : "km" }
    var metersPerUnit: Double { self == .miles ? 1609.344 : 1000.0 }
}

enum GoalType: String, CaseIterable, Identifiable {
    case distance = "Distance"
    case time = "Time"
    case paceTarget = "Distance + Time"
    case open = "Open Run"
    
    var id: String { rawValue }
}

enum CoachPersona: String, CaseIterable, Identifiable {
    case encouraging = "Encouraging"
    case yelling = "Yelling Coach"
    
    var id: String { rawValue }
    
    var accentColor: Color {
        self == .encouraging ? Color(red: 0.12, green: 0.78, blue: 0.72) : Color(red: 0.96, green: 0.22, blue: 0.18)
    }
    
    var backgroundColor: Color {
        self == .encouraging ? Color(red: 0.06, green: 0.10, blue: 0.14) : Color(red: 0.07, green: 0.03, blue: 0.03)
    }
    
    var subtitle: String {
        self == .encouraging
            ? "Warm, steady, positive reinforcement"
            : "Intense, loud, drill-sergeant accountability"
    }
}

struct FeedbackSettings {
    // Trigger Intervals
    var enableTimeInterval: Bool = true
    var timeIntervalMinutes: Int = 5 // 1, 2, 5, 10
    
    var enableDistanceInterval: Bool = true
    var distanceIntervalUnits: Double = 1.0 // 0.25, 0.5, 1.0
    
    var enablePaceAlerts: Bool = true
    var paceToleranceSeconds: Double = 15.0 // Alert if 15s slower/faster than target
    
    // Spoken Metrics Checkboxes
    var speakCurrentPace: Bool = true
    var speakAveragePace: Bool = false
    var speakDistance: Bool = true
    var speakElapsedTime: Bool = true
    var speakRemainingGoal: Bool = true
    var speakCoachPhrases: Bool = true
}

struct RunConfiguration {
    var unit: DistanceUnit = .miles
    var goalType: GoalType = .distance
    var targetDistance: Double = 3.0
    var targetMinutes: Int = 30
    var persona: CoachPersona = .encouraging
    var feedback: FeedbackSettings = FeedbackSettings()
    
    /// Required pace in seconds per unit (Miles or KM) when GoalType is .paceTarget
    var requiredPaceSecondsPerUnit: Double? {
        guard goalType == .paceTarget, targetDistance > 0 else { return nil }
        return Double(targetMinutes * 60) / targetDistance
    }
}

struct CoachPhraseBank {
    static func randomBanner(persona: CoachPersona, isBehindPace: Bool?) -> String {
        switch persona {
        case .encouraging:
            if isBehindPace == true {
                return [
                    "Stay relaxed—smoothly pick up your cadence.",
                    "You've got plenty in the tank. Gentle push!",
                    "Deep breath, tall posture, find your rhythm."
                ].randomElement()!
            } else {
                return [
                    "You're doing great! Keep this smooth rhythm.",
                    "Strong, steady strides. Own every step!",
                    "Awesome work—your consistency is paying off."
                ].randomElement()!
            }
        case .yelling:
            if isBehindPace == true {
                return [
                    "YOU ARE FALLING BEHIND! MOVE THOSE FEET!",
                    "DO NOT QUIT ON YOURSELF! PICK IT UP NOW!",
                    "WAKE UP! THIS IS NOT A SUNDAY WALK—PUSH!"
                ].randomElement()!
            } else {
                return [
                    "KEEP CRUSHING IT! DO NOT LET UP!",
                    "YOU OWN THIS ROAD! KEEP PUSHING THE PACE!",
                    "LOCK IN! FINISH STRONGER THAN YOU STARTED!"
                ].randomElement()!
            }
        }
    }
    
    static func spokenPhrase(persona: CoachPersona, isBehindPace: Bool?) -> String {
        switch persona {
        case .encouraging:
            if isBehindPace == true {
                return "You are slightly behind your target pace. Relax your shoulders and gradually build speed. You can do this!"
            } else {
                return "Fantastic work out there! Keep breathing steady and hold this strong rhythm."
            }
        case .yelling:
            if isBehindPace == true {
                return "Hey! You are slipping behind target pace! Stop coasting, drive your arms, and speed up right now!"
            } else {
                return "You are on fire! Do not get comfortable—keep attacking that pace!"
            }
        }
    }
}

struct PaceFormatter {
    static func formatPace(secondsPerUnit: Double) -> String {
        guard secondsPerUnit.isFinite, secondsPerUnit > 0, secondsPerUnit < 3600 else {
            return "--:--"
        }
        let mins = Int(secondsPerUnit) / 60
        let secs = Int(secondsPerUnit) % 60
        return String(format: "%d:%02d", mins, secs)
    }
    
    static func spokenPace(secondsPerUnit: Double, unit: DistanceUnit) -> String {
        guard secondsPerUnit.isFinite, secondsPerUnit > 0, secondsPerUnit < 3600 else {
            return "calculating"
        }
        let mins = Int(secondsPerUnit) / 60
        let secs = Int(secondsPerUnit) % 60
        let unitWord = unit == .miles ? "per mile" : "per kilometer"
        if secs == 0 {
            return "\(mins) minutes \(unitWord)"
        }
        return "\(mins) minutes \(secs) seconds \(unitWord)"
    }
    
    static func formatDuration(seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let hrs = total / 3600
        let mins = (total % 3600) / 60
        let secs = total % 60
        if hrs > 0 {
            return String(format: "%d:%02d:%02d", hrs, mins, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }
}
