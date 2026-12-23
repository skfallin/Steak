import MetalKit
import SwiftUI

/// Mirrors `PanUniforms` in SteakPan.metal.
private struct PanUniforms {
    var steakRotation = matrix_identity_float3x3
    var panRotation = matrix_identity_float3x3
    var steakPosition = SIMD4<Float>.zero
    var panPosition = SIMD4<Float>.zero
    var meat = SIMD4<Float>.zero
    var effects = SIMD4<Float>.zero
    var camera = SIMD4<Float>.zero
    var canvas = SIMD4<Float>.zero
    var counts = SIMD4<Int32>.zero
    var touch = SIMD4<Float>.zero
}

private struct Spring {
    var x: Float
    var target: Float
    var velocity: Float = 0
    let stiffness: Float
    let damping: Float

    init(_ x: Float, _ stiffness: Float, _ damping: Float) {
        self.x = x
        target = x
        self.stiffness = stiffness
        self.damping = damping
    }

    mutating func step(_ dt: Float) {
        let h = dt / 4
        for _ in 0..<4 {
            velocity += (-stiffness * (x - target) - damping * velocity) * h
            x += velocity * h
        }
    }

    mutating func jump(to value: Float) {
        x = value
        target = value
        velocity = 0
    }

    var isSettled: Bool { abs(x - target) < 0.002 && abs(velocity) < 0.01 }
}

/// Moves and draws the steak. Eating more tosses it: it flips, lands on its other side and only then is it "served",
/// which is when the card updates its number. Once everything is still the view stops drawing.
@MainActor @Observable
final class SteakPanScene: NSObject {
    enum Metrics {
        /// Points per shader unit: the pan is about 2.8 units wide, plus the handle.
        static let unit: CGFloat = 72
        /// Room above the card, where the steak flies.
        static let headroom: CGFloat = 160
        /// Pan center below the card's top edge; horizontally it is the card's own center.
        static let centerTop: CGFloat = 52
        /// Bottom of the canvas, from the card's top edge.
        static let depth: CGFloat = 156
        /// Points the canvas extends past each side of the card.
        static let bleed: CGFloat = 20
    }

    /// Calories shown on the card: they follow the landing, not the tap that added the food.
    private(set) var served: Double = 0
    /// What the current toss adds, while its label is on screen.
    private(set) var adding: Double?
    /// What the steak is saying, while its bubble is on screen.
    private(set) var line: String?
    private(set) var isShouting = false
    /// Hand tosses in a row, once there are enough to count.
    private(set) var combo: Int?
    /// Where a finger just touched the hot metal, from the pan's center.
    private(set) var burn: Burn?
    /// The latest thing a finger should feel.
    private(set) var feel: Feel?

    struct Burn: Equatable { let id: Int, point: CGPoint }
    struct Feel: Equatable {
        enum Kind { case grab, launch, landing, title, burn }
        let id: Int, kind: Kind
    }

    @ObservationIgnored weak var view: MTKView? { didSet { wake() } }
    @ObservationIgnored var isVisible = false { didSet { if isVisible != oldValue { visibilityChanged() } } }
    /// Reduce Motion or Low Power Mode: the pan is a still picture, drawn once per change.
    @ObservationIgnored private var isStill = false
    @ObservationIgnored private(set) var hasValue = false
    @ObservationIgnored private var goal: Double = 0
    @ObservationIgnored private var wanted: Double = 0

    private struct Flight {
        var elapsed: Float = 0
        let duration: Float
        let height: Float
        let halfTurns: Int
        let startAngle: Float
        /// Thrown by hand from here: it only plays, no calories are served.
        var origin: SIMD3<Float>?
    }
    private struct Drop { var position: SIMD2<Float>, velocity: SIMD2<Float>, radius: Float, age: Float = 0 }

