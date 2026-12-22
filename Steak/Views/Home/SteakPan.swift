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

    @ObservationIgnored weak var view: MTKView? { didSet { wake() } }
    @ObservationIgnored var isVisible = false { didSet { if isVisible != oldValue { visibilityChanged() } } }
    @ObservationIgnored private var reduceMotion = false
    @ObservationIgnored private(set) var hasValue = false
    @ObservationIgnored private var goal: Double = 0
    @ObservationIgnored private var wanted: Double = 0

    private struct Flight {
        var elapsed: Float = 0
        let duration: Float
        let height: Float
        let halfTurns: Int
        let startAngle: Float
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

    @ObservationIgnored private var act: PanAct?
    @ObservationIgnored private var actTime: Float = 0
    /// Falls to zero when something interrupts the act, so the pan eases out of it.
    @ObservationIgnored private var actWeight: Float = 0
    @ObservationIgnored private var isActCancelled = false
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
    func set(consumed: Double, goal: Double, reduceMotion: Bool) {
        // The view calls this again when it comes back on screen: that must not cancel a waiting toss.
        guard !hasValue || consumed != wanted || goal != self.goal || reduceMotion != self.reduceMotion else { return }
        let isMoreFood = hasValue && goal == self.goal && consumed > wanted
        hasValue = true
        self.goal = goal
        self.reduceMotion = reduceMotion
        wanted = consumed
        if isMoreFood, !reduceMotion {
            startTossIfNeeded()
        } else {
            settle()
        }
        wake()
    }

    func hop() {
        guard flight == nil, windup <= 0, delay <= 0 else { return }
        speak()
        guard !reduceMotion else { return }
        cancelAct()
        flight = Flight(duration: 0.34, height: 0.3, halfTurns: 0, startAngle: angle)
        panLift.velocity = 1.6
        panTilt.velocity = 1.2
        bend.velocity = -2
        splash(3, power: 0.5)
        wake()
    }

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
        if reduceMotion {
            yaw.jump(to: 0)
            pitch.jump(to: 0)
        }
        wake()
    }

    // MARK: Motion

    private var progress: Double { Doneness.progress(consumed: served, goal: goal) }
    private var isFaceAUp: Bool { Int((angle / .pi).rounded()).isMultiple(of: 2) }

    private func wake() {
        liveliness = reduceMotion ? 0 : 12
        guard isVisible, let view, view.isPaused else { return }
        lastFrame = 0
        view.isPaused = false
    }

    private func visibilityChanged() {
        if isVisible {
            startTossIfNeeded()
            if reduceMotion { speak() } else if delay <= 0, flight == nil, windup <= 0 { greeting = 0.5 }
            wake()
        } else {
            view?.isPaused = true
            line = nil
            greeting = 0
            act = nil
        }
    }

    // MARK: Personality

    func hush() { line = nil }

    private func speak() {
        line = Doneness(progress: progress).lines.filter { $0 != Self.lastLine }.randomElement()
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
            if act == .peek, !isActCancelled { squash.velocity = -1.2 }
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
        guard isToss else { return startTossIfNeeded() }
        panTilt.velocity = -1.6
        fire.velocity = 7
        splash(flight.halfTurns > 1 ? 18 : 12, power: 1)
        serve(tossing)
        if wanted > served {
            windUp()
        } else {
            adding = nil
            speak()
        }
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
        windup = 0
        delay = 0
        adding = nil
        panLift.target = 0
        panTilt.target = 0
        angle = (angle / .pi).rounded() * .pi
        serve(wanted)
        if isVisible { speak() } // the old line may be about another cooking
        if reduceMotion || !isVisible {
            topCooking.jump(to: topCooking.target)
            bottomCooking.jump(to: bottomCooking.target)
            steam.jump(to: steam.target)
        }
        if reduceMotion {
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

    private func splash(_ count: Int, power: Float) {
        let scale = Float(Metrics.unit) / 84
        for _ in 0..<count where drops.count < SteakPanRenderer.maxDrops {
            let a = Float.random(in: 0...(2 * .pi))
            drops.append(Drop(
                position: SIMD2(cos(a) * .random(in: 50...86), -sin(a) * .random(in: 24...50)) * scale,
                velocity: SIMD2(cos(a) * .random(in: 30...130), .random(in: 130...330)) * power,
                radius: .random(in: 2...4.6)
            ))
        }
    }

    private func step(_ dt: Float) {
        liveliness = max(0, liveliness - dt)
        time += dt * min(1, liveliness / 2)

        stepAct(dt)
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
        act != nil || greeting > 0 || flight != nil || windup > 0 || delay > 0 || isDragging || !drops.isEmpty
            || ![panLift, panTilt, bend, squash, yaw, pitch, fire, steam, topCooking, bottomCooking].allSatisfy(\.isSettled)
    }

    // MARK: Drawing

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
        let pan = SIMD3(-panLift.x * 0.2 + pose.panSlide * actWeight, panLift.x, 0)
        let panRotation = simd_float3x3(simd_quatf(angle: panTilt.x + pose.panTilt * actWeight, axis: simd_normalize(SIMD3(0.5, 0, 0.866))))
        let rest = panRotation * SIMD3(-0.04 + pose.steakSlide * actWeight, 0.235 * squash + sin(lift) * 0.8, 0.02)
        var steakRotation = simd_float3x3(
            simd_quatf(angle: lift, axis: SIMD3(0, 0, 1)) * simd_quatf(angle: 0.28 + pose.steakSpin * actWeight, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: roll, axis: SIMD3(0, 0, 1)) * simd_quatf(angle: angle, axis: SIMD3(1, 0, 0))
        )
        if flight == nil { steakRotation = panRotation * steakRotation }

        let flame = min(max(fire.x, 0), 1)
        let center = SIMD2(
            Float(size.width / 2),
            Float(size.height - Metrics.headroom - Metrics.centerTop)
        )
        var u = PanUniforms()
        u.steakRotation = steakRotation
        u.panRotation = panRotation
        u.steakPosition = SIMD4(pan + rest + SIMD3(drift, height, 0), 0)
        u.panPosition = SIMD4(pan, 0)
        u.meat = SIMD4(topCooking.x, bottomCooking.x, cos(angle) > 0 ? bend.x : -bend.x, squash)
        u.effects = SIMD4(flame, min(max(steam.x + flame * 0.25, 0), 1), Float(min(max((progress - 1) * 9, 0), 1)), time)
        u.camera = SIMD4(sin(time * 0.55) * 0.07 + yaw.x + pose.yaw * actWeight, 0.86 + pitch.x, center.x, center.y)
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
