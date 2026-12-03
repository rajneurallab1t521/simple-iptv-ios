import SwiftUI

/// Dark-first OTT design tokens for Simple IPTV.
public enum IPTVTheme {
    public enum Colors {
        public static let background = Color(red: 0.051, green: 0.059, blue: 0.078)       // #0D0F14
        public static let surface = Color(red: 0.086, green: 0.102, blue: 0.137)          // #161A23
        public static let surfaceElevated = Color(red: 0.122, green: 0.145, blue: 0.200)  // #1F2533
        public static let borderSubtle = Color.white.opacity(0.08)

        public static let accent = Color(red: 0.231, green: 0.510, blue: 0.965)           // #3B82F6
        public static let accentSoft = Color(red: 0.231, green: 0.510, blue: 0.965).opacity(0.18)

        public static let textPrimary = Color.white
        public static let textSecondary = Color.white.opacity(0.70)
        public static let textTertiary = Color.white.opacity(0.45)

        public static let success = Color(red: 0.133, green: 0.773, blue: 0.369)
        public static let warning = Color(red: 0.961, green: 0.620, blue: 0.043)
        public static let danger = Color(red: 0.937, green: 0.267, blue: 0.267)
    }

    public enum Spacing {
        public static let xxs: CGFloat = 4
        public static let xs: CGFloat = 8
        public static let sm: CGFloat = 12
        public static let md: CGFloat = 16
        public static let lg: CGFloat = 24
        public static let xl: CGFloat = 32
    }

    public enum Radius {
        public static let sm: CGFloat = 8
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let pill: CGFloat = 999
    }
}
