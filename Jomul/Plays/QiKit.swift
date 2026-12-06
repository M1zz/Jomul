import SwiftUI
import AVFoundation

// 악기 마을 놀이(개구리 합창단·바이올린·탬버린과 마라카스·아코디언·오카리나)가 함께 쓰는 도구.
// 누르고 있는 동안 이어지는 소리(QiHold), 색색 음표, 금관 붓, 작은 몸짓 함수를 둔다.

enum Qi {
    /// (확인용) JOMUL_DEMO=1…: 연주 중인 모습으로 건너뛴다. 99는 여섯 놀이의 마을 그림을 크게 늘어놓는다.
    static let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0

    static func C(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }
    static func pad(_ W: Double, _ H: Double) -> Bool { min(W, H) > 700 }
    static func wide(_ W: Double, _ H: Double) -> Bool { W > H * 1.15 }
    static func ease(_ t: Double) -> Double { let x = clamp(t, 0, 1); return x * x * (3 - 2 * x) }
    /// 일이 있은 뒤 age초: 떨다가 잦아드는 흔들림(−1…1)
    static func wob(_ age: Double, speed: Double = 20, fade: Double = 6) -> Double { age >= 0 && age < 1.6 ? sin(age * speed) * exp(-age * fade) : 0 }
    /// 제멋대로이지만 늘 같은 값(0…1)
    static func rnd(_ i: Int, _ salt: Double = 0.618) -> Double { let v = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453; return v - floor(v) }

    static let gold: UInt32 = 0xe9bd3f, goldD: UInt32 = 0xc4902a, goldL: UInt32 = 0xf8de82

    /// 색색 음표 하나. (x, y)는 음표 머리, s는 머리 반지름. two면 꼬리 둘 달린 이은 음표
    static func note(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, _ c: Color, rot: Double = 0, two: Bool = false, o: Double = 1) {
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(rot)); g.opacity = o
        let st = StrokeStyle(lineWidth: s * 0.36, lineCap: .round, lineJoin: .round)
        g.fill(ellipsePath(0, 0, s, s * 0.78, -0.4), with: .color(c))
        var stem = Path(); stem.move(to: CGPoint(x: s * 0.82, y: -s * 0.2)); stem.addLine(to: CGPoint(x: s * 0.82, y: -s * 3))
        if two {
            g.fill(ellipsePath(s * 2.4, s * 0.3, s, s * 0.78, -0.4), with: .color(c))
            stem.addLine(to: CGPoint(x: s * 3.22, y: -s * 2.7)); stem.addLine(to: CGPoint(x: s * 3.22, y: s * 0.1))
            g.stroke(stem, with: .color(c), style: st)
            var bar = Path(); bar.move(to: CGPoint(x: s * 0.82, y: -s * 2.5)); bar.addLine(to: CGPoint(x: s * 3.22, y: -s * 2.2))
            g.stroke(bar, with: .color(c), style: StrokeStyle(lineWidth: s * 0.6, lineCap: .round))
        } else {
            stem.addQuadCurve(to: CGPoint(x: s * 1.9, y: -s * 1.5), control: CGPoint(x: s * 1.9, y: -s * 2.5))
            g.stroke(stem, with: .color(c), style: st)
        }
        g.fill(ellipsePath(-s * 0.3, -s * 0.25, s * 0.32, s * 0.2, -0.4), with: .color(.white.opacity(0.45)))
    }

    /// 금관 대롱: 길을 따라 굵은 금빛 줄 + 그늘 + 윤기
    static func tube(_ ctx: GraphicsContext, _ p: Path, _ w: Double, lit: Double = 0) {
        ctx.stroke(p, with: .color(C(goldD)), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
        ctx.stroke(p.offsetBy(dx: 0, dy: -w * 0.1), with: .color(C(gold)), style: StrokeStyle(lineWidth: w * 0.78, lineCap: .round, lineJoin: .round))
        ctx.stroke(p.offsetBy(dx: 0, dy: -w * 0.24), with: .color(C(goldL, 0.9)), style: StrokeStyle(lineWidth: w * 0.2, lineCap: .round, lineJoin: .round))
        if lit > 0.02 { ctx.stroke(p, with: .color(.white.opacity(0.45 * lit)), style: StrokeStyle(lineWidth: w * 0.5, lineCap: .round, lineJoin: .round)) }
    }

    /// (확인용) 마을에 놓일 그림 여섯을 크게 늘어놓는다
    static func iconSheet(_ ctx: GraphicsContext, _ W: Double, _ H: Double, _ T: Double) {
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(C(0xf1ecfb)))
        let all = QiPlays.all, cols = W > H ? 3 : 2, rows = (all.count + cols - 1) / cols, s = min(W / Double(cols), H * 0.9 / Double(rows)) * 0.92
        for (i, p) in all.enumerated() {
            var g = ctx
            g.translateBy(x: W * (Double(i % cols) + 0.5) / Double(cols) - s / 2, y: H * 0.08 + H * 0.9 * (Double(i / cols) + 0.5) / Double(rows) - s / 2)
            g.scaleBy(x: s / 100, y: s / 100)
            g.fill(ellipsePath(50, 88, 46, 10), with: .color(C(0x9a7fd0))); g.fill(ellipsePath(50, 85, 46, 9.5), with: .color(C(0xb9a6e6)))
            p.icon(g, T + Double(i) * 1.3)
        }
    }
}

