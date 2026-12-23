import AVFoundation

/// The pan's sounds: real recordings, credited in Resources/Sounds/CREDITS.md.
/// Players live on one queue, because starting audio can block for longer than a frame of the pan.
final class PanSounds: @unchecked Sendable {
    enum Effect: String {
        case grab, toss, landing, hop, burn, putdown, slide, flare, bell
        case swish2, swish3, thud1, thud2, thud3
    }

    /// Hand tosses come in bursts: they alternate, so the same recording never plays twice in a row.
    private static let swishes: [Effect] = [.toss, .swish2, .swish3]
    private static let thuds: [Effect] = [.thud1, .thud2, .thud3]
    /// Seconds between two loud, sizzling landings of hand tosses. The others are a short thud.
    private static let landingInterval: TimeInterval = 30

    static let shared = PanSounds()
    static let storageKey = "panSounds"
    private static let lastSizzleKey = "panLastSizzle"

    private static var isEnabled: Bool { UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true }

    private let queue = DispatchQueue(label: "steak.pan-sounds", qos: .userInitiated)
    // Only touched on `queue`.
    private var players: [Effect: AVAudioPlayer] = [:]
    private var sizzle: AVAudioPlayer?
    private var sizzleLevel: Float = 0
    private var lastSwish: Effect?
    private var lastThud: Effect?
    private var lastLanding: ContinuousClock.Instant?

    private init() {
        // Ambient: quiet with the silent switch on, and it never stops the user's music.
        queue.async { try? AVAudioSession.sharedInstance().setCategory(.ambient) }
    }

    /// Whether the pan may make noise by itself on this visit. Saying yes starts the wait for the next one.
    func claimSizzle() -> Bool {
        let defaults = UserDefaults.standard, now = Date.now
        guard Self.isEnabled, PanSizzle.isDue(last: defaults.object(forKey: Self.lastSizzleKey) as? Date, now: now) else { return false }
        defaults.set(now, forKey: Self.lastSizzleKey)
        return true
    }

    func play(_ effect: Effect, volume: Float = 1) {
        guard Self.isEnabled else { return }
        queue.async { [self] in start(effect, volume: volume) }
    }

    func playHandToss(volume: Float) {
        guard Self.isEnabled else { return }
        queue.async { [self] in
            lastSwish = Self.swishes.filter { $0 != lastSwish }.randomElement()
            if let lastSwish { start(lastSwish, volume: volume) }
        }
    }

    func playHandLanding() {
        guard Self.isEnabled else { return }
        queue.async { [self] in
            if lastLanding.map({ $0.duration(to: .now) >= .seconds(Self.landingInterval) }) ?? true {
                lastLanding = .now
                return start(.landing, volume: 0.7)
            }
            lastThud = Self.thuds.filter { $0 != lastThud }.randomElement()
            if let lastThud { start(lastThud, volume: 1) }
        }
    }

    /// Only on `queue`.
    private func start(_ effect: Effect, volume: Float) {
        guard let player = players[effect] ?? Self.load(effect.rawValue, "m4a") else { return }
        players[effect] = player
        player.currentTime = 0
        player.volume = volume
        player.play()
    }

    /// The meat on the heat, until told otherwise. Zero fades it out and then stops it, so the audio hardware can rest.
    func setSizzle(_ level: Float) {
        queue.async { [self] in
            guard level != sizzleLevel else { return }
            sizzleLevel = level
            guard level > 0 else {
                sizzle?.setVolume(0, fadeDuration: 1)
                return queue.asyncAfter(deadline: .now() + 1.1) { [self] in
                    if sizzleLevel == 0 { sizzle?.stop() }
                }
            }
            guard let player = sizzle ?? Self.load("sizzle", "caf") else { return }
            sizzle = player
            if !player.isPlaying {
                player.numberOfLoops = -1
                player.volume = 0
                player.play()
            }
            player.setVolume(level, fadeDuration: 0.5)
        }
    }

    private static func load(_ name: String, _ type: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: type), let player = try? AVAudioPlayer(contentsOf: url) else {
            assertionFailure("\(name).\(type) is missing or unreadable")
            return nil
        }
        return player
    }
}
