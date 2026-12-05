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

    /// 합주를 켜고 끈다. toy는 내가 잡은 악기.
    func toggle(_ toy: Toy) { on ? stop() : start(toy) }

    func start(_ toy: Toy) {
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
    let toy: Toy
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

/// 배경음악 — 장소마다 다른 잔잔한 가락이 작게 흐른다. 녹음이 아니라 그 자리에서 지어내는 5음계 가락이라
/// 장소(열쇠)마다 빠르기·악기·가락이 정해져 있고 늘 같다. 악기를 연주하는 곳(음악회)에서는 쉰다.
final class Ambience {
    static let shared = Ambience()
    private var key: String?
    private var timer: Timer?
    private var step = 0
    private var tune: [Int] = [], inst = 0, pitch = 1.0, bassOn = true
    private var paused = false

    private init() {
        let nc = NotificationCenter.default
        nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in self?.paused = true; self?.timer?.invalidate(); self?.timer = nil }
        nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.paused else { return }
            self.paused = false; let k = self.key; self.key = nil; self.play(k)
        }
    }

    /// 장소별 분위기: (빠르기, 악기 0 유리·1 현·2 나무·3 종, 음높이, 촘촘함)
    private func mood(_ key: String) -> (tempo: Double, inst: Int, pitch: Double, dense: Double, seed: UInt64) {
        switch key {
        case "village": return (84, 0, 1, 0.5, 11)
        case "farm": return (96, 1, 1, 0.6, 23)
        case "garden": return (76, 0, 1.122, 0.4, 31)
        case "pond": return (64, 3, 0.749, 0.3, 43)
        case "jelly": return (108, 2, 1, 0.65, 57)
        case "castle": return (72, 1, 0.891, 0.45, 61)
        case "home": return (92, 2, 0.891, 0.55, 73)
        case "workshop", "scale", "ramp", "tilt", "float", "gears", "click": return (100, 2, 1.122, 0.5, 83)
        case "travel": return (88, 0, 0.891, 0.5, 97)
        default:   // 모험의 마을마다(열쇠 끝의 번호로) 다른 가락
            let n = UInt64(key.split(separator: "-").last.flatMap { Int($0) } ?? 0)
            return (70 + Double((n * 7) % 36), Int(n % 4), [1, 0.891, 0.749, 1.122][Int((n / 4) % 4)], 0.35 + Double(n % 3) * 0.12, 101 + n * 13)
        }
    }

    func play(_ new: String?) {
        guard new != key else { return }
        key = new
        timer?.invalidate(); timer = nil
        guard let k = new, !paused else { return }
        let m = mood(k)
        inst = m.inst; pitch = m.pitch; step = 0
        // 가락 짓기: 16박을 걸음걸이처럼 오르내리게 짓고, 한 번 되풀이하되 끝만 바꾼다
        var seed = m.seed
        func rnd() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double((seed >> 33) % 10000) / 10000 }
        var note = 4, half: [Int] = []
        for i in 0..<16 {
            let strong = i % 4 == 0
            if rnd() < (strong ? 0.9 : m.dense) { note = clamp(note + Int(rnd() * 5) - 2, 1, 8); half.append(note) } else { half.append(-1) }
        }
        var second = half
        second[12] = 5; second[13] = -1; second[14] = 4; second[15] = -1
        tune = half + second
        let t = Timer(timeInterval: 60 / m.tempo / 2, repeats: true) { [weak self] _ in self?.beat() }
        t.tolerance = 0.01
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func beat() {
        defer { step += 1 }
        guard !Band.shared.on else { return }
        let i = step % tune.count, bar = (step / 8) % 4
        if i % 8 == 0 { S.pluck(PENTA[[0, 3, 2, 4][bar]] / 2 * pitch, 0.16) }
        let n = tune[i]
        guard n >= 0 else { return }
        let f = PENTA[n] * pitch
        switch inst {
        case 1: S.pluck(f, 0.2)
        case 2: S.wood(f, 0.2)
        case 3: S.bell(f * 2, 0.1)
        default: S.glass(f, 0.26)
        }
    }
}
