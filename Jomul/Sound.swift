import AVFoundation
import UIKit

let PENTA: [Double] = [261.63, 293.66, 329.63, 392, 440, 523.25, 587.33, 659.25, 783.99, 880]
let S = Synth.shared

/// 장난감 소리는 전부 여기서 합성한다(녹음 파일 없음).
/// 사인·삼각파 + 걸러 낸 잡음에 작은 방 울림을 섞는다.
final class Synth {
    static let shared = Synth()

    enum Wave: UInt8 { case sine = 0, triangle = 1 }
    enum Filter { case lowpass, highpass, bandpass }
    struct Bus {
        var dry: Float, wet: Float
        init(_ dry: Float, _ wet: Float) { self.dry = dry; self.wet = wet }
    }

    var muted = false { didSet { gain = muted ? 0 : 0.85 } }

    /// 지금 흐르는 배경음악의 조(다장조 5음계에 곱하는 비율). 장난감 소리는 모두 다장조로 지어져 있어서,
    /// 이 비율만큼 통째로 옮기면 어느 곳에서 무엇을 눌러도 배경음악과 같은 음계의 소리가 난다. 배경음악이 쉬는 곳(악기 놀이)은 1.
    var key = 1.0
    /// 장난감이 마지막으로 소리를 낸 때. 아이가 소리를 내는 동안 배경음악은 가락을 쉬고 낮은 음만 받쳐 준다.
    private(set) var lastPlayed = 0.0
    private var backing = false
    /// 배경음악이 내는 소리(장난감 소리로 치지 않는다)
    func back(_ body: () -> Void) { backing = true; body(); backing = false }
    var sinceLastPlayed: Double { CACurrentMediaTime() - lastPlayed }

    private struct Voice {
        var kind: UInt8 = 0            // 0 사인, 1 삼각, 2 잡음
        var age = 0, endN = 0, attackN = 0, glideN = 0
        var phase: Float = 0, freq: Float = 0, glideK: Float = 1
        var peak: Float = 0, env: Float = 0, decayK: Float = 1
        var vibPhase: Float = 0, vibInc: Float = 0, vibDepth: Float = 0, vibK: Float = 1
        var dry: Float = 0, wet: Float = 0
        var b0: Float = 0, b1: Float = 0, b2: Float = 0, a1: Float = 0, a2: Float = 0, z1: Float = 0, z2: Float = 0
        var seed: UInt32 = 1
    }
    private struct Line { var buf: UnsafeMutablePointer<Float>; var len: Int; var idx = 0; var store: Float = 0 }

    private let cap = 96
    private let voices: UnsafeMutablePointer<Voice>
    private var count = 0
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    private let tmpCap = 4096
    private let dry: UnsafeMutablePointer<Float>
    private let wet: UnsafeMutablePointer<Float>
    private let lines: UnsafeMutablePointer<Line>
    private let combN = 6, lineN = 9
    private var gain: Float = 0.85
    private var sr: Double = 44100
    private var seed: UInt32 = 0x9e3779b9

    private let engine = AVAudioEngine()
    /// 오디오 세션을 켜는 일은 오래 걸릴 수 있어서 화면(메인 스레드) 밖에서 한다
    private let audioQ = DispatchQueue(label: "jomul.audio", qos: .userInitiated)
    private var source: AVAudioSourceNode?

