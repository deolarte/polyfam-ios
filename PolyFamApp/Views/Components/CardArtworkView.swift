import PolyFamCore
import SwiftUI
import UIKit

public struct CardArtworkView: View {
    public let card: Flashcard
    public let packManager: PackDownloadManager
    public var size: CGFloat

    public init(card: Flashcard, packManager: PackDownloadManager, size: CGFloat = 180) {
        self.card = card
        self.packManager = packManager
        self.size = size
    }

    private var image: UIImage? {
        let url = packManager.localMediaURL(topicId: card.topicId, assetName: "images/\(card.id).webp")
            ?? packManager.localMediaURL(topicId: card.topicId, assetName: "images/\(card.imageAssetName)")
        return url.flatMap { UIImage(contentsOfFile: $0.path) }
    }

    public var body: some View {
        let apple = card.id == "food-apple"
        let tint = Color(hex: card.themeColorHex)
        let colors = apple ? [Color(hex: "#FFDBCE"), Color(hex: "#FFADA5")] :
            [Color.white, tint].map { $0.opacity(0.46) }
        ZStack {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .background(Color(hex: "#FFEDDB"))
            GeometryReader { proxy in
                let width = proxy.size.width
                Circle().fill(.white.opacity(0.22))
                    .frame(width: size * 1.15, height: size * 1.15)
                    .position(x: width * 0.15, y: size * 0.14)
                Circle().stroke(.white.opacity(0.4), lineWidth: 1.5)
                    .frame(width: size * 1.1, height: size * 1.1)
                    .position(x: width * 0.85, y: size * 0.91)
                ForEach(0..<3) { index in
                    Text("✦")
                        .foregroundStyle(Color(hex: "#FFF9ED"))
                        .font(.system(size: size * [0.11, 0.08, 0.05][index]))
                        .position(x: width * [0.18, 0.81, 0.25][index], y: size * [0.34, 0.65, 0.7][index])
                }
            }
            if let image {
                Image(uiImage: image).resizable().scaledToFit().padding(10)
            } else if apple {
                AppleIllustration().frame(width: size * 0.86, height: size * 0.86)
                    .shadow(color: .red.opacity(0.22), radius: 8, y: 9)
            } else {
                Text(card.emoji)
                    .font(.system(size: size * 0.54))
                    .shadow(color: .black.opacity(0.15), radius: 7, y: 9)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: size)
        .clipShape(RoundedRectangle(cornerRadius: size < 140 ? 13 : 19))
        .accessibilityHidden(true)
    }
}

private struct AppleIllustration: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 200, y: size.height / 200)
            var stem = Path()
            stem.move(to: CGPoint(x: 99, y: 62))
            stem.addQuadCurve(to: CGPoint(x: 71, y: 25), control: CGPoint(x: 91, y: 30))
            context.stroke(stem, with: .color(Color(hex: "#693722")), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            context.stroke(stem, with: .color(Color(hex: "#B6794C")), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            var leaf = Path()
            leaf.move(to: CGPoint(x: 100, y: 48))
            leaf.addQuadCurve(to: CGPoint(x: 151, y: 10), control: CGPoint(x: 103, y: 6))
            leaf.addQuadCurve(to: CGPoint(x: 100, y: 48), control: CGPoint(x: 148, y: 48))
            context.fill(leaf, with: .linearGradient(
                Gradient(colors: [Color(hex: "#A4E970"), Color(hex: "#258B50")]),
                startPoint: CGPoint(x: 115, y: 15), endPoint: CGPoint(x: 140, y: 45)
            ))
            var vein = Path()
            vein.move(to: CGPoint(x: 102, y: 46))
            vein.addQuadCurve(to: CGPoint(x: 143, y: 15), control: CGPoint(x: 118, y: 26))
            context.stroke(vein, with: .color(Color(hex: "#287C46").opacity(0.5)), lineWidth: 2)
            context.fill(Path(ellipseIn: CGRect(x: 39, y: 171, width: 126, height: 14)),
                         with: .color(Color(hex: "#A13538").opacity(0.13)))
            var fruit = Path()
            fruit.move(to: CGPoint(x: 100, y: 58))
            fruit.addCurve(to: CGPoint(x: 31, y: 67), control1: CGPoint(x: 75, y: 44), control2: CGPoint(x: 47, y: 43))
            fruit.addCurve(to: CGPoint(x: 50, y: 167), control1: CGPoint(x: 12, y: 94), control2: CGPoint(x: 28, y: 146))
            fruit.addCurve(to: CGPoint(x: 102, y: 170), control1: CGPoint(x: 69, y: 185), control2: CGPoint(x: 83, y: 166))
            fruit.addCurve(to: CGPoint(x: 152, y: 163), control1: CGPoint(x: 121, y: 174), control2: CGPoint(x: 134, y: 183))
            fruit.addCurve(to: CGPoint(x: 165, y: 62), control1: CGPoint(x: 177, y: 135), control2: CGPoint(x: 185, y: 85))
            fruit.addCurve(to: CGPoint(x: 100, y: 58), control1: CGPoint(x: 148, y: 42), control2: CGPoint(x: 122, y: 48))
            context.fill(fruit, with: .radialGradient(
                Gradient(colors: ["#FF9380", "#FF4E48", "#ED2837", "#BD172E"].map { Color(hex: $0) }),
                center: CGPoint(x: 68, y: 75), startRadius: 0, endRadius: 128
            ))
            var dimple = Path()
            dimple.move(to: CGPoint(x: 84, y: 58))
            dimple.addQuadCurve(to: CGPoint(x: 117, y: 57), control: CGPoint(x: 99, y: 69))
            context.stroke(dimple, with: .color(Color(hex: "#A6222C").opacity(0.5)),
                           style: StrokeStyle(lineWidth: 4, lineCap: .round))
            var shine = Path()
            shine.move(to: CGPoint(x: 44, y: 93))
            shine.addQuadCurve(to: CGPoint(x: 66, y: 68), control: CGPoint(x: 47, y: 72))
            context.stroke(shine, with: .color(.white.opacity(0.62)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: 41, y: 103, width: 8, height: 8)), with: .color(.white.opacity(0.5)))
        }
    }
}
