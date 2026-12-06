//
//  Theme.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 15..
//

import SwiftUI

enum Theme {
    enum Spacing {
        /// 0pt – No spacing
        static let none: CGFloat = 0

        /// 2pt – Very small adjustments, fine-tuning alignment
        static let xxs: CGFloat = 2

        /// 4pt – Icon-to-label gaps, tightly related elements
        static let xs: CGFloat = 4

        /// 8pt – Related elements, compact stacks, small gaps
        static let sm: CGFloat = 8

        /// 12pt – Compact component padding, form element spacing
        static let md: CGFloat = 12

        /// 16pt – Standard padding, buttons, cards, stack spacing
        static let lg: CGFloat = 16

        /// 20pt – Screen horizontal margins, spacious card padding
        static let xl: CGFloat = 20

        /// 24pt – Section spacing, larger component separation
        static let xxl: CGFloat = 24

        /// 32pt – Major section separation, grouped content
        static let xxxl: CGFloat = 32

        /// 48pt – Large layout separation, hero sections
        static let huge: CGFloat = 48
    }

    enum CornerRadius {
        /// 0pt – Sharp corners, no rounding
        static let none: CGFloat = 0

        /// 4pt – Small badges, subtle rounding
        static let xs: CGFloat = 4

        /// 8pt – Compact controls, small buttons
        static let sm: CGFloat = 8

        /// 12pt – Standard buttons, text fields
        static let md: CGFloat = 12

        /// 16pt – Cards, grouped containers
        static let lg: CGFloat = 16

        /// 20pt – Large cards, prominent containers
        static let xl: CGFloat = 20

        /// 24pt – Modal content, large panels
        static let xxl: CGFloat = 24

        /// 32pt – Large decorative containers, hero cards
        static let xxxl: CGFloat = 32

        /// 9999pt – Fully rounded shapes, pill buttons
        static let full: CGFloat = 9999
    }
}

// MARK: - Colors

extension Theme {
    /// Semantic colors. Views should reach for these instead of raw system colors,
    /// so a status means the same color everywhere in the app.
    enum Colors {
        // Status
        /// Done, approved, connected.
        static let success = Color.green
        /// Waiting for someone, needs attention soon.
        static let warning = Color.orange
        /// Overdue, rejected, destructive, errors.
        static let danger = Color.red
        /// Neutral information, started work.
        static let info = Color.blue
        /// Inactive or finished states with no emphasis.
        static let muted = Color.secondary
        /// The app's interactive tint.
        static let accent = Color.accentColor

        // Brand
        /// Decorative brand color for chore icons and charts.
        static let brand = Color.indigo
        /// Secondary decorative color for counters and rankings.
        static let brandSecondary = Color.teal

        // Surfaces
        /// Screen background for grouped layouts.
        static let groupedBackground = Color(.systemGroupedBackground)
        /// Card background placed on `groupedBackground`.
        static let card = Color(.secondarySystemGroupedBackground)
        /// Plain screen background.
        static let background = Color(.systemBackground)
        /// Input fields, icon tiles and other filled controls on `background`.
        static let fill = Color(.secondarySystemBackground)
    }

    /// Opacities used to derive soft backgrounds from a tint color.
    enum Opacity {
        /// Large tinted panels.
        static let panel: Double = 0.09
        /// Badges and icon tiles.
        static let badge: Double = 0.13
    }
}

// MARK: - Sizes

extension Theme {
    enum Size {
        /// Minimum tappable area recommended by the Human Interface Guidelines.
        static let minTapTarget: CGFloat = 44
        /// Height of full-width primary buttons.
        static let primaryButton: CGFloat = 50
        /// Height of large text fields on onboarding screens.
        static let textField: CGFloat = 56
        /// Square icon tile shown at the top of a detail or onboarding screen.
        static let iconTile: CGFloat = 80
        /// Status tile at the leading edge of list rows.
        static let rowTile: CGFloat = 40
    }

    enum AvatarSize {
        /// Overlapping avatars inside a compact row caption.
        static let tiny: CGFloat = 22
        /// Inline avatars in dense list rows.
        static let small: CGFloat = 30
        /// Avatars in person rows.
        static let medium: CGFloat = 42
        /// Profile headers.
        static let large: CGFloat = 104
    }
}
