import PolyFamCore
import SwiftUI

enum StudyStyle {
    static let background = Color(hex: "#101016")
    static let surface = Color(hex: "#24232F")
    static let raised = Color(hex: "#353443")
    static let border = Color(hex: "#393844")
    static let muted = Color(hex: "#B4B1C5")
    static let lavender = Color(hex: "#B9AFFF")
    static let violet = Color(hex: "#6B5BDA")
    static let mint = Color(hex: "#79DFBD")
    static let gold = Color(hex: "#FFBB70")

    static let backdrop = RadialGradient(
        colors: [Color(hex: "#201E33"), background],
        center: UnitPoint(x: 0.2, y: 0), startRadius: 0, endRadius: 380
    )

    static func symbol(for topicID: String) -> String {
        switch topicID {
        case "animals": return "🐾"
        case "food": return "🍎"
        case "colors-numbers": return "🎨"
        case "family": return "👨‍👩‍👧"
        case "home": return "🏠"
        case "greetings": return "👋"
        case "actions": return "🏃"
        case "body-clothes": return "👕"
        default: return "📚"
        }
    }

    static func title(_ title: String) -> String {
        guard let suffix = title.range(of: " (", options: .backwards), title.hasSuffix(")"),
              title[suffix.upperBound...].contains(where: { !$0.isASCII }) else { return title }
        return String(title[..<suffix.lowerBound])
    }
}

struct ProfileAvatar: View {
    let member: FamilyMember
    var size: CGFloat = 45

    var body: some View {
        Text(member.avatarEmoji)
            .font(.system(size: size * 0.58))
            .frame(width: size, height: size)
            .background(Color(hex: member.avatarBackgroundHex).gradient, in: Circle())
            .accessibilityHidden(true)
    }
}

struct RoundButton: View {
    let icon: String
    let label: String
    var size: CGFloat = 40
    var fill = StudyStyle.surface
    var color = Color.white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: size, height: size)
                .background(fill, in: Circle())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct StudyAction: ButtonStyle {
    var fill = StudyStyle.violet
    var color = Color.white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(fill, in: RoundedRectangle(cornerRadius: 15))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct StudyProgress: View {
    let value: Int
    let total: Int

    var body: some View {
        GeometryReader { geometry in
            Capsule().fill(StudyStyle.raised)
                .overlay(alignment: .leading) {
                    Capsule().fill(StudyStyle.mint)
                        .frame(width: geometry.size.width * CGFloat(min(value, total)) / CGFloat(max(1, total)))
                }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

struct SheetHeader: View {
    let title: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack {
            Text(title).font(.title3.bold())
            Spacer()
            RoundButton(icon: "xmark", label: "Close", fill: StudyStyle.raised) { dismiss() }
        }
    }
}

extension View {
    func studyPanel() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(StudyStyle.surface, in: RoundedRectangle(cornerRadius: 22))
    }

    func studyCard() -> some View {
        padding(11)
            .background(
                LinearGradient(colors: [Color(hex: "#272632"), Color(hex: "#20202B")],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 27)
            )
            .overlay(RoundedRectangle(cornerRadius: 27).stroke(StudyStyle.border))
            .shadow(color: .black.opacity(0.15), radius: 14, y: 10)
    }

    func studySheet() -> some View {
        padding(20)
            .frame(maxWidth: 500, alignment: .leading)
            .presentationBackground(Color(hex: "#21212C"))
            .presentationCornerRadius(29)
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
            .tint(StudyStyle.lavender)
    }
}

struct TranslationRows: View {
    @ObservedObject var coordinator: AppCoordinator
    let card: Flashcard

    var body: some View {
        VStack(spacing: 0) {
            row("Spanish", card.spanishText, card.spanishPhonetic) {
                coordinator.audioService.speak(text: card.spanishText, languageCode: "es-MX")
            }
            Divider()
            row("Mandarin", card.mandarinCharacters, card.mandarinPinyin) {
                coordinator.audioService.speak(text: card.mandarinCharacters, languageCode: "zh-CN")
            }
            if coordinator.toisanEnabled {
                Divider()
                row("Toisanese", card.toisanCharacters ?? card.mandarinCharacters, card.toisanPhonetic ?? "") {
                    coordinator.audioService.playToisan(card: card, packManager: coordinator.packManager)
                }
            }
        }
        .padding(.horizontal, 7)
    }

    private func row(_ language: String, _ word: String, _ phonetic: String, play: @escaping () -> Void) -> some View {
        Button(action: play) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(language).font(.caption).foregroundStyle(StudyStyle.muted)
                    Text(word).font(.headline)
                    if coordinator.showPhonetics && !phonetic.isEmpty {
                        Text(phonetic).font(.subheadline).foregroundStyle(StudyStyle.muted)
                    }
                }
                Spacer()
                Image(systemName: "speaker.wave.2.fill").foregroundStyle(StudyStyle.lavender)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Plays pronunciation")
    }
}
