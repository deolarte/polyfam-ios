import PolyFamCore
import SwiftData
import SwiftUI

public struct LeaderboardView: View {
    @ObservedObject var coordinator: AppCoordinator
    @Query(sort: \FamilyMember.xpPoints, order: .reverse) private var members: [FamilyMember]
    @Query private var progressEntries: [WordProgress]

    public init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        NavigationStack {
            List {
                Section("Family Leaderboard") {
                    ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                        let mastered = progressEntries.filter { $0.memberId == member.id && $0.isMastered }.count
                        HStack(spacing: 14) {
                            Text("#\(index + 1)")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 30)

                            Text(member.avatarEmoji)
                                .font(.title)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(member.name)
                                    .font(.headline)
                                Text("\(mastered) words mastered")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 4) {
                                Label("\(member.xpPoints) XP", systemImage: "star.fill")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.orange)
                                Label("\(member.currentStreak)d streak", systemImage: "flame.fill")
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Family Progress")
        }
    }
}