/// 떠오르는 색색 음표들
struct QiNotes {
    struct Bit { var x: Double, y: Double, vx: Double, vy: Double, c: Color, s: Double, two: Bool; var t = 0.0, life = 1.5, seed = 0.0 }
    var bits: [Bit] = []
    static let colors: [UInt32] = [0xe8604a, 0xf28a3a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0, 0xef9fb8]

    mutating func add(_ x: Double, _ y: Double, vx: Double = 0, vy: Double = -70, c: Color, s: Double = 7, life: Double = 1.5) {
        bits.append(Bit(x: x, y: y, vx: vx, vy: vy, c: c, s: s, two: Int.random(in: 0..<4) == 0, life: life, seed: Double.random(in: 0...6)))
        if bits.count > 60 { bits.removeFirst(bits.count - 60) }
    }
    mutating func tick(_ dt: Double) {
        for i in bits.indices {
            bits[i].t += dt
            bits[i].vx *= exp(-1.2 * dt); bits[i].vy += (-46 - bits[i].vy) * min(1, dt * 1.6)      // 톡 튀어나와 천천히 떠오른다
            bits[i].x += (bits[i].vx + sin(bits[i].t * 4 + bits[i].seed) * 16) * dt; bits[i].y += bits[i].vy * dt
        }
        bits.removeAll { $0.t > $0.life }
    }
    func draw(_ ctx: GraphicsContext) {
        for b in bits {
            let pop = b.t < 0.18 ? 0.4 + 0.8 * sin(b.t / 0.18 * .pi / 2) - 0.2 * (b.t / 0.18) : 1.0, o = clamp((b.life - b.t) / 0.5, 0, 1)
            Qi.note(ctx, b.x, b.y, b.s * pop, b.c, rot: sin(b.t * 3 + b.seed) * 0.22, two: b.two, o: o)
        }
    }
}

/// 이어지는 소리의 결: 금관, 활(바이올린), 리드(아코디언), 피리(오카리나), 개구리 목소리
enum QiVoice: Int { case brass, bow, reed, flute, frog }

/// 누르고 있는 동안 이어지는 소리. Sound.swift의 소리는 모두 치고 잦아드는 소리라, 길게 끄는 소리만 여기서 따로 낸다.
/// 놀이는 소리가 나야 하는 동안 프레임마다 set(자리, 높이, 세기, 결)을 부른다. 부르기를 멈추면 0.25초 안에 스르르 꺼지므로
/// 손을 떼는 일을 놓쳐도(화면을 나가도) 소리가 남지 않는다. 한 자리(slot)는 한 음이고, 높이를 바꾸면 미끄러지듯 옮겨 간다.
final class QiHold {
    static let shared = QiHold()

