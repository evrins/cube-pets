import Foundation

public struct PetStats: Codable, Equatable, Sendable {
    public var mood: Double
    public var fullness: Double
    public var energy: Double

    public init(mood: Double = 82, fullness: Double = 78, energy: Double = 84) {
        self.mood = mood
        self.fullness = fullness
        self.energy = energy
    }

    public mutating func clamp() {
        mood = min(100, max(0, mood))
        fullness = min(100, max(0, fullness))
        energy = min(100, max(0, energy))
    }
}

public enum ActivityKind: Equatable, Sendable {
    case idle, walking, sleeping, happy, eating, playing, dragged, falling, grazing
}

public enum PetActivity: Equatable, Sendable {
    case idle
    /// Direction is -1 for left, +1 for right.
    case walking(direction: Int)
    case sleeping
    case happy
    case eating
    case playing
    case grazing
    case dragged
    case falling

    public var kind: ActivityKind {
        switch self {
        case .idle: return .idle
        case .walking: return .walking
        case .sleeping: return .sleeping
        case .happy: return .happy
        case .eating: return .eating
        case .playing: return .playing
        case .grazing: return .grazing
        case .dragged: return .dragged
        case .falling: return .falling
        }
    }

    public var isAirborne: Bool {
        kind == .dragged || kind == .falling
    }
}

public enum PetEvent: Equatable, Sendable {
    case left(PetActivity)
    case entered(PetActivity)
    case speak(String)
    case hearts(Int)
    case sparkles
}

/// Pure behaviour + stats state machine. The window controller owns screen
/// position and physics; this type decides what the pet wants to do.
public final class PetBrain {
    public private(set) var stats: PetStats
    public private(set) var activity: PetActivity = .idle
    /// Seconds spent in the current activity. Keeps running when walking reverses.
    public private(set) var activityTime: Double = 0

    private var stateDuration: Double
    private var random: () -> Double
    private var hungerNagCooldown: Double = 0
    private let autoSleepDuration: Double = 26
    /// Below this fullness the pet walks over to the grass and grazes on its own.
    public static let autoGrazeFullnessThreshold: Double = 30
    private let grazeDuration: Double = 4.0
    private let grazeFullnessGain: Double = 34

    public init(stats: PetStats = PetStats(),
                random: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.stats = stats
        self.random = random
        self.stateDuration = 2.5 + random() * 3.5
        self.stats.clamp()
    }

    /// Decays stats for time spent with the app closed. Never punishes hard:
    /// the pet gets rested while away, but gets a little hungry.
    public func applyOfflineTime(_ seconds: Double) {
        guard seconds > 0 else { return }
        let hours = min(seconds / 3600, 24)
        stats.fullness -= hours * 3.0
        stats.mood -= hours * 1.2
        stats.energy += hours * 7.0
        stats.clamp()
    }

    // MARK: - Per-frame update

    public func update(dt: Double) -> [PetEvent] {
        guard dt > 0 else { return [] }
        activityTime += dt
        var events: [PetEvent] = []

        decay(dt)

        switch activity {
        case .idle, .walking:
            if activityTime >= stateDuration {
                events += finishCurrentActivity()
            }
        case .happy:
            if activityTime >= stateDuration {
                events += finishCurrentActivity()
            }
        case .eating:
            if activityTime >= stateDuration {
                events += finishCurrentActivity()
            }
        case .playing:
            if activityTime >= stateDuration {
                events += finishCurrentActivity()
            }
        case .grazing:
            if activityTime >= stateDuration {
                events += finishCurrentActivity()
            }
        case .sleeping:
            // Even at full energy, allow a short cat nap before waking up.
            if (stats.energy >= 98 && activityTime >= 3.0) || activityTime >= autoSleepDuration {
                events += transition(to: .idle)
                events.append(.speak(pick(L10n.messages(.wake))))
            }
        case .dragged, .falling:
            break
        }

        // Exhaustion wins over any awake activity.
        if stats.energy <= 8, [.idle, .walking, .happy, .eating, .playing, .grazing].contains(activity.kind) {
            events += transition(to: .sleeping)
            events.append(.speak(L10n.string(.speechExhausted)))
        }

        // Strong enough to look after itself: too hungry → graze on the grass.
        if stats.fullness < Self.autoGrazeFullnessThreshold,
           stats.energy > 8,
           [.idle, .walking].contains(activity.kind) {
            events += transition(to: .grazing)
            events.append(.speak(pick(L10n.messages(.graze))))
        }

        hungerNagCooldown = max(0, hungerNagCooldown - dt)
        if hungerNagCooldown == 0,
           stats.fullness < 25,
           ![.sleeping, .eating, .grazing, .dragged, .falling].contains(activity.kind) {
            hungerNagCooldown = 36
            events.append(.speak(pick(L10n.messages(.hungry))))
        }

        stats.clamp()
        return events
    }

    private func decay(_ dt: Double) {
        switch activity.kind {
        case .sleeping:
            stats.energy += 4.0 * dt
            stats.fullness -= 0.010 * dt
            stats.mood += 0.015 * dt
        case .grazing:
            // Chewing grass fills the belly over the whole grazing session.
            stats.fullness += (grazeFullnessGain / grazeDuration) * dt
            stats.mood += 0.02 * dt
            stats.energy -= 0.02 * dt
        case .dragged, .falling:
            break
        default:
            stats.fullness -= 0.045 * dt
            stats.mood -= (stats.fullness < 10 ? 0.055 : 0.018) * dt
            stats.energy -= (activity.kind == .walking ? 0.060 : 0.035) * dt
        }
        stats.clamp()
    }