    @ObservationIgnored private var panLift = Spring(0, 260, 15)
    @ObservationIgnored private var panTilt = Spring(0, 240, 14)
    @ObservationIgnored private var bend = Spring(0, 190, 9)
    @ObservationIgnored private var squash = Spring(1, 330, 13)
    @ObservationIgnored private var yaw = Spring(0, 70, 10)
    @ObservationIgnored private var pitch = Spring(0, 70, 10)
    @ObservationIgnored private var fire = Spring(0, 14, 5)
    @ObservationIgnored private var steam = Spring(0, 20, 9)
    @ObservationIgnored private var topCooking = Spring(0, 60, 15)
    @ObservationIgnored private var bottomCooking = Spring(0, 60, 15)
    @ObservationIgnored private var angle: Float = 0
    @ObservationIgnored private var flight: Flight?
    @ObservationIgnored private var delay: Float = 0
    @ObservationIgnored private var windup: Float = 0
    @ObservationIgnored private var tossing: Double = 0
    @ObservationIgnored private var drops: [Drop] = []
    @ObservationIgnored private var isDragging = false
    /// Where the pan was when grabbed, maybe still swinging back: the drag continues from there.
    @ObservationIgnored private var grabbed = SIMD2<Float>.zero

    /// The pan's offset while a finger holds the handle, in units, and the way back.
    @ObservationIgnored private var handX = Spring(0, 260, 17)
    @ObservationIgnored private var handY = Spring(0, 260, 17)
    /// The steak slides behind the pan.
    @ObservationIgnored private var slosh = Spring(0, 120, 8)
    /// Finger on the handle, in points with y up, and where the pan was when grabbed.
    @ObservationIgnored private var finger: SIMD2<Float>?
    @ObservationIgnored private var held = SIMD2<Float>.zero
    @ObservationIgnored private var flick = PanFlick()
    @ObservationIgnored private var streak = PanStreak() { didSet { if combo != streak.shown { combo = streak.shown } } }
    /// Red-hot spot under the finger: x, y and heat, which cools down.
    @ObservationIgnored private var hotSpot = SIMD3<Float>.zero

    @ObservationIgnored private var act: PanAct?
    @ObservationIgnored private var actTime: Float = 0
    /// Falls to zero when something interrupts the act, so the pan eases out of it.
    @ObservationIgnored private var actWeight: Float = 0
    @ObservationIgnored private var isActCancelled = false
    /// This visit the pan sizzles and its acts are heard. On the others only what the user does makes a sound.
    @ObservationIgnored private var isSizzling = false
    /// Seconds until the pan greets who came back.
    @ObservationIgnored private var greeting: Float = 0
    // Shared by every day's pan: browsing days must not repeat the same act or line.
    private static var acts: [PanAct] = []
    private static var lastLine: String?

    /// Seconds of idle sway left; the clock slows to a halt with it, so the last frame never jumps.
    @ObservationIgnored private var liveliness: Float = 0
    @ObservationIgnored private var time: Float = 0
    @ObservationIgnored private var lastFrame: CFTimeInterval = 0

    // MARK: Input

    /// Only more food tosses the steak: a first value, less food or another goal just show up.
    func set(consumed: Double, goal: Double, isStill: Bool) {
        // The view calls this again when it comes back on screen: that must not cancel a waiting toss.
        guard !hasValue || consumed != wanted || goal != self.goal || isStill != self.isStill else { return }
        let isMoreFood = hasValue && goal == self.goal && consumed > wanted
        hasValue = true
        self.goal = goal
        self.isStill = isStill
        wanted = consumed
        if isMoreFood, !isStill {
            startTossIfNeeded()
        } else {
            settle()
        }
        wake()
    }

    /// `point` is in points from the pan's center, y down.
    func touch(at point: CGPoint) -> PanTouch? {
        let camera = camera
        return PanTouch(at: SIMD2(Float(point.x), -Float(point.y)) / Float(Metrics.unit), yaw: camera.x, pitch: camera.y)
    }

    func tap(at point: CGPoint) {
        guard flight == nil, windup <= 0, delay <= 0 else { return }
        switch touch(at: point) {
        case .steak:
            speak()
            hop()
        case .metal:
            scald(at: point)
        case .handle, nil:
            break
        }
    }

    private func hop() {
        guard !isStill else { return }
        cancelAct()
        flight = Flight(duration: 0.34, height: 0.3, halfTurns: 0, startAngle: angle)
        panLift.velocity = 1.6
        panTilt.velocity = 1.2
        bend.velocity = -2
        splash(3, power: 0.5)
        wake()
    }

