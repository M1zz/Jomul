import SwiftUI

/// 합주 — 음악회 악기를 연주하는 동안 나머지 악기 셋이 곡을 함께 연주한다.
/// 내가 잡은 악기 자리는 비워 두므로, 나는 그 자리를 맡은 연주자가 된다.
/// 곡은 모두 이 앱을 위해 지은 짧은 돌림 가락(네 마디)이고, 악기 음이 5음계라 어디를 쳐도 어울린다.
final class Band: ObservableObject {
    static let shared = Band()
    static let parts: [Toy] = [.wood, .guitar, .drum, .bells]

    @Published private(set) var on = false
    @Published private(set) var step = -1                 // 지금 박(8분음표). 음수는 하나-둘-셋-넷 세는 중
    @Published private(set) var lit: Set<Toy> = []         // 이번 박에 소리를 낸 연주자
    private(set) var mine: Toy?
    private var timer: Timer?
    private var song = 0, rounds = 0

    private struct Song {
        let tempo: Double                 // 분당 박
        let chords: [Int]                 // 마디마다 화음(0 도, 1 라, 2 파, 3 솔)
        let tune: [[Int]]                 // 마디마다 여덟 박, PENTA 번호(-1은 쉼)
        let kick: [Int], snare: [Int]
    }
    private let songs = [
        Song(tempo: 100, chords: [0, 1, 2, 3],
             tune: [[5, -1, 7, -1, 8, 7, 5, -1], [4, -1, 5, -1, 7, -1, 5, -1], [5, 5, 4, -1, 3, -1, 4, 5], [6, -1, 8, -1, 6, -1, 3, -1]],
             kick: [0, 4], snare: [2, 6]),
        Song(tempo: 112, chords: [0, 2, 0, 3],
             tune: [[2, 3, 5, -1, 3, -1, 2, -1], [4, 5, 4, -1, 5, -1, -1, -1], [7, -1, 5, -1, 3, 5, 7, -1], [6, -1, 6, 3, 6, -1, -1, -1]],
             kick: [0, 3, 4], snare: [2, 6]),
        Song(tempo: 88, chords: [1, 2, 0, 3],
             tune: [[4, -1, 7, -1, 4, -1, 7, 5], [5, -1, 4, -1, 5, 4, -1, -1], [7, 8, 7, 5, 7, -1, 5, -1], [6, -1, 3, -1, 6, 8, -1, -1]],
             kick: [0, 5], snare: [4]),
    ]
    /// 화음: 낮은 밑음과 기타가 뜯는 세 음
    private let bass = [130.81, 110.0, 87.31, 98.0]
    private let tones: [[Double]] = [[261.63, 329.63, 392], [220, 261.63, 329.63], [174.61, 220, 261.63], [196, 246.94, 293.66]]

    /// 합주를 켜고 끈다. toy는 내가 잡은 악기. 악기 마을의 악기(음악회 넷이 아닌 것)를 잡았으면 nil: 넷이 모두 받쳐 준다.
    func toggle(_ toy: Toy?) { on ? stop() : start(toy) }

    func start(_ toy: Toy?) {
        stop()
        mine = toy; on = true; step = -5; rounds = 0
        let s = songs[song % songs.count]
        let t = Timer(timeInterval: 60 / s.tempo / 2, repeats: true) { [weak self] _ in self?.beat() }
        t.tolerance = 0.004
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate(); timer = nil
        if on { song += 1 }               // 다음에 켜면 다른 곡
        on = false; step = -1; lit = []; mine = nil
    }

