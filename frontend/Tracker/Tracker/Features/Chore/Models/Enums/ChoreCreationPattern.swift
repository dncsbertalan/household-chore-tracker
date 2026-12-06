//
//  ChoreCreationPattern.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 19..
//

import Foundation

nonisolated enum ChoreCreationPattern: String, Codable, CaseIterable, Identifiable {
    case once = "ONCE"
    case fixed = "FIXED"
    case afterCompletion = "AFTER_COMPLETION"
    case onDemand = "ON_DEMAND"
    
    var id: String { rawValue }
    
    var label: String {
        switch self {
        case .once: String(localized: "Just once")
        case .fixed: String(localized: "On a schedule")
        case .afterCompletion: String(localized: "After the last completion")
        case .onDemand: String(localized: "Whenever needed")
        }
    }
    
    var isRecurring: Bool { self == .fixed || self == .afterCompletion }
}
