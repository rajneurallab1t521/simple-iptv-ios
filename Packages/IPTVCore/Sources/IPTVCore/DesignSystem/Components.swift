import SwiftUI

/// Reusable empty state view with accessible iconography and optional primary action.
public struct IPTVEmptyStateView: View {
    private let systemImage: String
    private let title: String
    private let message: String
    private let actionTitle: String?
    private let action: (() -> Void)?

    public init(
        systemImage: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: IPTVTheme.Spacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(IPTVTheme.Colors.accent)
                .accessibilityHidden(true)

            VStack(spacing: IPTVTheme.Spacing.xs) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(IPTVTheme.Colors.textPrimary)
                    .multilineTextAlignment(.center)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(IPTVTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
            }

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, IPTVTheme.Spacing.lg)
                        .padding(.vertical, IPTVTheme.Spacing.sm)
                        .background(IPTVTheme.Colors.accent)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: IPTVTheme.Radius.md, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(IPTVTheme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Reusable error banner/card mapped from `AppError`.
public struct IPTVErrorStateView: View {
    private let error: AppError
    private let onAction: (() -> Void)?

    public init(error: AppError, onAction: (() -> Void)? = nil) {
        self.error = error
        self.onAction = onAction
    }

    public var body: some View {
        VStack(spacing: IPTVTheme.Spacing.md) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 36))
                .foregroundStyle(IPTVTheme.Colors.warning)
                .accessibilityHidden(true)

            VStack(spacing: IPTVTheme.Spacing.xs) {
                Text(error.userTitle)
                    .font(.headline)
                    .foregroundStyle(IPTVTheme.Colors.textPrimary)

                Text(error.userMessage)
                    .font(.subheadline)
                    .foregroundStyle(IPTVTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
            }

            if let actionLabel = actionTitle(for: error.suggestedAction), let onAction {
                Button(action: onAction) {
                    Text(actionLabel)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, IPTVTheme.Spacing.lg)
                        .padding(.vertical, IPTVTheme.Spacing.sm)
                        .background(IPTVTheme.Colors.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: IPTVTheme.Radius.md, style: .continuous)
                                .stroke(IPTVTheme.Colors.borderSubtle, lineWidth: 1)
                        )
                        .foregroundStyle(IPTVTheme.Colors.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: IPTVTheme.Radius.md, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(IPTVTheme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func actionTitle(for action: AppError.RecoveryAction) -> String? {
        switch action {
        case .retry: return "Try Again"
        case .editCredentials: return "Edit Source"
        case .refreshPlaylist: return "Refresh Playlist"
        case .chooseAnotherChannel: return "Choose Another"
        case .confirmInsecureHTTP: return "Allow HTTP"
        case .checkConnection: return "Retry Connection"
        case .none: return nil
        }
    }
}

/// Horizontal category filter chip bar.
public struct IPTVCategoryChipBar: View {
    private let categories: [String]
    @Binding private var selected: String

    public init(categories: [String], selected: Binding<String>) {
        self.categories = categories
        self._selected = selected
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: IPTVTheme.Spacing.xs) {
                ForEach(categories, id: \.self) { category in
                    let isSelected = category == selected
                    Button {
                        selected = category
                    } label: {
                        Text(category)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium))
                            .padding(.horizontal, IPTVTheme.Spacing.md)
                            .padding(.vertical, IPTVTheme.Spacing.xs)
                            .background(isSelected ? IPTVTheme.Colors.accent : IPTVTheme.Colors.surface)
                            .foregroundStyle(isSelected ? Color.white : IPTVTheme.Colors.textSecondary)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? Color.clear : IPTVTheme.Colors.borderSubtle, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, IPTVTheme.Spacing.md)
            .padding(.vertical, IPTVTheme.Spacing.xs)
        }
    }
}

/// Poster card for Movies and Series grids.
public struct IPTVPosterCard: View {
    private let title: String
    private let subtitle: String?
    private let badgeText: String?

    public init(title: String, subtitle: String? = nil, badgeText: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.badgeText = badgeText
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: IPTVTheme.Spacing.xs) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: IPTVTheme.Radius.md, style: .continuous)
                    .fill(IPTVTheme.Colors.surfaceElevated)
                    .aspectRatio(2.0 / 3.0, contentMode: .fit)
                    .overlay {
                        Image(systemName: "film")
                            .font(.title2)
                            .foregroundStyle(IPTVTheme.Colors.textTertiary)
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: IPTVTheme.Radius.md, style: .continuous)
                            .stroke(IPTVTheme.Colors.borderSubtle, lineWidth: 1)
                    )

                if let badgeText {
                    Text(badgeText)
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(IPTVTheme.Colors.accent)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .padding(IPTVTheme.Spacing.xs)
                }
            }

            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(IPTVTheme.Colors.textPrimary)
                .lineLimit(2)

            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(IPTVTheme.Colors.textSecondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Live channel row card with fallback artwork and Now/Next placeholder support.
public struct IPTVChannelRow: View {
    private let number: Int?
    private let name: String
    private let category: String
    private let currentProgram: String?
    private let isFavorite: Bool

    public init(
        number: Int? = nil,
        name: String,
        category: String,
        currentProgram: String? = nil,
        isFavorite: Bool = false
    ) {
        self.number = number
        self.name = name
        self.category = category
        self.currentProgram = currentProgram
        self.isFavorite = isFavorite
    }

    public var body: some View {
        HStack(spacing: IPTVTheme.Spacing.sm) {
            RoundedRectangle(cornerRadius: IPTVTheme.Radius.sm, style: .continuous)
                .fill(IPTVTheme.Colors.surfaceElevated)
                .frame(width: 52, height: 38)
                .overlay {
                    Image(systemName: "tv")
                        .font(.subheadline)
                        .foregroundStyle(IPTVTheme.Colors.textSecondary)
                }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: IPTVTheme.Spacing.xs) {
                    if let number {
                        Text("\(number)")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(IPTVTheme.Colors.accent)
                    }
                    Text(name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(IPTVTheme.Colors.textPrimary)
                        .lineLimit(1)
                }

                Text(currentProgram ?? category)
                    .font(.caption)
                    .foregroundStyle(IPTVTheme.Colors.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            if isFavorite {
                Image(systemName: "star.fill")
                    .font(.caption)
                    .foregroundStyle(IPTVTheme.Colors.warning)
                    .accessibilityLabel("Favorite")
            }
        }
        .padding(IPTVTheme.Spacing.sm)
        .background(IPTVTheme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: IPTVTheme.Radius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: IPTVTheme.Radius.md, style: .continuous)
                .stroke(IPTVTheme.Colors.borderSubtle, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}
