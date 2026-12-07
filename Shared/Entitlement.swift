import Foundation
import Security

struct Entitlement: Codable, Equatable {
    static let legacyTrialDays = 30
    private static let secondsPerDay: TimeInterval = 86_400

    var firstOpen: Date
    var proStartedAt: Date?
    var trialClaimedAt: Date?
    var purchasedPro: Bool
    private(set) var trialDays: Int
    private let createdWithLaunchOffer: Bool

    init(firstOpen: Date, proStartedAt: Date? = nil, trialClaimedAt: Date? = nil,
         purchasedPro: Bool = false, trialDays: Int = 0, createdWithLaunchOffer: Bool = false) {
        self.firstOpen = firstOpen
        self.proStartedAt = proStartedAt
        self.trialClaimedAt = trialClaimedAt
        self.purchasedPro = purchasedPro
        self.trialDays = trialDays
        self.createdWithLaunchOffer = createdWithLaunchOffer
    }

    private enum CodingKeys: String, CodingKey {
        case firstOpen, proStartedAt, trialClaimedAt, purchasedPro, trialDays, createdWithLaunchOffer
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        firstOpen = try values.decode(Date.self, forKey: .firstOpen)
        proStartedAt = try values.decodeIfPresent(Date.self, forKey: .proStartedAt)
        trialClaimedAt = try values.decodeIfPresent(Date.self, forKey: .trialClaimedAt)
        purchasedPro = try values.decode(Bool.self, forKey: .purchasedPro)
        trialDays = try values.decodeIfPresent(Int.self, forKey: .trialDays) ?? Self.legacyTrialDays
        createdWithLaunchOffer = try values.decodeIfPresent(Bool.self, forKey: .createdWithLaunchOffer) ?? false
    }

    var allowsFirstLaunchPaywall: Bool { createdWithLaunchOffer && !purchasedPro && trialDays == 0 }

    var trialStart: Date {
        let localStart = proStartedAt ?? firstOpen
        return min(localStart, trialClaimedAt ?? localStart)
    }
    var trialEnd: Date { trialStart.addingTimeInterval(Double(trialDays) * Self.secondsPerDay) }

    func hasPro(at date: Date, free: Bool = Launch.isFree) -> Bool {
        free || purchasedPro || hasLegacyAccess(at: date)
    }

    private func hasLegacyAccess(at date: Date) -> Bool {
        trialDays > 0 && date >= trialStart && date < trialEnd
    }

    func remainingDays(at date: Date) -> Int {
        guard hasLegacyAccess(at: date) else { return 0 }
        return Int(ceil(trialEnd.timeIntervalSince(date) / Self.secondsPerDay))
    }

    mutating func applyVerifiedTrial(_ originalDate: Date) {
        if trialDays == 0 { trialDays = Self.legacyTrialDays }
        trialClaimedAt = min(trialClaimedAt ?? originalDate, originalDate)
    }

    mutating func applyVerifiedPro(revoked: Bool) {
        purchasedPro = !revoked
    }
}

actor EntitlementVault {
    private var newestRevision = 0
    private let query: [String: String] = [
        kSecClass as String: kSecClassGenericPassword as String,
        kSecAttrService as String: "com.hgsldswk.readtimer.entitlement",
        kSecAttrAccount as String: "paid-state"
    ]

    struct KeychainError: Error { let status: OSStatus }

    private func read() throws -> Entitlement? {
        var request: [String: Any] = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else { throw KeychainError(status: status) }
        return try JSONDecoder().decode(Entitlement.self, from: data)
    }

    func load(at now: Date) throws -> Entitlement {
        if var saved = try read() {
            if saved.proStartedAt == nil {
                saved.proStartedAt = now
                try write(saved)
            }
            return saved
        }
        let value = Entitlement(firstOpen: now, proStartedAt: now, createdWithLaunchOffer: true)
        try write(value)
        return value
    }

    func save(_ value: Entitlement, revision: Int) throws {
        guard revision >= newestRevision else { return }
        newestRevision = revision
        try write(value)
    }

    private func write(_ value: Entitlement) throws {
        let data = try JSONEncoder().encode(value)
        let values = [kSecValueData as String: data] as CFDictionary
        let status = SecItemUpdate(query as CFDictionary, values)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw KeychainError(status: status) }
        var item: [String: Any] = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let inserted = SecItemAdd(item as CFDictionary, nil)
        guard inserted == errSecSuccess else { throw KeychainError(status: inserted) }
    }
}