    /// The metal burns: it glows and spits under the finger, and the pan jerks away from it.
    private func scald(at point: CGPoint) {
        burn = Burn(id: (burn?.id ?? 0) + 1, point: point)
        send(.burn)
        PanSounds.shared.play(.burn)
        speak(PanTouch.burnLines, shouting: true)
        hotSpot = SIMD3(Float(point.x), -Float(point.y), 0) / Float(Metrics.unit)
        hotSpot.z = 1
        if !isStill {
            hop()
            handX.velocity = point.x > 0 ? -2.6 : 2.6
            fire.velocity = 5
            splash(7, power: 0.8, from: SIMD2(Float(point.x), -Float(point.y)))
        }
        wake()
    }

    func clearBurn() { burn = nil }

    // MARK: Handle

    /// Translation in points, y down, from where the finger landed.
    func hold(_ translation: CGSize) {
        let finger = SIMD2(Float(translation.width), -Float(translation.height))
        if self.finger == nil {
            cancelAct()
            if combo == nil { hush() } // a title outlives the next grab
            held = SIMD2(handX.x, handY.x)
            flick = PanFlick()
            send(.grab)
            PanSounds.shared.play(.grab)
        }
        self.finger = finger
        let before = handX.x
        let offset = PanTouch.follow(finger) / Float(Metrics.unit)
        handX.jump(to: held.x + offset.x)
        handY.jump(to: held.y + offset.y / cos(Self.pitch))
        if !isStill { slosh.velocity -= (handX.x - before) * 9 }
        trackFlick()
        wake()
    }

    func letGo() {
        guard finger != nil else { return }
        if let speed = flick.release() { flip(speed: speed) }
        finger = nil
        PanSounds.shared.play(.putdown)
        handX.target = 0
        handY.target = 0
        if isStill {
            handX.jump(to: 0)
            handY.jump(to: 0)
        } else {
            handY.velocity = min(max(flick.speed / Float(Metrics.unit), -8), 8)
        }
        wake()
    }

    private func trackFlick() {
        guard let finger, let speed = flick.move(to: finger.y, at: CACurrentMediaTime()) else { return }
        flip(speed: speed)
    }

    /// The harder the flick, the higher the steak. It lands on its other side.
    private func flip(speed: Float) {
        guard flight == nil, windup <= 0, delay <= 0 else { return }
        guard !isStill else { return speak(PanTouch.flipLines) }
        if combo == nil { hush() }
        let isBig = speed > PanFlick.bigSpeed
        let force = min((speed - PanFlick.minimumSpeed) / (PanFlick.bigSpeed - PanFlick.minimumSpeed), 1)
        let height = 0.85 + 0.9 * force
        flight = Flight(duration: isBig ? 0.98 : 0.6 * height.squareRoot(), height: height, halfTurns: isBig ? 3 : 1, startAngle: angle, origin: panPosition)
        bend.velocity = -5
        fire.velocity = 4
        splash(6, power: 0.7)
        send(.launch)
        PanSounds.shared.playHandToss(volume: 0.6 + 0.4 * force)
    }

    private func send(_ kind: Feel.Kind) { feel = Feel(id: (feel?.id ?? 0) + 1, kind: kind) }

    func drag(_ translation: CGSize) {
        if !isDragging { grabbed = SIMD2(yaw.x, pitch.x) }
        isDragging = true
        cancelAct()
        yaw.jump(to: min(max(grabbed.x - Float(translation.width) * 0.008, -1), 1))
        pitch.jump(to: min(max(grabbed.y + Float(translation.height) * 0.005, -0.3), 0.45))
        wake()
    }

    func endDrag() {
        isDragging = false
        yaw.target = 0
        pitch.target = 0
        if isStill {
            yaw.jump(to: 0)
            pitch.jump(to: 0)
        }
        wake()
    }

    // MARK: Motion

    private var progress: Double { Doneness.progress(consumed: served, goal: goal) }
    private var isFaceAUp: Bool { Int((angle / .pi).rounded()).isMultiple(of: 2) }

    private func wake() {
        liveliness = isStill ? 0 : 12
        guard isVisible, let view, view.isPaused else { return }
        lastFrame = 0
        view.isPaused = false
    }

