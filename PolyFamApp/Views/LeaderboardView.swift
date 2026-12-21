import PolyFamCore
import SwiftData
import SwiftUI

private enum LeaderboardMetric: String, CaseIterable {
    case weeklyXP = "This Week"
    case allTimeXP = "All-Time XP"
    case streak = "Streak"
    case mastered = "Mastered"
}

public struct LeaderboardView: View {
    @ObservedObject var coordinator: AppCoordinator
    @Query(sort: \FamilyMember.xpPoints, order: .reverse) private var members: [FamilyMember]
    @Query private var progressEntries: [WordProgress]

    @State private var selectedMetric: LeaderboardMetric = .weeklyXP
    @State private var showEditProfile: Bool = false

    public init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
    }

    private func masteredCount(for member: FamilyMember) -> Int {
        progressEntries.filter { $0.memberId == member.id && $0.isMastered }.count
    }

    private func metricValue(for member: FamilyMember) -> Int {
        let engine = coordinator.repository.gamification
        switch selectedMetric {
        case .weeklyXP: return engine.currentWeeklyXP(for: member)
        case .allTimeXP: return member.xpPoints
        case .streak: return member.currentStreak
        case .mastered: return masteredCount(for: member)
        }
    }

    private func metricDisplay(for member: FamilyMember) -> String {
        let value = metricValue(for: member)
        switch selectedMetric {
        case .weeklyXP, .allTimeXP: return "\(value) XP"
        case .streak: return "\(value)d"
        case .mastered: return "\(value) words"
        }
    }

    private var rankedMembers: [FamilyMember] {
        GamificationEngine.rankMembers(
            members,
            primaryScore: metricValue,
            wordsMastered: masteredCount(for:)
        )
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if let active = coordinator.selectedMember {
                        dailyGoalCard(for: active)
                    }

                    Picker("Leaderboard Metric", selection: $selectedMetric) {
                        ForEach(LeaderboardMetric.allCases, id: \.self) { metric in
                            Text(metric.rawValue).tag(metric)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    if rankedMembers.count >= 2 {
                        podiumView(members: rankedMembers)
                            .padding(.horizontal)
                    }

                    rankedListSection
                        .padding(.horizontal)

                    if let active = coordinator.selectedMember {
                        badgesSection(for: active)
                            .padding(.horizontal)
                    }
                }
                .padding(.vertical, 12)
            }
            .navigationTitle("Family Progress")
            .contentMargins(.bottom, 90, for: .scrollContent)
            .sheet(isPresented: $showEditProfile) {
                if let active = coordinator.selectedMember {
                    ProfileEditorSheet(coordinator: coordinator, memberToEdit: active)
                }
            }
        }
    }

    private func dailyGoalCard(for member: FamilyMember) -> some View {
        let engine = coordinator.repository.gamification
        let dailyXP = engine.currentDailyXP(for: member)
        let progress = engine.dailyGoalProgress(for: member)

        return HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.indigo.opacity(0.18), lineWidth: 10)
                    .frame(width: 74, height: 74)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.indigo.gradient, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 74, height: 74)
                    .animation(.spring(response: 0.45), value: progress)
                Text("\(Int(progress * 100))%")
                    .font(.subheadline.bold().monospacedDigit())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("\(member.name)'s Daily Goal")
                    .font(.headline)
                Text("\(dailyXP) / \(member.dailyXPGoal) XP today")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Label("\(member.currentStreak)d streak", systemImage: "flame.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                    Label("\(masteredCount(for: member)) mastered", systemImage: "checkmark.seal.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                }
            }

            Spacer()

            Button("Goal") {
                showEditProfile = true
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemBackground)))
        .padding(.horizontal)
    }

    private func podiumView(members: [FamilyMember]) -> some View {
        let topThree = Array(members.prefix(3))
        let order: [Int] = topThree.count == 3 ? [1, 0, 2] : [0, 1]

        return HStack(alignment: .bottom, spacing: 12) {
            ForEach(order, id: \.self) { rankIndex in
                let member = topThree[rankIndex]
                let height: CGFloat = rankIndex == 0 ? 82 : (rankIndex == 1 ? 68 : 56)
                let medalColor: Color = rankIndex == 0 ? .yellow : (rankIndex == 1 ? .gray : .orange)

                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: member.avatarBackgroundHex).gradient)
                            .frame(width: rankIndex == 0 ? 60 : 50, height: rankIndex == 0 ? 60 : 50)
                        Text(member.avatarEmoji)
                            .font(rankIndex == 0 ? .title : .title2)
                    }
                    Text(member.name)
                        .font(.caption.bold())
                        .lineLimit(1)
                    Text(metricDisplay(for: member))
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)

                    ZStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(medalColor.opacity(0.25))
                            .frame(height: height)
                        VStack(spacing: 4) {
                            Text("#\(rankIndex + 1)")
                                .font(.headline.bold())
                            Text(metricDisplay(for: member))
                                .font(.caption2.bold().monospacedDigit())
                            Label("\(member.currentStreak)d", systemImage: "flame.fill")
                                .font(.caption2.bold())
                        }
                        .foregroundStyle(medalColor == .yellow ? .orange : medalColor)
                        .padding(.top, 8)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemBackground)))
    }

    private var rankedListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Rankings")
                .font(.headline)

            ForEach(Array(rankedMembers.enumerated()), id: \.element.id) { index, member in
                HStack(spacing: 12) {
                    Text("#\(index + 1)")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 30)

                    ZStack {
                        Circle()
                            .fill(Color(hex: member.avatarBackgroundHex).gradient)
                            .frame(width: 44, height: 44)
                        Text(member.avatarEmoji)
                            .font(.title3)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(member.name)
                            .font(.headline)
                        Text("\(masteredCount(for: member)) mastered · \(member.currentStreak)d streak")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Text(metricDisplay(for: member))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(.indigo)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))
            }
        }
    }

    private func badgesSection(for member: FamilyMember) -> some View {
        let badges = coordinator.repository.gamification.badges(
            for: member,
            masteredCount: masteredCount(for: member)
        )

        return VStack(alignment: .leading, spacing: 10) {
            Text("Milestone Badges")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(badges) { badge in
                    HStack(spacing: 10) {
                        Image(systemName: badge.systemImage)
                            .font(.title2)
                            .foregroundStyle(badge.isUnlocked ? Color(hex: badge.colorHex) : .secondary.opacity(0.4))
                            .frame(width: 36, height: 36)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(badge.title)
                                .font(.caption.bold())
                                .foregroundStyle(badge.isUnlocked ? .primary : .secondary)
                            Text(badge.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color(.secondarySystemBackground))
                            .opacity(badge.isUnlocked ? 1.0 : 0.6)
                    )
                }
            }
        }
    }
}
