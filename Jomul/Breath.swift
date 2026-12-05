import AVFoundation
import UIKit

/// 입김: 마이크에 후 불면 그 세기를 0…1로 알려 준다(비눗방울·생일 케이크).
///
/// 소리는 녹음하지도, 저장하지도, 어디로 보내지도 않는다. 마이크에서 들어온 버퍼로는 그 자리에서
/// 낮은 소리(140Hz 아래)의 크기 하나만 셈하고 버퍼는 곧바로 버린다. 밖으로 나가는 것은 `level` 숫자 하나뿐이다.
///
/// 쓰는 법: 입김을 받는 놀이는 만들어질 때 `begin()`, 사라질 때 `end()`를 부르고, 프레임마다 `level`을 읽는다.
/// 놀이 화면이 닫혀도 놀이 모델은 다음 놀이를 열 때까지 살아 있으므로(`PlayBox`), `level`을 읽는 일이
/// 1.2초 넘게 끊기면 닫힌 것으로 보고 마이크를 끄고 오디오 세션을 원래대로(.playback) 돌려놓는다. 다시 읽으면 다시 켠다.
///
/// 마이크 허락은 입김 놀이를 처음 열었을 때만 묻는다. 허락하지 않았거나 마이크가 없으면 아무 일도 하지 않고
/// `level`은 늘 0이다(오디오 세션도 건드리지 않는다). 손으로 하는 놀이는 그대로다.
///
/// 장난감 소리(Synth)를 건드리지 않으려고 마이크는 따로 둔 작은 AVAudioEngine의 입력 탭으로만 듣는다.
/// Synth의 엔진에 입력을 물리면 그 엔진의 입출력 장치가 통째로 바뀌어 소리가 끊길 수 있고,
/// AVAudioRecorder의 미터는 전체 크기만 알려 줘서 우리 스피커 소리와 입김(낮게 웅웅대는 바람 소리)을 가르지 못한다.
final class Breath: @unchecked Sendable {
    static let shared = Breath()

    /// (확인용) JOMUL_BREATH=0.0…1.0: 입김 세기를 이 값으로 고정한다. 마이크도 허락 창도 쓰지 않는다.
    static let forced: Double? = (ProcessInfo.processInfo.environment["JOMUL_BREATH"]).flatMap { Double($0) }.map { clamp($0, 0, 1) }

    // MARK: 손볼 값(진짜 기기에서 맞춰야 한다)
    /// 측정 모드(.measurement)는 입력을 덜 다듬지만 스피커 소리가 작아지는 기기가 있어 기본 모드를 쓴다
    private static let mode: AVAudioSession.Mode = .default
    private static let cutoff = 140.0                     // 이 아래 소리만 입김으로 친다(전화기 스피커는 이 아래를 거의 못 낸다)
    private static let floorRange = (-56.0, -18.0)        // 주변 소음 바닥(dBFS)이 움직일 수 있는 범위
    private static let onAbove = 12.0, offAbove = 7.0     // 바닥보다 이만큼(dB) 크면 입김 시작, 이 아래로 내려가면 끝
    private static let span = 27.0                        // 끝나는 높이에서 이만큼(dB) 더 크면 세기 1
    private static let onHold = 0.1, offHold = 0.12       // 이만큼(초) 이어져야 시작·끝으로 친다(톡 치는 소리·진동 거르기)

    // 메인 스레드에서만 만지는 것
    private var users = 0, parked = false, appActive = true, micWanted = false, listening = false
    private var lastPull = 0.0, watchdog: Timer?

    // 오디오 줄(q)에서만 만지는 것
    private let q = DispatchQueue(label: "jomul.breath", qos: .userInitiated)
    private var engine: AVAudioEngine?
    private var switched = false, asked = false, restarts = 0
    private var changeToken: NSObjectProtocol?

    // 탭(오디오 스레드)에서만 만지는 것
    private struct Biquad {
        var b0 = 0.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0, z1 = 0.0, z2 = 0.0
        init(lowpass fc: Double, q: Double, sr: Double) {
            let w0 = TAU * fc / sr, cs = cos(w0), alpha = sin(w0) / (2 * q), a0 = 1 + alpha
            b0 = (1 - cs) / 2 / a0; b1 = (1 - cs) / a0; b2 = b0; a1 = -2 * cs / a0; a2 = (1 - alpha) / a0
        }
        mutating func run(_ x: Double) -> Double {
            let y = b0 * x + z1
            z1 = b1 * x - a1 * y + z2; z2 = b2 * x - a2 * y
            return y
        }
    }
    private var lp1 = Biquad(lowpass: 140, q: 0.5412, sr: 48000), lp2 = Biquad(lowpass: 140, q: 1.3066, sr: 48000)
    private var dcX = 0.0, dcY = 0.0, dcK = 0.996
    private var sr = 48000.0, block = 480, fill = 0, sum = 0.0
    private var floorDb = -50.0, on = false, held = 0.0, quiet = 0.0, smooth = 0.0