    private func visibilityChanged() {
        if isVisible {
            isSizzling = !isStill && PanSounds.shared.claimSizzle()
            startTossIfNeeded()
            if isStill { speak() } else if delay <= 0, flight == nil, windup <= 0 { greeting = 0.5 }
            wake()
        } else {
            view?.isPaused = true
            isSizzling = false
            PanSounds.shared.setSizzle(0)
            line = nil
            greeting = 0
            act = nil
            endStreak()
        }
    }

    // MARK: Personality

    func hush() { line = nil }

    private func speak(_ lines: [String]? = nil, shouting: Bool = false) {
        let doneness = Doneness(progress: progress)
        isShouting = shouting || doneness == .burnt
        line = (lines ?? doneness.lines).filter { $0 != Self.lastLine }.randomElement()
        Self.lastLine = line
    }

    /// Nothing new to cook: a small act, each one once before any comes back.
    private func greet() {
        speak()
        if Self.acts.isEmpty { Self.acts = PanAct.allCases.shuffled() }
        act = Self.acts.removeLast()
        actTime = 0
        actWeight = 1
        isActCancelled = false
        guard isSizzling else { return }
        switch act {
        case .slide: PanSounds.shared.play(.slide)
        case .rock: PanSounds.shared.play(.slide, volume: 0.5)
        case .flare: PanSounds.shared.play(.flare)
        default: break
        }
    }

    private func cancelAct() {
        greeting = 0
        isActCancelled = true
    }

    private var pose: PanAct.Pose { act?.pose(at: actTime) ?? PanAct.Pose() }

    private func stepAct(_ dt: Float) {
        if greeting > 0 {
            greeting -= dt
            if greeting <= 0 { greet() }
        }
        guard let act else { return }
        let before = actTime
        actTime += dt / act.duration
        if isActCancelled { actWeight -= dt / 0.18 }
        if act == .sizzle, !isActCancelled, Int(before * 5) != Int(actTime * 5) { splash(2, power: 0.6) }
        fire.target = act == .flare && !isActCancelled && actTime < 0.65 ? 0.9 : 0
        if actTime >= 1 || actWeight <= 0 {
            self.act = nil
            fire.target = 0
            if act == .peek, !isActCancelled {
                squash.velocity = -1.2
                if isSizzling { PanSounds.shared.play(.hop, volume: 0.6) }
            }
        }
    }

    /// Food is usually added from another tab: the toss waits until the card is back on screen.
    private func startTossIfNeeded() {
        guard isVisible, wanted > served, flight == nil, windup <= 0, delay <= 0 else { return }
        cancelAct()
        delay = 0.35 // lets a closing sheet or a tab switch get out of the way
    }

    private func windUp() {
        line = nil
        endStreak()
        tossing = wanted
        adding = wanted - served
        windup = 0.17
        panTilt.target = -0.10
        panLift.target = -0.13
    }

    private func launch() {
        let turns = tossing - served >= 800 ? 3 : 1
        flight = Flight(duration: turns > 1 ? 0.98 : 0.76, height: turns > 1 ? 1.75 : 1.65, halfTurns: turns, startAngle: angle)
        panTilt.target = 0
        panLift.target = 0
        panLift.velocity = 3.4
        panTilt.velocity = 4.2
        bend.velocity = -5
        fire.velocity = 5
        splash(6, power: 0.7)
        PanSounds.shared.play(.toss)
        // The hidden side was on the heat: it is already cooked when it comes up.
        let level = Float(Doneness.cooking(progress: Doneness.progress(consumed: tossing, goal: goal)))
        if isFaceAUp { bottomCooking.jump(to: level) } else { topCooking.jump(to: level) }
    }

    private func land(_ flight: Flight) {
        self.flight = nil
        let isToss = flight.halfTurns > 0
        squash.velocity = isToss ? -5.5 : -2
        bend.velocity = isToss ? 6 : 2.5
        panLift.velocity = isToss ? -2.6 : -0.8
        if flight.origin != nil { PanSounds.shared.playHandLanding() } else { PanSounds.shared.play(isToss ? .landing : .hop) }
        guard isToss else { return startTossIfNeeded() }
        panTilt.velocity = -1.6
        fire.velocity = 7
        splash(flight.halfTurns > 1 ? 18 : 12, power: 1)
        guard flight.origin == nil else {
            landByHand(isBig: flight.halfTurns > 1)
            return startTossIfNeeded()
        }
        serve(tossing)
        if wanted > served {
            windUp()
        } else {
            adding = nil
            speak()
        }
    }

