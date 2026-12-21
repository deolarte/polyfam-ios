import SwiftUI

public struct SyncStatusPill: View {
    public let status: SyncStatus

    public init(status: SyncStatus) {
        self.status = status
    }

    private var tint: Color {
        switch status {
        case .synced: return .green
        case .offline: return .orange
        case .localOnly: return .secondary
        }
    }

    public var body: some View {
        Label(status.rawValue, systemImage: status.systemImage)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(tint.opacity(0.12)))
    }
}
