import SwiftUI
import UIKit
import CoreText

// 한 가지 세계: 나무 손잡이·단추는 그대로 두고, 그림은 색종이를 오려 붙인 듯 납작하고 선명하게(파랑·노랑·주홍·청록·남색).
extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255,
                  opacity: opacity)
    }
    // 나무
    static let linen = Color(hex: 0xf4ecdc)    // 벽·종이
    static let maple = Color(hex: 0xf0dfbf)    // 밝은 단풍나무(블록·판)
    static let beech = Color(hex: 0xddb987)    // 너도밤나무(선반·손잡이)
    static let wood = Color(hex: 0xc99a62)     // 참나무(탁자)
    static let walnut = Color(hex: 0x5a3d26)   // 호두나무(홈·테두리)
    // 칠
    static let cream = Color(hex: 0xf4ecdc)
    static let ink = Color(hex: 0x2f3b55)
    static let mustard = Color(hex: 0xf5c93a)
    static let coral = Color(hex: 0xe8604a)
    static let sky = Color(hex: 0x4fa3dc)
    static let sage = Color(hex: 0x4fb8a0)
    static let plum = Color(hex: 0x9a7fd0)
}

enum Theme {
    static func registerFonts() {
        if let url = Bundle.main.url(forResource: "Jua-Regular", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
    /// 제목·단추용 둥근 글꼴. 본문 크기(17pt)보다 작게 쓰지 않는다.
    static func display(_ size: CGFloat) -> Font {
        .custom("Jua-Regular", size: max(size, 17), relativeTo: .body)
    }
}

let TAU = Double.pi * 2

func clamp<T: Comparable>(_ v: T, _ a: T, _ b: T) -> T { min(b, max(a, v)) }

/// 중심·반지름·기울기로 만드는 타원 길
func ellipsePath(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ rot: Double = 0) -> Path {
    Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
        .applying(CGAffineTransform(translationX: cx, y: cy).rotated(by: rot))
}

/// 절차적으로 만든 보풀·나뭇결. 곱하기로 얹어 쓴다.
enum Tex {
    static let speckle = Image(uiImage: bitmap(160, 160, rgb: (0, 0, 0)) { _, _ in
        Double.random(in: 0...1) < 0.55 ? Double.random(in: 0...0.2) : 0
    })
    static let woodV = Image(uiImage: streaks(vertical: true))
    static let woodH = Image(uiImage: streaks(vertical: false))

    private static func streaks(vertical: Bool) -> UIImage {
        let n = 256
        var line = [Double](repeating: 0, count: n)
        var slow = 0.0, fast = 0.0
        for i in 0..<n {
            slow = slow * 0.92 + Double.random(in: -1...1) * 0.08
            fast = fast * 0.4 + Double.random(in: -1...1) * 0.6
            line[i] = slow * 2.2 + fast * 0.35
        }
        return bitmap(n, n, rgb: (64, 31, 0)) { x, y in
            let across = vertical ? x : y, along = vertical ? y : x
            let wobble = Int((sin(Double(along) / 41) * 3 + sin(Double(along) / 13) * 1.2).rounded())
            let v = line[((across + wobble) % n + n) % n]
            return clamp(0.16 + v * 0.42, 0, 0.5)
        }
    }

    private static func bitmap(_ w: Int, _ h: Int, rgb: (Double, Double, Double), _ alpha: (Int, Int) -> Double) -> UIImage {
        var px = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                let a = clamp(alpha(x, y), 0, 1), i = (y * w + x) * 4
                px[i] = UInt8(rgb.0 * a); px[i + 1] = UInt8(rgb.1 * a); px[i + 2] = UInt8(rgb.2 * a); px[i + 3] = UInt8(255 * a)
            }
        }
        guard let provider = CGDataProvider(data: Data(px) as CFData),
              let cg = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                               space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return UIImage() }
        return UIImage(cgImage: cg, scale: 2, orientation: .up)
    }
}

extension View {
    /// 질감을 타일로 깔아 곱한다
    func grain(_ tex: Image, opacity: Double) -> some View {
        overlay(tex.resizable(resizingMode: .tile).blendMode(.multiply).opacity(opacity).allowsHitTesting(false))
    }
}
