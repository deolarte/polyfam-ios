import PolyFamCore
import SwiftUI
import UIKit

public struct CardArtworkView: View {
    public let card: Flashcard
    public let packManager: PackDownloadManager
    public var size: CGFloat = 180

    public init(card: Flashcard, packManager: PackDownloadManager, size: CGFloat = 180) {
        self.card = card
        self.packManager = packManager
        self.size = size
    }

    public var body: some View {
        let baseColor = Color(hex: card.themeColorHex)

        ZStack {
            LinearGradient(
                colors: [
                    baseColor.opacity(0.28),
                    baseColor.opacity(0.10),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Decorative multi-layered rings
            Circle()
                .fill(baseColor.opacity(0.16))
                .frame(width: size * 0.85, height: size * 0.85)
                .offset(x: -size * 0.25, y: -size * 0.15)

            Circle()
                .strokeBorder(baseColor.opacity(0.25), lineWidth: 2)
                .frame(width: size * 0.65, height: size * 0.65)
                .offset(x: size * 0.3, y: size * 0.2)

            if let imageURL = packManager.localMediaURL(topicId: card.topicId, assetName: "images/\(card.id).webp")
                ?? packManager.localMediaURL(topicId: card.topicId, assetName: "images/\(card.imageAssetName)"),
               let uiImage = UIImage(contentsOfFile: imageURL.path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .padding(12)
            } else {
                Text(card.emoji)
                    .font(.system(size: size * 0.48))
                    .shadow(color: baseColor.opacity(0.35), radius: 10, y: 6)

                VStack {
                    HStack {
                        Spacer()
                        Image(systemName: card.imageAssetName)
                            .font(.system(size: max(14, size * 0.11), weight: .semibold))
                            .foregroundStyle(baseColor.opacity(0.65))
                            .padding(8)
                            .background(Circle().fill(.ultraThinMaterial))
                    }
                    Spacer()
                }
                .padding(10)
            }
        }
        .frame(height: size)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(baseColor.opacity(0.22), lineWidth: 1)
        )
    }
}