    private init() {
        voices = .allocate(capacity: cap); voices.initialize(repeating: Voice(), count: cap)
        lock = .allocate(capacity: 1); lock.initialize(to: os_unfair_lock())
        dry = .allocate(capacity: tmpCap); dry.initialize(repeating: 0, count: tmpCap)
        wet = .allocate(capacity: tmpCap); wet.initialize(repeating: 0, count: tmpCap)
        lines = .allocate(capacity: lineN)

        // 무음 스위치가 켜져 있어도 장난감 소리가 나도록
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers])

        let hw = engine.outputNode.outputFormat(forBus: 0).sampleRate
        sr = hw > 8000 ? hw : 44100
        let tunings = [1116, 1188, 1277, 1356, 1422, 1491, 556, 441, 341]
        for i in 0..<lineN {
            let len = max(8, Int(Double(tunings[i]) * sr / 44100))
            let buf = UnsafeMutablePointer<Float>.allocate(capacity: len); buf.initialize(repeating: 0, count: len)
            (lines + i).initialize(to: Line(buf: buf, len: len))
        }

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
        start()

        let nc = NotificationCenter.default
        for name in [Notification.Name.AVAudioEngineConfigurationChange, AVAudioSession.interruptionNotification, UIApplication.didBecomeActiveNotification] {
            nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.start() }
        }
    }

    /// 꺼져 있으면 다시 켠다(전화·경로 바뀜 뒤)
    func start() {
        guard source != nil else { return }
        audioQ.async { [engine] in
            guard !engine.isRunning else { return }
            try? AVAudioSession.sharedInstance().setActive(true)
            try? engine.start()
        }
    }

    /// 오디오 세션의 종류가 바뀐 뒤(입김 놀이가 마이크를 켜고 끌 때): 돌고 있다고 나와도 멈춰 있을 수 있어 껐다가 켠다
    func restart() {
        guard source != nil else { return }
        audioQ.async { [engine] in
            if engine.isRunning { engine.stop() }
            try? AVAudioSession.sharedInstance().setActive(true)
            try? engine.start()
        }
    }

    // MARK: 소리 만들기

    private func add(_ v: Voice) {
        os_unfair_lock_lock(lock)
        if count < cap { voices[count] = v; count += 1 }
        os_unfair_lock_unlock(lock)
    }

    private func tone(_ bus: Bus, _ wave: Wave, _ f: Double, delay: Double = 0, peak: Double, decay: Double, attack: Double = 0.004,
                      glideTo: Double? = nil, glide: Double = 0, vib: (hz: Double, depth: Double, decay: Double)? = nil) {
        guard peak > 0.0002, f > 0 else { return }
        let f = f * key, glideTo = glideTo.map { $0 * key }
        if !backing { lastPlayed = CACurrentMediaTime() }
        // 낮고 큰 소리가 스피커에서 마이크로 돌아가 입김으로 잘못 들리지 않게, 그동안은 입김 듣기를 잠깐 막는다
        if peak >= 0.2, min(f, glideTo ?? f) < 260 { Breath.shared.hush(delay + attack + min(decay * 0.6, 1) + 0.06) }
        var v = Voice()
        v.kind = wave.rawValue
        v.age = -Int(delay * sr)
        v.attackN = max(1, Int(attack * sr))
        let decayN = max(1, Int(decay * sr))
        v.endN = v.attackN + decayN
        v.freq = Float(f)
        if let g = glideTo, glide > 0 { v.glideN = max(1, Int(glide * sr)); v.glideK = Float(pow(g / f, 1 / Double(v.glideN))) }
        v.peak = Float(peak); v.env = Float(peak)
        v.decayK = Float(pow(0.0001 / peak, 1 / Double(decayN)))
        if let vib {
            v.vibInc = Float(TAU * vib.hz / sr); v.vibDepth = Float(vib.depth)
            v.vibK = Float(pow(0.01 / max(vib.depth, 0.02), 1 / (vib.decay * sr)))
        }
        v.dry = bus.dry; v.wet = bus.wet * 0.5
        add(v)
    }

    private func hiss(_ bus: Bus, peak: Double, dur: Double, _ type: Filter, _ freq: Double, q: Double = 1) {
        guard peak > 0.0002 else { return }
        if !backing { lastPlayed = CACurrentMediaTime() }
        var v = Voice()
        v.kind = 2
        v.endN = max(1, Int(dur * sr))
        v.env = Float(peak)
        v.decayK = Float(pow(0.0001 / peak, 1 / Double(v.endN)))
        seed = seed &* 1664525 &+ 1013904223
        v.seed = seed | 1
        let w0 = TAU * min(freq, sr * 0.45) / sr, cs = cos(w0), sn = sin(w0)
        // 저역·고역 통과의 Q는 dB 단위(Web Audio와 같게)
        let qq = type == .bandpass ? q : pow(10, q / 20)
        let alpha = sn / (2 * max(qq, 0.05)), a0 = 1 + alpha
        var b0 = 0.0, b1 = 0.0, b2 = 0.0
        switch type {
        case .lowpass: b0 = (1 - cs) / 2; b1 = 1 - cs; b2 = b0
        case .highpass: b0 = (1 + cs) / 2; b1 = -(1 + cs); b2 = b0
        case .bandpass: b0 = alpha; b1 = 0; b2 = -alpha
        }
        v.b0 = Float(b0 / a0); v.b1 = Float(b1 / a0); v.b2 = Float(b2 / a0)
        v.a1 = Float(-2 * cs / a0); v.a2 = Float((1 - alpha) / a0)
        v.dry = bus.dry; v.wet = bus.wet * 0.5
        add(v)
    }

    // MARK: 장난감 소리

    func wood(_ f: Double, _ v: Double = 1) {
        let o = Bus(0.9, 0.35), long = clamp(1.1 * 300 / f + 0.35, 0.45, 1.4)
        tone(o, .sine, f, peak: 0.55 * v, decay: long)
        tone(o, .sine, f * 3.93, peak: 0.16 * v, decay: 0.16)
        tone(o, .sine, f * 9.6, peak: 0.05 * v, decay: 0.05)
        hiss(o, peak: 0.35 * v, dur: 0.018, .bandpass, 1900, q: 1.2)
    }
    func boing(_ f: Double, _ v: Double = 1) {
        let o = Bus(0.9, 0.2)
        tone(o, .sine, f * 2.1, peak: 0.5 * v, decay: 0.42, attack: 0.006, glideTo: f, glide: 0.1, vib: (13, f * 0.09, 0.4))
        tone(o, .triangle, f * 0.5, peak: 0.18 * v, decay: 0.12)
    }
    func squish(_ v: Double = 1) {
        let o = Bus(0.8, 0.1)
        hiss(o, peak: 0.5 * v, dur: 0.09, .lowpass, 700, q: 3)
        tone(o, .sine, 160, peak: 0.25 * v, decay: 0.08, glideTo: 90, glide: 0.08)
    }
    func click(_ hi: Bool) {
        let o = Bus(1, 0.12)
        hiss(o, peak: 0.8, dur: 0.012, .highpass, hi ? 3200 : 2200)
        tone(o, .triangle, hi ? 260 : 170, peak: 0.5, decay: 0.045, attack: 0.001, glideTo: hi ? 120 : 80, glide: 0.04)
    }
    func tick(_ p: Int = 0) {
        let o = Bus(0.9, 0.1), p = Double(p)
        hiss(o, peak: 0.5, dur: 0.008, .bandpass, 2600 + p * 180, q: 4)
        tone(o, .triangle, 900 + p * 70, peak: 0.2, decay: 0.025, attack: 0.001)
    }
    func thock() {
        let o = Bus(1, 0.15)
        tone(o, .sine, 210, peak: 0.7, decay: 0.09, attack: 0.002, glideTo: 70, glide: 0.08)
        hiss(o, peak: 0.4, dur: 0.02, .lowpass, 1200)
    }
    func pop() {
        tone(Bus(1, 0.25), .sine, 240, peak: 0.6, decay: 0.09, attack: 0.002, glideTo: 760, glide: 0.05)
    }
    func bell(_ f: Double = 1318, _ v: Double = 1) {
        let o = Bus(0.7, 0.6)
        for (m, g, d) in [(1.0, 0.4, 2.4), (2.76, 0.22, 1.5), (5.4, 0.12, 0.8), (8.93, 0.06, 0.35)] {
            tone(o, .sine, f * m, peak: g * v, decay: d, attack: 0.002)
        }
        hiss(o, peak: 0.25 * v, dur: 0.01, .highpass, 5000)
    }
    func glass(_ f: Double, _ v: Double = 1) {
        let o = Bus(0.7, 0.5)
        tone(o, .sine, f, peak: 0.3 * v, decay: 0.7, attack: 0.003)
        tone(o, .sine, f * 2.01, peak: 0.08 * v, decay: 0.3, attack: 0.003)
    }
    func drop(_ f: Double, _ v: Double = 1) {
        let o = Bus(0.6, 0.8)
        tone(o, .sine, f * 0.55, peak: 0.5 * v, decay: 0.28, attack: 0.006, glideTo: f * 1.5, glide: 0.07)
        tone(o, .sine, f * 2, delay: 0.05, peak: 0.08 * v, decay: 0.5, attack: 0.01)
        hiss(o, peak: 0.12 * v, dur: 0.03, .bandpass, 1200, q: 2)
    }

    /// 재료마다 다른 부딪히는 소리: 코르크는 툭, 나무는 통, 돌은 딱, 쇠는 땡
    func knock(_ m: Material, _ strength: Double) {
        let v = clamp(strength, 0.03, 1)
        switch m {
        case .cork:
            let o = Bus(1, 0.1)
            tone(o, .sine, 150, peak: 0.45 * v, decay: 0.07, attack: 0.002, glideTo: 80, glide: 0.06)
            hiss(o, peak: 0.25 * v, dur: 0.03, .lowpass, 600)
        case .wood:
            wood(392, v * 0.9)
        case .stone:
            let o = Bus(1, 0.15)
            hiss(o, peak: 0.7 * v, dur: 0.015, .bandpass, 2400, q: 2)
            tone(o, .triangle, 520, peak: 0.3 * v, decay: 0.04, attack: 0.001)
        case .iron:
            let o = Bus(0.8, 0.4)
            tone(o, .sine, 1174.66, peak: 0.3 * v, decay: 0.5, attack: 0.002)
            tone(o, .sine, 1174.66 * 2.7, peak: 0.12 * v, decay: 0.25, attack: 0.002)
            tone(o, .sine, 180, peak: 0.4 * v, decay: 0.06, attack: 0.002)
            hiss(o, peak: 0.3 * v, dur: 0.01, .highpass, 4000)
        }
    }
    func pluck(_ f: Double, _ v: Double) {
        let o = Bus(0.8, 0.3)
        tone(o, .triangle, f, peak: 0.45 * v, decay: 1.1, attack: 0.002)
        tone(o, .sine, f * 2, peak: 0.2 * v, decay: 0.6, attack: 0.002)
        tone(o, .sine, f * 3, peak: 0.1 * v, decay: 0.3, attack: 0.002)
        hiss(o, peak: 0.2 * v, dur: 0.012, .bandpass, 2200, q: 1.5)
    }
    func drum(_ f: Double, _ v: Double) {
        let o = Bus(1, 0.2)
        tone(o, .sine, f * 1.7, peak: 0.8 * v, decay: 0.28, attack: 0.002, glideTo: f, glide: 0.06)
        tone(o, .triangle, f * 2.3, peak: 0.15 * v, decay: 0.08, attack: 0.001)
        hiss(o, peak: 0.35 * v, dur: 0.03, .lowpass, 1800)
    }
    func cymbal(_ v: Double) {
        let o = Bus(0.6, 0.5)
        hiss(o, peak: 0.45 * v, dur: 0.5, .highpass, 5200)
        hiss(o, peak: 0.3 * v, dur: 0.15, .bandpass, 8000, q: 2)
        tone(o, .sine, 3140, peak: 0.06 * v, decay: 0.6, attack: 0.002)
        tone(o, .sine, 4370, peak: 0.05 * v, decay: 0.4, attack: 0.002)
    }
    /// 아삭 씹는 소리
    func crunch(_ v: Double) {
        let o = Bus(1, 0.1)
        hiss(o, peak: 0.6 * v, dur: 0.05, .bandpass, 1800, q: 1.2)
        hiss(o, peak: 0.3 * v, dur: 0.03, .highpass, 3500)
    }
    /// 동물 울음: 0 토끼(뀨뀨), 1 염소(메에에), 2 말(히히힝), 3 돼지(꿀꿀), 4 젖소(음매)
    func animal(_ kind: Int) {
        // 녹음한 진짜 울음이 있으면 그걸 틀고, 없으면(토끼) 합성한다
        if kind >= 1, kind <= 4, Samples.play(["goat", "horse", "pig", "cow"][kind - 1], muted: muted) { return }
        switch kind {
        case 0:
            let o = Bus(0.9, 0.2)
            for (d, f) in [(0.0, 1250.0), (0.14, 1400.0), (0.28, 1300.0)] {
                tone(o, .sine, f, delay: d, peak: 0.42, decay: 0.1, attack: 0.006, glideTo: f * 1.45, glide: 0.07)
                tone(o, .triangle, f * 0.5, delay: d, peak: 0.12, decay: 0.08, attack: 0.006, glideTo: f * 0.7, glide: 0.07)
            }
        case 1:
            // 떨리는 목소리가 길게 이어진다
            let o = Bus(0.95, 0.2)
            tone(o, .triangle, 520, peak: 0.5, decay: 0.95, attack: 0.03, glideTo: 410, glide: 0.8, vib: (11, 60, 6))
            tone(o, .sine, 1040, peak: 0.2, decay: 0.8, attack: 0.03, glideTo: 820, glide: 0.8, vib: (11, 120, 6))
            tone(o, .sine, 1560, peak: 0.1, decay: 0.6, attack: 0.03, glideTo: 1230, glide: 0.8, vib: (11, 180, 6))
            hiss(o, peak: 0.1, dur: 0.5, .bandpass, 1500, q: 2)
        case 2:
            // 높이 올랐다가 떨면서 내려오고, 끝에 푸르르
            let o = Bus(0.95, 0.25)
            tone(o, .triangle, 700, peak: 0.42, decay: 0.2, attack: 0.03, glideTo: 1500, glide: 0.14)
            tone(o, .triangle, 1500, delay: 0.14, peak: 0.5, decay: 1.0, attack: 0.02, glideTo: 480, glide: 0.85, vib: (15, 150, 5))
            tone(o, .sine, 3000, delay: 0.14, peak: 0.14, decay: 0.7, attack: 0.02, glideTo: 960, glide: 0.85, vib: (15, 300, 5))
            hiss(o, peak: 0.16, dur: 0.9, .bandpass, 1800, q: 1.2)
            for d in [1.0, 1.07, 1.14, 1.21] { tone(o, .triangle, 120, delay: d, peak: 0.3, decay: 0.05, attack: 0.004) }
        case 3:
            let o = Bus(1, 0.15)
            for (d, f) in [(0.0, 165.0), (0.2, 150.0), (0.42, 175.0)] {
                tone(o, .triangle, f, delay: d, peak: 0.55, decay: 0.13, attack: 0.01, glideTo: f * 0.68, glide: 0.1, vib: (38, 34, 2))
                tone(o, .sine, f * 2.5, delay: d, peak: 0.16, decay: 0.09, attack: 0.01, glideTo: f * 1.7, glide: 0.1, vib: (38, 60, 2))
            }
            hiss(o, peak: 0.22, dur: 0.16, .bandpass, 650, q: 2.5)
        default:
            // 낮게 시작해 길게 끄는 음매
            let o = Bus(1, 0.3)
            tone(o, .triangle, 118, peak: 0.6, decay: 1.5, attack: 0.1, glideTo: 168, glide: 0.5, vib: (5, 4, 4))
            tone(o, .sine, 236, peak: 0.34, decay: 1.4, attack: 0.1, glideTo: 336, glide: 0.5)
            tone(o, .sine, 354, peak: 0.2, decay: 1.2, attack: 0.12, glideTo: 504, glide: 0.5)
            tone(o, .triangle, 590, peak: 0.08, decay: 1.0, attack: 0.15, glideTo: 840, glide: 0.5)
        }
    }
    /// 고양이: 야옹
    func mew() {
        if Samples.play("cat", muted: muted, volume: 0.7) { return }
        let o = Bus(0.85, 0.25)
        tone(o, .triangle, 620, peak: 0.26, decay: 0.42, attack: 0.03, glideTo: 860, glide: 0.12, vib: (7, 14, 2))
        tone(o, .sine, 1240, delay: 0.02, peak: 0.07, decay: 0.3, attack: 0.03, glideTo: 1500, glide: 0.12)
    }
    func splash(_ v: Double) {
        let o = Bus(0.7, 0.6)
        hiss(o, peak: 0.5 * v, dur: 0.22, .bandpass, 900, q: 0.8)
        hiss(o, peak: 0.3 * v, dur: 0.1, .highpass, 3000)
        tone(o, .sine, 300, peak: 0.35 * v, decay: 0.15, attack: 0.004, glideTo: 700, glide: 0.09)
    }

    // MARK: 오디오 스레드

    private func render(_ frames: Int, _ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>?) {
        var done = 0
        while done < frames {
            let n = min(frames - done, tmpCap)
            for s in 0..<n { dry[s] = 0; wet[s] = 0 }
            os_unfair_lock_lock(lock)
            var i = 0
            while i < count {
                if run(voices + i, n) { i += 1 } else { count -= 1; if i < count { voices[i] = voices[count] } }
            }
            os_unfair_lock_unlock(lock)
            let g = gain
            for s in 0..<n {
                let y = tanhf((dry[s] + reverb(wet[s])) * g)
                left[done + s] = y
                right?[done + s] = y
            }
            done += n
        }
    }

    /// 한 목소리를 n 샘플만큼 더한다. 끝났으면 false.
    private func run(_ v: UnsafeMutablePointer<Voice>, _ n: Int) -> Bool {
        let fsr = Float(sr)
        if v.pointee.kind == 2 {
            for s in 0..<n {
                var x = v.pointee.seed
                x ^= x << 13; x ^= x >> 17; x ^= x << 5
                v.pointee.seed = x
                let white = Float(x) / Float(UInt32.max) * 2 - 1
                let y = v.pointee.b0 * white + v.pointee.z1
                v.pointee.z1 = v.pointee.b1 * white - v.pointee.a1 * y + v.pointee.z2
                v.pointee.z2 = v.pointee.b2 * white - v.pointee.a2 * y
                let o = y * v.pointee.env
                v.pointee.env *= v.pointee.decayK
                dry[s] += o * v.pointee.dry; wet[s] += o * v.pointee.wet
                v.pointee.age += 1
                if v.pointee.age >= v.pointee.endN { return false }
            }
            return true
        }
        let tri = v.pointee.kind == 1
        for s in 0..<n {
            let t = v.pointee.age
            if t < 0 { v.pointee.age += 1; continue }
            var env: Float
            if t < v.pointee.attackN { env = v.pointee.peak * Float(t) / Float(v.pointee.attackN) }
            else { env = v.pointee.env; v.pointee.env *= v.pointee.decayK }
            var f = v.pointee.freq
            if t < v.pointee.glideN { v.pointee.freq *= v.pointee.glideK }
            if v.pointee.vibInc > 0 {
                f += v.pointee.vibDepth * sinf(v.pointee.vibPhase)
                v.pointee.vibPhase += v.pointee.vibInc
                if v.pointee.vibDepth > 0.01 { v.pointee.vibDepth *= v.pointee.vibK }
            }
            var ph = v.pointee.phase + f / fsr
            if ph >= 1 { ph -= 1 }
            v.pointee.phase = ph
            let x: Float = tri ? (4 * abs(ph - 0.5) - 1) : sinf(ph * 2 * .pi)
            if env < 0 { env = 0 }
            let o = x * env
            dry[s] += o * v.pointee.dry; wet[s] += o * v.pointee.wet
            v.pointee.age += 1
            if v.pointee.age >= v.pointee.endN { return false }
        }
        return true
    }

    /// 작은 방 울림(빗 여섯 + 전역 통과 셋)
    private func reverb(_ input: Float) -> Float {
        let x = input * 0.05
        var out: Float = 0
        for i in 0..<combN {
            let l = lines + i
            let y = l.pointee.buf[l.pointee.idx]
            l.pointee.store = y * 0.65 + l.pointee.store * 0.35
            l.pointee.buf[l.pointee.idx] = x + l.pointee.store * 0.78
            l.pointee.idx += 1; if l.pointee.idx >= l.pointee.len { l.pointee.idx = 0 }
            out += y
        }
        for i in combN..<lineN {
            let l = lines + i
            let b = l.pointee.buf[l.pointee.idx]
            l.pointee.buf[l.pointee.idx] = out + b * 0.5
            l.pointee.idx += 1; if l.pointee.idx >= l.pointee.len { l.pointee.idx = 0 }
            out = b - out
        }
        return out
    }
}