    private func beat() {
        step += 1
        var now: Set<Toy> = []
        if step < 0 {                     // 하나, 둘, 셋, 넷
            S.tick(step == -1 ? 6 : 2)
            lit = []
            return
        }
        let s = songs[song % songs.count], bar = (step / 8) % 4, i = step % 8, chord = s.chords[bar]
        if step > 0, step % 32 == 0 { rounds += 1 }
        if mine != .drum {
            if s.kick.contains(i) { S.drum(82, 0.55); now.insert(.drum) }
            if s.snare.contains(i) { S.drum(190, 0.4); now.insert(.drum) }
            if i == 0, bar == 0 { S.cymbal(0.3) }
        } else if i % 2 == 0 {
            S.tick(i == 0 ? 6 : 2)        // 북을 내가 치면, 박을 놓치지 않게 딸깍 소리만 남긴다
        }
        if mine != .guitar {
            if i == 0 { S.pluck(bass[chord], 0.6); now.insert(.guitar) }
            else if i % 2 == 0 || rounds % 2 == 1 { S.pluck(tones[chord][(i + bar) % 3], 0.32); now.insert(.guitar) }
        } else if i == 0 {
            S.pluck(bass[chord], 0.5)     // 기타를 내가 치면, 밑음만 받쳐 준다
        }
        if mine != .wood, s.tune[bar][i] >= 0 { S.wood(PENTA[s.tune[bar][i]], 0.5); now.insert(.wood) }
        if mine != .bells {
            // 종은 드문드문: 마디 첫 박, 그리고 두 번째 바퀴부터 가락의 긴 음에 얹는다
            if i == 0 { S.bell(tones[chord][0] * 4, 0.3); now.insert(.bells) }
            else if rounds % 2 == 1, i == 4, s.tune[bar][i] >= 0 { S.bell(PENTA[s.tune[bar][i]] * 2, 0.22); now.insert(.bells) }
        }
        lit = now
    }
}

/// 악기 화면 손잡이 옆에 놓이는 합주 단추와, 함께 연주하는 세 연주자
struct BandChip: View {
    let toy: Toy?
    /// 손잡이 자리: 긴 변 길이, 두께, 세로 띠인지, 그 띠가 왼쪽인지
    let long: CGFloat, thick: CGFloat, vertical: Bool, leading: Bool
    var faded = false                 // 시간이 지나 사라진 상태(그때 누르면 먼저 나타나기만 한다)
    var reveal: () -> Void = {}
    @ObservedObject private var band = Band.shared
    @Environment(\.scenePhase) private var phase

    var body: some View {
        GeometryReader { g in
            let run = vertical ? g.size.height : g.size.width
            let side = max(40, (run - long) / 2)                    // 손잡이 옆에 남는 자리
            let b = min(46, side - 14), icon = min(26, (side - 14) / 3)
            let others = Band.parts.filter { $0 != toy }
            let cross = vertical ? (leading ? thick / 2 - 2 : g.size.width - thick / 2 + 2) : max(thick / 2 - 2, b / 2 + 6)
            let members = ForEach(others, id: \.self) { t in
                ToyIcon(toy: t)
                    .frame(width: icon, height: icon)
                    .scaleEffect(band.lit.contains(t) ? 1.28 : 1)
                    .offset(y: band.lit.contains(t) ? -3 : 0)
                    .animation(.spring(response: 0.16, dampingFraction: 0.5), value: band.lit.contains(t))
            }
            ZStack {
                if band.on {
                    Group {
                        if vertical { VStack(spacing: 2) { members } } else { HStack(spacing: 2) { members } }
                    }
                    .position(x: vertical ? cross : side / 2 + 2, y: vertical ? side / 2 + 2 : cross)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityHidden(true)
                }
                Button {
                    if faded { reveal(); return }
                    reveal()
                    band.toggle(toy)
                    Haptic.buzz(8)
                } label: {
                    Image(systemName: band.on ? "stop.fill" : "music.note.list")
                        .font(.body.weight(.bold))
                        .frame(width: b, height: b)
                }
                .buttonStyle(WoodStyle(radius: b / 2, lip: 3))
                .scaleEffect(band.on && band.step % 2 == 0 ? 1.08 : 1)     // 박에 맞춰 콩닥
                .animation(.easeOut(duration: 0.12), value: band.step)
                .position(x: vertical ? cross : g.size.width - side / 2 - 2, y: vertical ? g.size.height - side / 2 - 2 : cross)
                .accessibilityLabel(band.on ? Text("합주 멈추기") : Text("함께 연주하기"))
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: band.on)
        }
        .ignoresSafeArea()
        .onDisappear { band.stop() }
        .onChange(of: phase) { _, new in if new != .active { band.stop() } }
    }
}

/// 배경음악 — 장소마다 다른 조용한 가락. 녹음이 아니라 그 자리에서 지어내는 5음계 가락이라 장소(열쇠)마다 조·빠르기·악기·가락이 정해져 있고 늘 같다.
/// 새 곳에 들어서면 그곳의 짧은 가락(네 음)으로 맞이하고, 그 뒤로는 한 마디에 한두 음만 느리게 흐르며 여덟 마디마다 두 마디를 쉰다.
/// 아이가 장난감으로 소리를 내는 동안에는 가락을 쉬고 낮은 음 하나만 받친다. 장난감 소리는 Synth.key로 이 가락과 같은 조로 옮겨진다.
/// 악기를 연주하거나 노래를 듣는 놀이에서는 아예 쉰다.
final class Ambience {
    static let shared = Ambience()
    private var key: String?
    private var timer: Timer?
    private var step = 0
    private var tune: [Int] = [], hello: [Int] = [], inst = 0
    private var paused = false

