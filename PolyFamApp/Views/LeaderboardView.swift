import PolyFamCore
import SwiftData
import SwiftUI

private enum LeaderboardMetric: String, CaseIterable {
    case today = "Today"
    case weeklyXP = "This Week"
    case allTimeXP = "All-Time XP"
    case streak = "Streak"
    case mastered = "Mastered"
}

public struct LeaderboardView: View {
    @ObservedObject var coordinator: AppCoordinator
    @Query(sort: \FamilyMember.xpPoints, order: .reverse) private var members: [FamilyMember]
    @Query private var progressEntries: [WordProgress]

    @State private var selectedMetric: LeaderboardMetric = .today
    @State private var showEditProfile = false
    @State private var milestones = false

    public init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
    }

    private func masteredCount(for member: FamilyMember) -> Int {
        progressEntries.filter { $0.memberId == member.id && $0.isMastered }.count
    }

    private func metricValue(for member: FamilyMember) -> Int {
        let engine = coordinator.repository.gamification
        switch selectedMetric {
        case .today: return engine.currentDailyXP(for: member)
        case .weeklyXP: return engine.currentWeeklyXP(for: member)
        case .allTimeXP: return member.xpPoints
        case .streak: return member.currentStreak
        case .mastered: return masteredCount(for: member)
        }
    }

    private func metricDisplay(for member: FamilyMember) -> String {
        let value = metricValue(for: member)
        switch selectedMetric {
        case .today, .weeklyXP, .allTimeXP: return "\(value) XP"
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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Family Progress").font(.title.bold()).tracking(-0.8)
                    Text("A little practice every day.").font(.subheadline).foregroundStyle(StudyStyle.muted)
                }
                if let active = coordinator.selectedMember {
                    dailyGoalCard(for: active)
                }
                HStack {
                    Text("Rankings").font(.headline)
                    Spacer()
                    Picker("Leaderboard metric", selection: $selectedMetric) {
                        ForEach(LeaderboardMetric.allCases, id: \.self) { metric in
                            Text(metric.rawValue).tag(metric)
                        }
                    }
                    .pickerStyle(.menu)
                }
                VStack(spacing: 0) {
                    ForEach(Array(rankedMembers.enumerated()), id: \.element.id) { index, member in
                        if index > 0 { Divider() }
                        Button {
                            coordinator.selectMember(member)
                        } label: {
                            HStack(spacing: 10) {
                                Text("\(index + 1)").font(.footnote).foregroundStyle(StudyStyle.muted)
                                ProfileAvatar(member: member, size: 40)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(member.name).font(.subheadline.bold())
                                    Text("\(masteredCount(for: member)) mastered · \(member.currentStreak)d streak")
                                        .font(.caption).foregroundStyle(StudyStyle.muted)
                                }
                                Spacer(minLength: 0)
                                Text(metricDisplay(for: member)).font(.caption.bold())
                                    .foregroundStyle(StudyStyle.lavender)
                                    .padding(8).background(Color(hex: "#36334E"), in: Capsule())
                            }.padding(.vertical, 14).contentShape(Rectangle())
                        }.accessibilityHint("Switch profile")
                    }
                }.buttonStyle(.plain).studyPanel()
                if let active = coordinator.selectedMember {
                    badgesSection(for: active)
                }
                Button("Manage profiles") { coordinator.showProfiles = true }
                    .buttonStyle(StudyAction(fill: StudyStyle.raised))
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 16)
        }
        .sheet(isPresented: $showEditProfile) {
            ProfileEditorSheet(coordinator: coordinator, memberToEdit: coordinator.selectedMember)
        }
        .sheet(isPresented: $milestones) {
            if let member = coordinator.selectedMember {
                ParentMilestonesSheet(coordinator: coordinator, member: member) { id in
                    milestones = false
                    coordinator.openTopic(id)
                }
            }
        }
    }

    private func dailyGoalCard(for member: FamilyMember) -> some View {
        let engine = coordinator.repository.gamification
        let dailyXP = engine.currentDailyXP(for: member)
        let progress = engine.dailyGoalProgress(for: member)
        return Button {
            showEditProfile = true
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("Daily goal").font(.title3.bold())
                    Spacer()
                    Text("\(Int(progress * 100))%").bold().foregroundStyle(StudyStyle.mint)
                }
                Text("\(dailyXP) / \(member.dailyXPGoal) XP today").font(.subheadline).foregroundStyle(StudyStyle.muted)
                StudyProgress(value: dailyXP, total: member.dailyXPGoal)
            }.studyPanel()
        }.buttonStyle(.plain).accessibilityHint("Edit daily goal")
    }

    private func badgesSection(for member: FamilyMember) -> some View {
        let count = masteredCount(for: member)
        let badges = coordinator.repository.gamification.badges(for: member, masteredCount: count)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Milestone Badges").font(.headline)
            VStack(spacing: 0) {
                badge("🌱", title: "First steps", subtitle: "Master your first word", unlocked: count > 0)
                ForEach(badges) { item in
                    Divider()
                    badge(item.id == "first-10-words" ? "⭐" : nil,
                          title: item.id == "first-10-words" ? "Word explorer" : item.title,
                          subtitle: item.id == "first-10-words" ? "\(min(10, count)) of 10 words mastered" : item.subtitle,
                          unlocked: item.isUnlocked, icon: item.systemImage, color: Color(hex: item.colorHex))
                }
            }.studyPanel()
        }
    }

    private func badge(_ emoji: String?, title: String, subtitle: String, unlocked: Bool,
                       icon: String = "", color: Color = .white) -> some View {
        Button { milestones = true } label: {
            HStack(spacing: 12) {
                if let emoji {
                    Text(emoji).font(.title2)
                } else {
                    Image(systemName: icon).font(.title2).foregroundStyle(color)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.subheadline.bold())
                    Text(subtitle).font(.footnote).foregroundStyle(StudyStyle.muted)
                }
                Spacer()
                Image(systemName: unlocked ? "checkmark.circle.fill" : "chevron.right")
                    .foregroundStyle(unlocked ? StudyStyle.mint : StudyStyle.muted)
            }.padding(.vertical, 14).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityHint("Show topic milestones")
    }
}