    private struct Slot {
        var f: Float = 440, cf: Float = 440, amp: Float = 0, to: Float = 0, phase: Float = 0
        var vibPhase: Float = 0, vibInc: Float = 0, vibDepth: Float = 0, breath: Float = 0, lp: Float = 0
        var up: Float = 0.01, down: Float = 0.001, life = 0, voice = -1
        var seed: UInt32 = 0x1234567
    }
    private let cap = 16, harmN = 8
    private let slots: UnsafeMutablePointer<Slot>
    private let harm: UnsafeMutablePointer<Float>
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    private let engine = AVAudioEngine()
    private let q = DispatchQueue(label: "jomul.hold", qos: .userInitiated)
    private var source: AVAudioSourceNode?
    private var sr = 44100.0
    private var lastWake = 0.0, lastSet = 0.0

    /// 결마다: 배음 여덟의 세기, 전체 세기, 떨림(Hz, 깊이), 숨소리, 켜지는 시간, 꺼지는 시간
    private static let tones: [(h: [Float], gain: Float, vib: (Double, Double), breath: Float, up: Double, down: Double)] = [
        ([1, 0.75, 0.55, 0.4, 0.28, 0.18, 0.1, 0.06], 0.2, (5, 0.003), 0.015, 0.012, 0.06),     // 금관: 밝고 꽉 찬
        ([1, 0.5, 0.33, 0.25, 0.2, 0.16, 0.12, 0.1], 0.16, (5.5, 0.006), 0.04, 0.05, 0.11),        // 활: 톱니꼴, 천천히 올라온다
        ([1, 0.3, 0.55, 0.15, 0.3, 0.08, 0.15, 0.05], 0.13, (0, 0), 0.008, 0.03, 0.09),            // 리드: 홀수 배음이 센 풀무 소리
        ([1, 0.12, 0.05, 0, 0, 0, 0, 0], 0.5, (4.6, 0.004), 0.05, 0.035, 0.07),                    // 피리: 맑고 숨이 섞인
        ([1, 0.6, 0.2, 0.34, 0.1, 0.05, 0, 0], 0.17, (6.5, 0.011), 0.01, 0.025, 0.14),             // 개구리: 떨리는 아 소리
    ]