    /// Once the card is counting, the steak only speaks to give a title.
    private func landByHand(isBig: Bool) {
        streak.land()
        if streak.isHot { fire.target = 0.7 }
        guard let title = streak.title else {
            send(.landing)
            return combo == nil ? speak(isBig ? PanTouch.bigFlipLines : PanTouch.flipLines) : hush()
        }
        send(.title)
        speak([title], shouting: true)
        PanSounds.shared.play(.bell)
        splash(18, power: 1.2)
    }

    private func endStreak() {
        streak = PanStreak()
        fire.target = 0
    }

    private func serve(_ value: Double) {
        served = value
        let level = Float(Doneness.cooking(progress: progress))
        topCooking.target = level
        bottomCooking.target = level
        steam.target = 0.1 + 0.42 * Float(min(progress, 1)) + (progress > 1 ? 0.25 : 0)
    }

    /// Straight to the wanted value, cancelling any toss.
    private func settle() {
        flight = nil
        endStreak()
        windup = 0
        delay = 0
        adding = nil
        panLift.target = 0
        panTilt.target = 0
        angle = (angle / .pi).rounded() * .pi
        serve(wanted)
        if isVisible { speak() } // the old line may be about another cooking
        if isStill || !isVisible {
            topCooking.jump(to: topCooking.target)
            bottomCooking.jump(to: bottomCooking.target)
            steam.jump(to: steam.target)
        }
        if isStill {
            panLift.jump(to: 0)
            panTilt.jump(to: 0)
            bend.jump(to: 0)
            squash.jump(to: 1)
            fire.jump(to: 0)
            act = nil
            greeting = 0
            drops = []
        }
    }

    /// From all around the steak, or from one point.
    private func splash(_ count: Int, power: Float, from origin: SIMD2<Float>? = nil) {
        let scale = Float(Metrics.unit) / 84
        for _ in 0..<count where drops.count < SteakPanRenderer.maxDrops {
            let a = Float.random(in: 0...(2 * .pi))
            drops.append(Drop(
                position: origin ?? SIMD2(cos(a) * .random(in: 50...86), -sin(a) * .random(in: 24...50)) * scale,
                velocity: SIMD2(cos(a) * .random(in: 30...130), .random(in: 130...330)) * power,
                radius: .random(in: 2...4.6)
            ))
        }
    }

    private func step(_ dt: Float) {
        liveliness = max(0, liveliness - dt)
        time += dt * min(1, liveliness / 2)

        stepAct(dt)
        trackFlick() // a hand that stops sends no events
        hotSpot.z = max(0, hotSpot.z - dt / 1.1)
        if streak.count > 0, flight == nil {
            streak.wait(dt)
            if streak.count == 0 { endStreak() }
        }
        if delay > 0 {
            delay -= dt
            if delay <= 0 { windUp() }
        } else if windup > 0 {
            windup -= dt
            if windup <= 0 { launch() }
        }
        if var current = flight {
            current.elapsed += dt / current.duration
            let t = min(current.elapsed, 1)
            let eased = t * 0.86 + 0.14 * (t * t * (3 - 2 * t))
            angle = current.startAngle - Float(current.halfTurns) * .pi * eased
            flight = current
            if t >= 1 { land(current) }
        }
        bend.target = flight.map { 0.10 * ($0.elapsed - 0.35) * (1.2 - Float(min(progress, 1))) } ?? 0

        panLift.step(dt); panTilt.step(dt); bend.step(dt); squash.step(dt); yaw.step(dt); pitch.step(dt)
        handX.step(dt); handY.step(dt); slosh.step(dt)
        fire.step(dt); steam.step(dt); topCooking.step(dt); bottomCooking.step(dt)
        squash.x = min(max(squash.x, 0.62), 1.3)
        bend.x = min(max(bend.x, -0.32), 0.32)

        for i in drops.indices {
            drops[i].age += dt
            drops[i].velocity.y -= 900 * dt
            drops[i].position += drops[i].velocity * dt
        }
        drops.removeAll { $0.age >= 0.75 }
    }