/// 녹음한 동물 소리(Sounds/animal-*.m4a, CC0). 같은 소리가 겹쳐도 끊기지 않게 둘씩 준비해 둔다.
/// 재생기를 준비하고 트는 일은 오디오 세션을 깨울 수 있어 화면(메인 스레드) 밖의 줄에서 한다.
enum Samples {
    private static let q = DispatchQueue(label: "jomul.samples", qos: .userInitiated)
    private static var urls: [String: URL?] = [:]               // 메인 스레드에서만
    private static var players: [String: [AVAudioPlayer]] = [:] // q 에서만
    private static var turn: [String: Int] = [:]                // q 에서만

    private static func url(_ name: String) -> URL? {
        if let u = urls[name] { return u }
        let file = "animal-" + name
        let u = Bundle.main.url(forResource: file, withExtension: "m4a") ?? Bundle.main.url(forResource: file, withExtension: "m4a", subdirectory: "Sounds")
        urls[name] = u
        return u
    }

    /// 틀었으면 true(소리를 꺼 둔 때도 true: 합성음으로 넘어가지 않게)
    static func play(_ name: String, muted: Bool, volume: Float = 0.85) -> Bool {
        guard let url = url(name) else { return false }
        if muted { return true }
        Synth.shared.start()
        q.async {
            let ps = players[name] ?? (0..<2).compactMap { _ in try? AVAudioPlayer(contentsOf: url) }
            players[name] = ps
            guard !ps.isEmpty else { return }
            let i = (turn[name] ?? 0) % ps.count
            turn[name] = i + 1
            ps[i].volume = volume
            ps[i].currentTime = 0
            ps[i].play()
        }
        return true
    }
}

/// 가볍게 톡 치는 진동. 숫자가 클수록 묵직하다.
enum Haptic {
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)

    static func buzz(_ ms: Double) {
        if ms <= 5 { soft.impactOccurred() }
        else if ms <= 9 { light.impactOccurred() }
        else { medium.impactOccurred() }
    }
}