    private init() {
        let nc = NotificationCenter.default
        nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in self?.paused = true; self?.timer?.invalidate(); self?.timer = nil }
        nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.paused else { return }
            self.paused = false; let k = self.key; self.key = nil; self.play(k)
        }
    }

    /// 장소별 분위기: (빠르기, 악기 0 유리·1 현·2 종, 조, 촘촘함)
    private func mood(_ key: String) -> (tempo: Double, inst: Int, pitch: Double, dense: Double, seed: UInt64) {
        switch key {
        case "village": return (66, 0, 1, 0.4, 11)
        case "farm": return (72, 1, 1, 0.45, 23)
        case "garden": return (60, 0, 1.122, 0.3, 31)
        case "pond": return (52, 2, 0.749, 0.2, 43)
        case "jelly": return (76, 1, 1, 0.5, 57)
        case "castle": return (58, 1, 0.891, 0.35, 61)
        case "home": return (66, 0, 0.891, 0.4, 73)
        case "workshop", "scale", "ramp", "tilt", "float", "gears", "click": return (70, 1, 1.122, 0.35, 83)
        default:   // 이웃 마을마다(열쇠 끝의 번호로) 다른 가락
            let n = UInt64(key.split(separator: "-").last.flatMap { Int($0) } ?? 0)
            return (54 + Double((n * 5) % 20), Int(n % 3), [1, 0.891, 0.749, 1.122][Int((n / 3) % 4)], 0.25 + Double(n % 3) * 0.1, 101 + n * 13)
        }
    }

    func play(_ new: String?) {
        guard new != key else { return }
        key = new
        timer?.invalidate(); timer = nil
        guard let k = new else { S.key = 1; return }
        let m = mood(k)
        S.key = m.pitch
        guard !paused else { return }
        inst = m.inst; step = 0
        // 가락 짓기: 네 마디(16박)를 걸음걸이처럼 한 칸씩 오르내리게 짓는다. 첫 박은 거의 늘, 셋째 박은 가끔, 나머지 박은 드물게 울린다.
        var seed = m.seed
        func rnd() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double((seed >> 33) % 10000) / 10000 }
        var note = 3, half: [Int] = []
        for i in 0..<16 {
            let p = i % 4 == 0 ? 0.85 : (i % 4 == 2 ? m.dense : 0.08)
            if rnd() < p { note = clamp(note + Int(rnd() * 3) - 1, 1, 6); half.append(note) } else { half.append(-1) }
        }
        var second = half
        second[12] = 2; second[13] = -1; second[14] = 0; second[15] = -1      // 되풀이의 끝은 으뜸음으로 내려앉는다
        tune = half + second + [Int](repeating: -1, count: 8)                  // 여덟 마디 뒤 두 마디는 쉰다
        let start = Int(rnd() * 3)
        hello = [start, start + 1, start + 2, start + 4]                       // 맞이하는 가락: 오르는 네 음
        let t = Timer(timeInterval: 60 / m.tempo, repeats: true) { [weak self] _ in self?.beat() }
        t.tolerance = 0.02
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func sound(_ n: Int, _ v: Double) {
        let f = PENTA[n]
        switch inst {
        case 1: S.pluck(f, 0.16 * v)
        case 2: S.bell(f * 2, 0.07 * v)
        default: S.glass(f, 0.22 * v)
        }
    }

    private func beat() {
        defer { step += 1 }
        guard !Band.shared.on, !S.muted else { return }
        S.back {
            if step < 4 { sound(hello[step], 1.25); return }
            let i = (step - 4) % tune.count, bar = (i / 4) % 4
            let busy = S.sinceLastPlayed < 3                                   // 아이가 소리를 내는 중
            if i % 4 == 0, i < 32 { S.pluck(PENTA[[0, 3, 2, 4][bar]] / 2, busy ? 0.07 : 0.11) }
            let n = tune[i]
            if n >= 0, !busy { sound(n, 1) }
        }
    }
}
