import SwiftUI

struct ContentView: View {
    @StateObject private var tracker = RunTrackerManager()
    @State private var config = RunConfiguration()
    @State private var showingSummary = false
    
    var body: some View {
        NavigationStack {
            if tracker.isRunning {
                ActiveRunView(tracker: tracker, config: config) {
                    tracker.stopRun()
                    showingSummary = true
                }
            } else {
                SetupRunView(config: $config) {
                    tracker.startRun(with: config)
                }
            }
        }
        .sheet(isPresented: $showingSummary) {
            RunSummaryView(tracker: tracker, config: config)
        }
    }
}

// MARK: - 1. Setup Screen

struct SetupRunView: View {
    @Binding var config: RunConfiguration
    let onStartRun: () -> Void
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Header & Unit Toggle
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("PaceCoach")
                            .font(.largeTitle.bold())
                        Text("Set your target & coaching style")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("Unit", selection: $config.unit) {
                        ForEach(DistanceUnit.allCases) { unit in
                            Text(unit.rawValue).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 130)
                }
                
                // Goal Type Card
                VStack(alignment: .leading, spacing: 14) {
                    Text("RUN GOAL")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    
                    Picker("Goal Type", selection: $config.goalType) {
                        ForEach(GoalType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    
                    if config.goalType == .distance || config.goalType == .paceTarget {
                        HStack {
                            Text("Target Distance")
                            Spacer()
                            Stepper(
                                String(format: "%.1f %@", config.targetDistance, config.unit.shortLabel),
                                value: $config.targetDistance,
                                in: 0.5...50.0,
                                step: 0.5
                            )
                            .fixedSize()
                        }
                    }
                    
                    if config.goalType == .time || config.goalType == .paceTarget {
                        HStack {
                            Text("Target Time")
                            Spacer()
                            Stepper(
                                "\(config.targetMinutes) min",
                                value: $config.targetMinutes,
                                in: 5...240,
                                step: 5
                            )
                            .fixedSize()
                        }
                    }
                    
                    if let reqPace = config.requiredPaceSecondsPerUnit {
                        HStack {
                            Image(systemName: "speedometer")
                            Text("Required Pace: **\(PaceFormatter.formatPace(secondsPerUnit: reqPace)) /\(config.unit.shortLabel)**")
                        }
                        .font(.subheadline)
                        .foregroundStyle(config.persona.accentColor)
                        .padding(.top, 4)
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                
                // Coaching Persona Selector
                VStack(alignment: .leading, spacing: 12) {
                    Text("COACHING PERSONA")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    
                    HStack(spacing: 12) {
                        ForEach(CoachPersona.allCases) { persona in
                            let isSelected = config.persona == persona
                            Button {
                                config.persona = persona
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Image(systemName: persona == .encouraging ? "heart.fill" : "flame.fill")
                                        .font(.title2)
                                        .foregroundStyle(persona.accentColor)
                                    Text(persona.rawValue)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(persona.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(Color(.secondarySystemBackground))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(isSelected ? persona.accentColor : Color.clear, lineWidth: 2.5)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                
                // Audio Feedback Parameters
                VStack(alignment: .leading, spacing: 14) {
                    Text("AUDIO FEEDBACK PARAMETERS")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    
                    Toggle("Time Updates", isOn: $config.feedback.enableTimeInterval)
                    if config.feedback.enableTimeInterval {
                        Picker("Every", selection: $config.feedback.timeIntervalMinutes) {
                            Text("1 min").tag(1)
                            Text("2 min").tag(2)
                            Text("5 min").tag(5)
                            Text("10 min").tag(10)
                        }
                        .pickerStyle(.segmented)
                    }
                    
                    Divider()
                    
                    Toggle("Distance Updates", isOn: $config.feedback.enableDistanceInterval)
                    if config.feedback.enableDistanceInterval {
                        Picker("Every", selection: $config.feedback.distanceIntervalUnits) {
                            Text("0.25 \(config.unit.shortLabel)").tag(0.25)
                            Text("0.5 \(config.unit.shortLabel)").tag(0.5)
                            Text("1.0 \(config.unit.shortLabel)").tag(1.0)
                        }
                        .pickerStyle(.segmented)
                    }
                    
                    Divider()
                    
                    Toggle("Target Pace Alerts", isOn: $config.feedback.enablePaceAlerts)
                    
                    Divider()
                    
                    Text("Announce Aloud:")
                        .font(.subheadline.bold())
                    
                    Toggle("Current Pace", isOn: $config.feedback.speakCurrentPace)
                    Toggle("Average Pace", isOn: $config.feedback.speakAveragePace)
                    Toggle("Distance Covered", isOn: $config.feedback.speakDistance)
                    Toggle("Elapsed Time", isOn: $config.feedback.speakElapsedTime)
                    Toggle("Remaining Goal", isOn: $config.feedback.speakRemainingGoal)
                    Toggle("Coach Motivation / Yelling", isOn: $config.feedback.speakCoachPhrases)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                
                // Start Button
                Button(action: onStartRun) {
                    Text("START RUN")
                        .font(.headline.bold())
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(config.persona.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding()
        }
    }
}

// MARK: - 2. Active Run Screen

struct ActiveRunView: View {
    @ObservedObject var tracker: RunTrackerManager
    let config: RunConfiguration
    let onFinish: () -> Void
    
    var body: some View {
        ZStack {
            config.persona.backgroundColor.ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Dynamic Coach Banner
                VStack(spacing: 6) {
                    Text(config.persona.rawValue.uppercased())
                        .font(.caption.bold())
                        .foregroundStyle(config.persona.accentColor)
                    
                    Text(tracker.liveBannerText)
                        .font(config.persona == .yelling ? .title3.weight(.black) : .headline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(config.persona.accentColor.opacity(0.18))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(config.persona.accentColor, lineWidth: 1.5)
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))
                
                // Primary Distance & Time
                VStack(spacing: 4) {
                    Text(String(format: "%.2f", tracker.distanceInSelectedUnits))
                        .font(.system(size: 72, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text(config.unit.rawValue.uppercased())
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                }
                
                // Metrics Grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    MetricBox(
                        title: "CURRENT PACE",
                        value: PaceFormatter.formatPace(secondsPerUnit: tracker.currentPaceSecondsPerUnit),
                        subtitle: "/\(config.unit.shortLabel)",
                        accent: config.persona.accentColor
                    )
                    MetricBox(
                        title: "AVERAGE PACE",
                        value: PaceFormatter.formatPace(secondsPerUnit: tracker.averagePaceSecondsPerUnit),
                        subtitle: "/\(config.unit.shortLabel)",
                        accent: config.persona.accentColor
                    )
                    MetricBox(
                        title: "ELAPSED TIME",
                        value: PaceFormatter.formatDuration(seconds: tracker.elapsedSeconds),
                        subtitle: "hr:min:sec",
                        accent: config.persona.accentColor
                    )
                    MetricBox(
                        title: "GOAL STATUS",
                        value: tracker.remainingGoalSummary,
                        subtitle: statusLabel,
                        accent: tracker.isBehindTargetPace == true ? .red : config.persona.accentColor
                    )
                }
                
                // Progress Bar (if goal set)
                if config.goalType != .open {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: tracker.goalProgressFraction)
                            .tint(config.persona.accentColor)
                        Text("\(Int(tracker.goalProgressFraction * 100))% of \(config.goalType.rawValue) Goal")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer()
                
                // Test Audio Ducking Button
                Button {
                    tracker.triggerManualTestCue()
                } label: {
                    Label("Test Voice Cue Over Music", systemImage: "speaker.wave.2.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                // Pause / Resume & End Controls
                HStack(spacing: 14) {
                    Button {
                        if tracker.isPaused {
                            tracker.resumeRun()
                        } else {
                            tracker.pauseRun()
                        }
                    } label: {
                        Text(tracker.isPaused ? "RESUME" : "PAUSE")
                            .font(.headline.bold())
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                            .background(config.persona.accentColor)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    
                    Button(action: onFinish) {
                        Text("END RUN")
                            .font(.headline.bold())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                            .background(Color.red.opacity(0.85))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
            .padding()
        }
    }
    
    private var statusLabel: String {
        guard let behind = tracker.isBehindTargetPace else { return config.goalType.rawValue }
        return behind ? "Behind Target Pace" : "Ahead of Target Pace"
    }
}

struct MetricBox: View {
    let title: String
    let value: String
    let subtitle: String
    let accent: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - 3. Post-Run Summary Sheet

struct RunSummaryView: View {
    @ObservedObject var tracker: RunTrackerManager
    let config: RunConfiguration
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 24) {
            Text("Run Summary")
                .font(.largeTitle.bold())
                .padding(.top)
            
            VStack(spacing: 16) {
                SummaryRow(label: "Total Distance", value: String(format: "%.2f %@", tracker.distanceInSelectedUnits, config.unit.shortLabel))
                SummaryRow(label: "Total Time", value: PaceFormatter.formatDuration(seconds: tracker.elapsedSeconds))
                SummaryRow(label: "Average Pace", value: "\(PaceFormatter.formatPace(secondsPerUnit: tracker.averagePaceSecondsPerUnit)) /\(config.unit.shortLabel)")
                SummaryRow(label: "Coach Style", value: config.persona.rawValue)
            }
            .padding()
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            
            Spacer()
            
            Button {
                dismiss()
            } label: {
                Text("DONE")
                    .font(.headline.bold())
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(config.persona.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding()
    }
}

struct SummaryRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.headline)
        }
    }
}
