import Foundation

enum PremiumFeature: String, CaseIterable {
    case fullHistory, weeklyStats, csv, weekCard, milestoneCard
    case goalEdit, goalImport, goalShare, theme, extraReminder
}

struct PremiumSamples {
    private(set) var used: Set<PremiumFeature>
    private var pending: Set<PremiumFeature> = []

    init(usedIDs: [String]) {
        used = Set(usedIDs.compactMap(PremiumFeature.init(rawValue:)))
    }

    func available(_ feature: PremiumFeature) -> Bool {
        !used.contains(feature)
    }

    mutating func begin(_ feature: PremiumFeature) -> Bool {
        guard available(feature) else { return false }
        return pending.insert(feature).inserted
    }

    mutating func finish(_ feature: PremiumFeature, succeeded: Bool) {
        guard pending.remove(feature) != nil, succeeded else { return }
        used.insert(feature)
    }
}

enum FreeReading {
    static let newBookLimit = 1
    static let legacyBookLimit = 5
    static let lastLooseBuild = 310
    static var looseLimit: Bool?
    static var bookLimit: Int { looseLimit == false ? newBookLimit : legacyBookLimit }

    static func isLooseUser(originalAppVersion: String?) -> Bool? {
        guard let raw = originalAppVersion else { return nil }
        guard let build = Int(raw.trimmingCharacters(in: .whitespaces)) else { return true }
        return build <= lastLooseBuild
    }
    static let historyDays = 14

    static func canAddBook(count: Int, hasPro: Bool) -> Bool {
        hasPro || count < bookLimit
    }

    static func historyRange(today: ReadingDay) -> ClosedRange<ReadingDay> {
        today.adding(days: 1 - historyDays)...today
    }
}