    private var isMoving: Bool {
        act != nil || greeting > 0 || flight != nil || windup > 0 || delay > 0 || isDragging || finger != nil || hotSpot.z > 0 || !drops.isEmpty
            || ![handX, handY, slosh, panLift, panTilt, bend, squash, yaw, pitch, fire, steam, topCooking, bottomCooking].allSatisfy(\.isSettled)
    }

    // MARK: Drawing

    private static let pitch: Float = 0.86

    /// Yaw and pitch.
    private var camera: SIMD2<Float> {
        SIMD2(sin(time * 0.55) * 0.07 + yaw.x + pose.yaw * actWeight, Self.pitch + pitch.x)
    }

    // A raised handle lifts the pan and tilts it: together they keep the handle under the finger.
    private var panPosition: SIMD3<Float> {
        SIMD3(-panLift.x * 0.2 + pose.panSlide * actWeight + handX.x, panLift.x + handY.x * 0.6, 0)
    }
    private var tilt: Float { panTilt.x + pose.panTilt * actWeight + handY.x * 0.4 / 1.9 }

    fileprivate func uniforms(size: CGSize, scale: CGFloat) -> (PanUniforms, [SIMD4<Float>]) {
        var height: Float = 0, roll: Float = 0, drift: Float = 0
        if let flight {
            let t = min(flight.elapsed, 1)
            height = 4 * flight.height * t * (1 - t)
            roll = sin(t * .pi) * (flight.halfTurns > 0 ? 0.22 : 0.066)
            drift = 0.05 * sin(t * .pi)
        }
        let pose = pose, squash = min(max(squash.x + pose.squash * actWeight, 0.62), 1.3)
        let lift = pose.steakLift * actWeight
        let pan = panPosition, tiltAxis = simd_normalize(SIMD3<Float>(0.5, 0, 0.866))
        let panRotation = simd_float3x3(simd_quatf(angle: tilt, axis: tiltAxis))
        let slide = min(max(pose.steakSlide * actWeight + slosh.x, -0.1), 0.1)
        let rest = panRotation * SIMD3(-0.04 + slide, 0.235 * squash + sin(lift) * 0.8, 0.02)
        var steakRotation = simd_float3x3(
            simd_quatf(angle: lift, axis: SIMD3(0, 0, 1)) * simd_quatf(angle: 0.28 + pose.steakSpin * actWeight, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: roll, axis: SIMD3(0, 0, 1)) * simd_quatf(angle: angle, axis: SIMD3(1, 0, 0))
        )
        var base = pan
        var contact: Float = 1 // how much the steak leans with the pan
        if let flight {
            let t = min(flight.elapsed, 1)
            contact = max(1 - t * 5, t * 5 - 4, 0)
            // In the air it does not follow the hand, but it lands where the pan is.
            if let origin = flight.origin { base = simd_mix(origin, pan, SIMD3(repeating: t * t * (3 - 2 * t))) }
        }
        steakRotation = simd_float3x3(simd_quatf(angle: tilt * contact, axis: tiltAxis)) * steakRotation

        let flame = min(max(fire.x, 0), 1)
        let center = SIMD2(
            Float(size.width / 2),
            Float(size.height - Metrics.headroom - Metrics.centerTop)
        )
        var u = PanUniforms()
        u.steakRotation = steakRotation
        u.panRotation = panRotation
        u.steakPosition = SIMD4(base + rest + SIMD3(drift, height, 0), 0)
        u.panPosition = SIMD4(pan, 0)
        u.meat = SIMD4(topCooking.x, bottomCooking.x, cos(angle) > 0 ? bend.x : -bend.x, squash)
        u.effects = SIMD4(flame, min(max(steam.x + flame * 0.25, 0), 1), Float(min(max((progress - 1) * 9, 0), 1)), time)
        u.camera = SIMD4(camera.x, camera.y, center.x, center.y)
        u.touch = SIMD4(hotSpot, 0)
        u.canvas = SIMD4(Float(size.width), Float(size.height), Float(scale), Float(Metrics.unit))
        let circles = drops.map { drop in
            let position = center + drop.position
            return SIMD4(position.x, position.y, drop.radius * min((0.75 - drop.age) * 4, 1) * min(max(position.y / 14, 0), 1), 0)
        }
        // Smooth edges at rest, fewer samples while everything moves.
        u.counts = SIMD4(isMoving ? 2 : 4, Int32(circles.count), 0, 0)
        return (u, circles)
    }
}