    // 자물쇠로 지키는 것(탭 ↔ 메인)
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    private var out = 0.0, hushUntil = 0.0

    private init() {
        lock = .allocate(capacity: 1); lock.initialize(to: os_unfair_lock())
        guard Self.forced == nil else { return }
        let nc = NotificationCenter.default
        nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in self?.appActive = false; self?.apply() }
        nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in self?.appActive = true; self?.retry() }
        nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self?.retry() }
        }
    }

    // MARK: 놀이가 부르는 것(메인 스레드)

    /// 지금 입김 세기(0…1, 부드럽게 다듬은 값). 프레임마다 읽는다. 읽는 동안에만 마이크가 켜져 있다.
    var level: Double {
        if let f = Self.forced { return f }
        lastPull = CACurrentMediaTime()
        if parked { parked = false; apply() }
        os_unfair_lock_lock(lock); let v = out; os_unfair_lock_unlock(lock)
        return v
    }

    /// 입김을 받는 놀이가 열렸다. 처음이면 여기서 마이크 허락을 묻는다.
    func begin() {
        guard Self.forced == nil else { return }
        users += 1; parked = false; lastPull = CACurrentMediaTime()
        q.async { self.restarts = 0 }
        if watchdog == nil {
            let t = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
                guard let self, !self.parked, CACurrentMediaTime() - self.lastPull > 1.2 else { return }
                self.parked = true; self.apply()                          // 놀이 화면이 닫혔다
            }
            RunLoop.main.add(t, forMode: .common)
            watchdog = t
        }
        // 놀이가 밀려 들어오는 동안(여는 소리가 나는 동안)은 세션을 바꾸지 않는다
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.apply() }
    }

    /// 입김을 받는 놀이가 사라졌다
    func end() {
        guard Self.forced == nil else { return }
        users = max(0, users - 1)
        if users == 0 { watchdog?.invalidate(); watchdog = nil }
        apply()
    }

    /// 우리 스피커로 낮고 큰 소리가 날 참이다: 그동안은 입김이 시작된 것으로 치지 않는다(Synth가 부른다)
    func hush(_ seconds: Double) {
        guard listening else { return }
        let until = CACurrentMediaTime() + seconds
        os_unfair_lock_lock(lock); if until > hushUntil { hushUntil = until }; os_unfair_lock_unlock(lock)
    }

    // MARK: 켜고 끄기

    private func apply() {
        let want = users > 0 && !parked && appActive
        guard want != micWanted else { return }
        micWanted = want; listening = want
        q.async { if want { self.startMic() } else { self.stopMic() } }
    }
    /// 켜져 있어야 하는데 꺼졌을 수 있을 때(허락을 막 받았을 때, 전화가 끝났을 때, 경로가 바뀌었을 때) 다시 맞춘다
    private func retry() {
        if micWanted { micWanted = false }
        apply()
    }

    private func startMic() {
        if let e = engine { if e.isRunning { return }; dropEngine() }
        switch AVAudioApplication.shared.recordPermission {
        case .granted: break
        case .undetermined:
            guard !asked else { return }
            asked = true
            AVAudioApplication.requestRecordPermission { [weak self] ok in
                guard ok else { return }
                DispatchQueue.main.async { self?.retry() }
            }
            return
        default: return                                                   // 허락하지 않았다: 아무것도 바꾸지 않는다
        }
        let session = AVAudioSession.sharedInstance()
        do {
            // 소리는 그대로 스피커로 크게 나고(받는 쪽 스피커로 가지 않게), 무음 스위치와도 상관없다.
            // 통화용 소리 처리(.voiceChat 등)는 우리 소리를 줄이고 걸러서 쓰지 않는다. 블루투스 이어폰은 좋은 음질(A2DP)로만.
            try session.setCategory(.playAndRecord, mode: Self.mode, options: [.defaultToSpeaker, .mixWithOthers, .allowBluetoothA2DP])
            switched = true
            try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)   // 마이크가 켜져 있어도 톡 치는 진동은 그대로
            try session.setActive(true)
        } catch { restore(); return }
        let e = AVAudioEngine(), input = e.inputNode, fmt = input.outputFormat(forBus: 0)
        guard fmt.sampleRate > 8000, fmt.channelCount > 0 else { restore(); return }   // 마이크가 없다
        prepare(fmt.sampleRate)
        // 버퍼는 크기만 재고 버린다: 어디에도 담아 두지 않는다
        input.installTap(onBus: 0, bufferSize: 1024, format: fmt) { [weak self] buf, _ in self?.hear(buf) }
        e.prepare()
        do { try e.start() } catch { input.removeTap(onBus: 0); restore(); return }
        engine = e
        changeToken = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: e, queue: nil) { [weak self, weak e] _ in
            guard let self else { return }
            self.q.async {                                                // 경로가 바뀌어 입력 엔진이 멈췄다: 새로 만든다(몇 번만)
                guard let e, self.engine === e else { return }
                self.dropEngine()
                self.restarts += 1
                guard self.restarts <= 6 else { self.restore(); return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.retry() }
            }
        }
        kickSynth()
    }

    private func stopMic() {
        dropEngine()
        restore()
    }
    private func dropEngine() {
        if let t = changeToken { NotificationCenter.default.removeObserver(t); changeToken = nil }
        if let e = engine { e.inputNode.removeTap(onBus: 0); e.stop() }
        engine = nil
        os_unfair_lock_lock(lock); out = 0; os_unfair_lock_unlock(lock)
    }
    /// 오디오 세션을 Synth가 맞춰 둔 대로 돌려놓는다
    private func restore() {
        guard switched else { return }
        switched = false
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        kickSynth()
    }
    /// 세션이 바뀌면 장난감 소리 엔진이 멈출 수 있다. 한 번 껐다 켜고, 그 뒤로도 꺼져 있으면 깨운다.
    private func kickSynth() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { Synth.shared.restart() }
        for d in [0.5, 1.5] { DispatchQueue.main.asyncAfter(deadline: .now() + d) { Synth.shared.start() } }
    }

    // MARK: 듣기(오디오 스레드)

    private func prepare(_ rate: Double) {
        sr = rate; block = max(64, Int(rate * 0.01)); fill = 0; sum = 0
        lp1 = Biquad(lowpass: Self.cutoff, q: 0.5412, sr: rate); lp2 = Biquad(lowpass: Self.cutoff, q: 1.3066, sr: rate)   // 4차 버터워스
        dcX = 0; dcY = 0; dcK = 1 - TAU * 25 / rate
        floorDb = -50; on = false; held = 0; quiet = 0; smooth = 0
    }

    private func hear(_ buf: AVAudioPCMBuffer) {
        guard let ch = buf.floatChannelData?[0] else { return }
        let n = Int(buf.frameLength), now = CACurrentMediaTime()
        os_unfair_lock_lock(lock); let hushed = now < hushUntil; os_unfair_lock_unlock(lock)
        var i = 0
        while i < n {                                                     // 버퍼가 길게(0.1초) 와도 0.01초씩 끊어 센다
            let m = min(block - fill, n - i)
            for s in i..<(i + m) {
                let x = Double(ch[s]), hp = x - dcX + dcK * dcY           // 아주 낮은 흔들림(직류)은 뺀다
                dcX = x; dcY = hp
                let y = lp2.run(lp1.run(hp))
                sum += y * y
            }
            fill += m; i += m
            if fill >= block { step(sum / Double(block), Double(block) / sr, hushed); fill = 0; sum = 0 }
        }
        os_unfair_lock_lock(lock); out = smooth; os_unfair_lock_unlock(lock)
    }

    /// 0.01초어치 낮은 소리 크기(ms)로 입김 상태를 한 걸음 옮긴다
    private func step(_ ms: Double, _ dt: Double, _ hushed: Bool) {
        let db = ms.isFinite ? 10 * log10(ms + 1e-12) : -120
        if on {
            floorDb += 1.2 * dt                                           // 계속 나는 소음(청소기 등)이면 바닥이 따라 올라가 풀린다
            if db < floorDb + Self.offAbove { quiet += dt; if quiet > Self.offHold { on = false; held = 0 } } else { quiet = 0 }
        } else if !hushed {
            floorDb += (db - floorDb) * (db < floorDb ? min(1, dt * 4) : min(1, dt * 0.15))
            if db > floorDb + Self.onAbove { held += dt; if held >= Self.onHold { on = true; quiet = 0 } } else { held = 0 }
        } else { held = 0 }
        floorDb = clamp(floorDb, Self.floorRange.0, Self.floorRange.1)
        let raw = on ? clamp((db - floorDb - Self.offAbove) / Self.span, 0.04, 1) : 0
        smooth += (raw - smooth) * (1 - exp(-dt / (raw > smooth ? 0.05 : 0.18)))
        if smooth < 0.001 { smooth = 0 }
    }
}