    private init() {
        slots = .allocate(capacity: cap); slots.initialize(repeating: Slot(), count: cap)
        harm = .allocate(capacity: cap * harmN); harm.initialize(repeating: 0, count: cap * harmN)
        lock = .allocate(capacity: 1); lock.initialize(to: os_unfair_lock())
        _ = S                                                            // 오디오 세션은 Synth가 맞춰 둔다
        let hw = engine.outputNode.outputFormat(forBus: 0).sampleRate
        sr = hw > 8000 ? hw : 44100
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2) else { return }
        let node = AVAudioSourceNode(format: fmt) { [unowned self] _, _, frames, abl -> OSStatus in
            let bufs = UnsafeMutableAudioBufferListPointer(abl)
            guard let l = bufs[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let r = bufs.count > 1 ? bufs[1].mData?.assumingMemoryBound(to: Float.self) : nil
            self.render(Int(frames), l, r)
            return noErr
        }
        source = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: fmt)
    }

    private func wake() {
        let now = CACurrentMediaTime()
        guard source != nil, now - lastWake > 0.5 else { return }
        lastWake = now
        q.async { [engine] in
            guard !engine.isRunning else { return }
            try? AVAudioSession.sharedInstance().setActive(true)
            try? engine.start()
        }
    }

    /// slot(0…15) 자리의 소리를 f Hz, 세기 v(0…1)로 이어 간다. 프레임마다 부른다.
    func set(_ slot: Int, _ f: Double, _ v: Double, _ voice: QiVoice) {
        guard slot >= 0, slot < cap, f > 20 else { return }
        if !engine.isRunning { wake() }
        lastSet = CACurrentMediaTime()
        let t = Self.tones[voice.rawValue], vol = S.muted ? 0 : clamp(v, 0, 1)
        os_unfair_lock_lock(lock)
        let p = slots + slot
        if p.pointee.voice != voice.rawValue {
            p.pointee.voice = voice.rawValue
            for k in 0..<harmN { harm[slot * harmN + k] = t.h[k] * t.gain }
            p.pointee.vibInc = Float(TAU * t.vib.0 / sr); p.pointee.vibDepth = Float(t.vib.1); p.pointee.breath = t.breath
            p.pointee.up = Float(1 - exp(-1 / (t.up * sr))); p.pointee.down = Float(1 - exp(-1 / (t.down * sr)))
        }
        if p.pointee.amp < 0.0005, p.pointee.to == 0 { p.pointee.cf = Float(f) }      // 새로 시작하는 음은 미끄러지지 않는다
        p.pointee.f = Float(f); p.pointee.to = Float(vol); p.pointee.life = Int(0.25 * sr)
        os_unfair_lock_unlock(lock)
    }
    /// 곧바로 놓는다(스르르 꺼진다)
    func off(_ slot: Int) {
        guard slot >= 0, slot < cap else { return }
        os_unfair_lock_lock(lock); slots[slot].to = 0; slots[slot].life = 0; os_unfair_lock_unlock(lock)
    }
    /// 놀이를 나갈 때: 모두 놓고, 잠시 뒤 엔진을 쉬게 한다
    func rest() {
        for i in 0..<cap { off(i) }
        let at = lastSet
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, self.lastSet == at else { return }
            self.q.async { if self.engine.isRunning { self.engine.pause() } }
        }
    }

    private func render(_ frames: Int, _ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>?) {
        for s in 0..<frames { left[s] = 0 }
        let fsr = Float(sr), tau = Float(TAU)
        os_unfair_lock_lock(lock)
        for i in 0..<cap {
            let p = slots + i
            if p.pointee.amp < 0.00002, p.pointee.to == 0 { p.pointee.amp = 0; continue }
            var v = p.pointee
            let h = harm + i * harmN
            for s in 0..<frames {
                v.life -= 1; if v.life <= 0 { v.to = 0 }
                v.amp += (v.to - v.amp) * (v.to > v.amp ? v.up : v.down)
                v.cf += (v.f - v.cf) * 0.0025
                v.vibPhase += v.vibInc; if v.vibPhase > tau { v.vibPhase -= tau }
                v.phase += v.cf * (1 + v.vibDepth * sinf(v.vibPhase)) / fsr
                if v.phase >= 1 { v.phase -= 1 }
                var x: Float = 0
                let w = v.phase * tau
                for k in 0..<harmN where h[k] != 0 { x += h[k] * sinf(w * Float(k + 1)) }
                v.seed ^= v.seed << 13; v.seed ^= v.seed >> 17; v.seed ^= v.seed << 5
                v.lp += ((Float(v.seed) / Float(UInt32.max) * 2 - 1) - v.lp) * 0.3
                left[s] += (x + v.lp * v.breath) * v.amp
            }
            p.pointee = v
        }
        os_unfair_lock_unlock(lock)
        for s in 0..<frames { let y = tanhf(left[s] * 0.8); left[s] = y; right?[s] = y }
    }
}

/// 이 묶음의 놀이들. 마을에 넣을 때는 Plays.villages에 QiPlays.village를 더하면 된다.
enum QiPlays {
    static let all: [Play] = [.choir, .violin, .shakers, .accordion, .ocarina, .piano, .harp, .musicbox, .glasses]
    static let village = PlayVillage(name: "악기 마을", sky: (0xf9ad8a, 0xffe7ae), ground: (0x8fd6a0, 0x72c58c), decor: [.tent, .tree, .flower], fliers: [.bird, .balloon], plays: all)
}