extension SteakPanScene: MTKViewDelegate {
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { wake() }

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = lastFrame == 0 ? 1 / 60 : min(now - lastFrame, 1 / 20)
        lastFrame = now
        step(Float(dt))
        SteakPanRenderer.shared?.draw(self, in: view)
        view.preferredFramesPerSecond = isMoving ? 60 : 30
        if liveliness < 1.5 { isSizzling = false } // dies down with the sway
        PanSounds.shared.setSizzle(!isSizzling ? 0 : act == .sizzle ? 0.9 : 0.35)
        if !isMoving, liveliness <= 0 { view.isPaused = true }
    }
}

@MainActor
private final class SteakPanRenderer {
    static let maxDrops = 40
    /// Nil without Metal: the card keeps its number and bar, only the picture is missing.
    static let shared = SteakPanRenderer()

    let device: any MTLDevice
    private let queue: any MTLCommandQueue
    private let pipeline: any MTLRenderPipelineState

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "steakPanVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "steakPanFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else {
            assertionFailure("SteakPan.metal pipeline failed")
            return nil
        }
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
    }

    func draw(_ scene: SteakPanScene, in view: MTKView) {
        guard view.bounds.width > 0,
              let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let buffer = queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        var (uniforms, drops) = scene.uniforms(size: view.bounds.size, scale: view.drawableSize.width / view.bounds.width)
        if drops.isEmpty { drops = [.zero] }
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<PanUniforms>.stride, index: 0)
        encoder.setFragmentBytes(drops, length: MemoryLayout<SIMD4<Float>>.stride * drops.count, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }
}

/// The transparent canvas, larger than the card so the pan and the toss can leave it.
struct SteakPanCanvas: UIViewRepresentable {
    let scene: SteakPanScene

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: SteakPanRenderer.shared?.device)
        view.colorPixelFormat = .bgra8Unorm
        view.isOpaque = false
        view.backgroundColor = .clear
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.isUserInteractionEnabled = false
        view.isPaused = true
        // 2x, not the screen's 3x: the shader is costly per pixel and already antialiases itself.
        view.autoResizeDrawable = false
        view.contentScaleFactor = 2
        view.delegate = scene
        scene.view = view
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MTKView, context: Context) -> CGSize? {
        let size = proposal.replacingUnspecifiedDimensions()
        uiView.drawableSize = CGSize(width: size.width * 2, height: size.height * 2)
        return size
    }

    static func dismantleUIView(_ view: MTKView, coordinator: ()) { view.isPaused = true }
}

/// Takes the handle as soon as a finger lands on it, so the list does not scroll while the pan is held.
struct PanHoldGesture: UIGestureRecognizerRepresentable {
    let scene: SteakPanScene
    /// The pan's center in the gesture's view.
    let center: CGPoint

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator { [scene, center] point in
            let local = converter.convert(globalPoint: point)
            return scene.touch(at: CGPoint(x: local.x - center.x, y: local.y - center.y)) == .handle
        }
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let point = recognizer.location(in: nil)
        switch recognizer.state {
        case .began:
            context.coordinator.start = point
            scene.hold(.zero)
        case .changed:
            let start = context.coordinator.start
            scene.hold(CGSize(width: point.x - start.x, height: point.y - start.y))
        default:
            scene.letGo()
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var start = CGPoint.zero
        private let isOnHandle: (CGPoint) -> Bool

        init(isOnHandle: @escaping (CGPoint) -> Bool) { self.isOnHandle = isOnHandle }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            isOnHandle(touch.location(in: nil))
        }
    }
}

/// Turns the pan with a horizontal drag and leaves vertical ones to the list.
struct PanTurnGesture: UIGestureRecognizerRepresentable {
    let scene: SteakPanScene

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            let translation = recognizer.translation(in: recognizer.view)
            scene.drag(CGSize(width: translation.x, height: translation.y))
        default:
            scene.endDrag()
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}