    private func finishCurrentActivity() -> [PetEvent] {
        let next = chooseNextActivity()
        var events = transition(to: next)
        if next.kind == .sleeping {
            events.append(.speak(pick(L10n.messages(.tired))))
        } else if next.kind == .idle, random() < 0.32 {
            events.append(.speak(pick(L10n.messages(.idle))))
        }
        return events
    }

    private func chooseNextActivity() -> PetActivity {
        if stats.energy < 22 { return .sleeping }
        let roll = random()
        if roll < 0.52 {
            let direction = random() < 0.5 ? -1 : 1
            return .walking(direction: direction)
        }
        return .idle
    }

    @discardableResult
    private func transition(to newActivity: PetActivity) -> [PetEvent] {
        var events: [PetEvent] = []
        let old = activity
        if old.kind != newActivity.kind {
            events.append(.left(old))
            events.append(.entered(newActivity))
        }
        activity = newActivity
        activityTime = 0
        stateDuration = duration(for: newActivity)
        return events
    }

    private func duration(for activity: PetActivity) -> Double {
        switch activity {
        case .idle:
            return 2.5 + random() * 3.5
        case .walking:
            return 2.8 + random() * 3.8
        case .happy:
            return 1.7
        case .eating:
            return 2.6
        case .playing:
            return 4.2
        case .grazing:
            return grazeDuration
        case .sleeping:
            return autoSleepDuration
        case .dragged, .falling:
            return .infinity
        }
    }

    // MARK: - Interactions

    @discardableResult
    public func pet() -> [PetEvent] {
        guard !activity.isAirborne else { return [] }
        stats.mood = min(100, stats.mood + 9)
        stats.energy = min(100, stats.energy + 1)
        var events: [PetEvent] = [.hearts(3)]

        switch activity.kind {
        case .idle, .walking, .sleeping:
            events += transition(to: .happy)
            events.append(.speak(pick(L10n.messages(.pet))))
        case .happy:
            // Repeated clicks keep the bounce going.
            activityTime = 0
            stateDuration = 1.7
            events.append(.speak(pick(L10n.messages(.pet))))
        case .eating, .playing, .grazing:
            if random() < 0.55 {
                events.append(.speak(pick(L10n.messages(.busy))))
            }
        case .dragged, .falling:
            break
        }
        return events
    }

    @discardableResult
    public func feed() -> [PetEvent] {
        guard !activity.isAirborne else { return [] }
        if stats.fullness >= 96 {
            return [.speak(pick(L10n.messages(.full)))]
        }
        stats.fullness = min(100, stats.fullness + 32)
        stats.mood = min(100, stats.mood + 5)
        var events = transition(to: .eating)
        events.append(.speak(pick(L10n.messages(.feed))))
        return events
    }

    @discardableResult
    public func play() -> [PetEvent] {
        guard !activity.isAirborne else { return [] }
        if stats.energy < 12 {
            return [.speak(pick(L10n.messages(.playTired)))]
        }
        stats.mood = min(100, stats.mood + 14)
        stats.energy = max(0, stats.energy - 7)
        stats.fullness = max(0, stats.fullness - 2)
        var events = transition(to: .playing)
        events.append(.sparkles)
        events.append(.speak(pick(L10n.messages(.play))))
        return events
    }

    @discardableResult
    public func toggleSleep() -> [PetEvent] {
        guard !activity.isAirborne else { return [] }
        if activity.kind == .sleeping {
            var events = transition(to: .idle)
            events.append(.speak(pick(L10n.messages(.wake))))
            return events
        }
        let events = transition(to: .sleeping)
        return events + [.speak(L10n.string(.speechGoodnight))]
    }

    @discardableResult
    public func beginDrag() -> [PetEvent] {
        guard activity.kind != .dragged else { return [] }
        let events = transition(to: .dragged)
        return events
    }

    @discardableResult
    public func endDrag() -> [PetEvent] {
        guard activity.kind == .dragged else { return [] }
        var events = transition(to: .falling)
        if random() < 0.6 {
            events.append(.speak(L10n.string(.speechWhoa)))
        }
        return events
    }

    @discardableResult
    public func land() -> [PetEvent] {
        guard activity.kind == .falling else { return [] }
        var events = transition(to: .idle)
        if random() < 0.45 {
            events.append(.speak(pick(L10n.messages(.land))))
        }
        return events
    }

    /// Walks off a ledge onto a lower screen; the window controller owns the
    /// drop physics and calls `land()` on touchdown.
    @discardableResult
    public func beginFall() -> [PetEvent] {
        guard activity.kind == .walking else { return [] }
        return transition(to: .falling)
    }

    public func reverseWalking() {
        guard case .walking(let direction) = activity else { return }
        activity = .walking(direction: -direction)
        // Give the pet a moment to walk back before reconsidering.
        stateDuration = max(stateDuration, activityTime + 1.2)
    }

    // MARK: - Messages

    private func pick(_ messages: [String]) -> String {
        let index = min(messages.count - 1, max(0, Int(random() * Double(messages.count))))
        return messages[index]
    }

}
