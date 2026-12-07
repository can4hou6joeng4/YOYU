import Foundation
import Security

/// Saves and loads user-uploaded or generated item/wish thumbnails directly inside local app storage.
public enum LocalThumbnailStore {
    private static func thumbnailsDirectory() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = appSupport
            .appendingPathComponent("YOYU", isDirectory: true)
            .appendingPathComponent("Thumbnails", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static func saveImageData(_ data: Data, preferredExtension: String = "jpg") -> String? {
        guard let dir = thumbnailsDirectory() else { return nil }
        let fileName = "\(UUID().uuidString).\(preferredExtension)"
        let url = dir.appendingPathComponent(fileName)
        do {
            try data.write(to: url, options: .atomic)
            return fileName
        } catch {
            return nil
        }
    }

    public static func fileURL(for fileName: String?) -> URL? {
        guard let fileName, !fileName.isEmpty, let dir = thumbnailsDirectory() else { return nil }
        let url = dir.appendingPathComponent(fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public static func loadImageData(fileName: String?) -> Data? {
        guard let url = fileURL(for: fileName) else { return nil }
        return try? Data(contentsOf: url)
    }

    public static func delete(fileName: String?) {
        guard let url = fileURL(for: fileName) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    public static func clearAll() {
        guard let dir = thumbnailsDirectory() else { return }
        let urls = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

/// Persists the lightweight 2x2 Today Widget payload across App Group containers (when provisioned),
/// shared Keychain access groups (for UDID/distribution certs with Keychain Sharing enabled),
/// and local Application Support fallback for simulator/tests.
public enum WidgetSnapshotStore {
    public static let appGroupIdentifier = "group.cn.bobochang.yoyu"
    private static let keychainService = "cn.bobochang.yoyu.widget"
    private static let keychainAccount = "today-payload"

    private struct ProvisioningEntitlements {
        var applicationGroups: [String] = []
        var keychainAccessGroups: [String] = []
        var teamIdentifier: String?
    }

    private static func readProvisioningEntitlements() -> ProvisioningEntitlements {
        var candidateURLs: [URL] = []
        if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision") {
            candidateURLs.append(url)
        }
        // When running inside YoyuWidgets.appex, inspect parent Yoyu.app/embedded.mobileprovision too
        let parentAppURL = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("embedded.mobileprovision")
        if FileManager.default.fileExists(atPath: parentAppURL.path) {
            candidateURLs.append(parentAppURL)
        }

        var merged = ProvisioningEntitlements()
        for url in candidateURLs {
            guard let raw = try? Data(contentsOf: url),
                  let startRange = raw.range(of: Data("<plist".utf8)),
                  let endRange = raw.range(of: Data("</plist>".utf8), options: [], in: startRange.lowerBound..<raw.endIndex) else {
                continue
            }
            let plistData = raw[startRange.lowerBound..<endRange.upperBound]
            guard let plist = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any],
                  let entitlements = plist["Entitlements"] as? [String: Any] else {
                continue
            }
            let groups = (entitlements["com.apple.security.application-groups"] as? [String]) ?? []
            let keychainGroups = (entitlements["keychain-access-groups"] as? [String]) ?? []
            let teamFromField = entitlements["com.apple.developer.team-identifier"] as? String
            let appId = entitlements["application-identifier"] as? String
            let teamFromAppId = appId?.split(separator: ".").first.map(String.init)
            for g in groups where !merged.applicationGroups.contains(g) {
                merged.applicationGroups.append(g)
            }
            for k in keychainGroups where !merged.keychainAccessGroups.contains(k) {
                merged.keychainAccessGroups.append(k)
            }
            if merged.teamIdentifier == nil {
                merged.teamIdentifier = teamFromField ?? teamFromAppId
            }
        }

        return merged
    }

    private static func resolvedAppGroupDirectories(from prov: ProvisioningEntitlements) -> [(id: String, url: URL)] {
        var ids: [String] = [appGroupIdentifier]
        for group in prov.applicationGroups where !group.isEmpty && group != "*" && !ids.contains(group) {
            ids.append(group)
        }
        var results: [(String, URL)] = []
        for id in ids {
            if let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) {
                let dir = base.appendingPathComponent("YOYU", isDirectory: true)
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                results.append((id, dir))
            }
        }
        return results
    }

    private static func resolvedKeychainAccessGroups(from prov: ProvisioningEntitlements) -> [String] {
        var groups: [String] = []
        for entry in prov.keychainAccessGroups {
            if entry.hasSuffix(".*") {
                let prefix = String(entry.dropLast(1)) // keeps trailing "."
                let shared = "\(prefix)cn.bobochang.yoyu.widget"
                if !groups.contains(shared) { groups.append(shared) }
            } else if !entry.isEmpty && !entry.hasSuffix(".widgets") && !groups.contains(entry) {
                groups.append(entry)
            }
        }
        if let team = prov.teamIdentifier, !team.isEmpty {
            let candidate = "\(team).cn.bobochang.yoyu.widget"
            if !groups.contains(candidate) { groups.append(candidate) }
        }
        return groups
    }

    @discardableResult
    private static func writeKeychainData(_ data: Data, account: String, accessGroup: String) -> OSStatus {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: keychainService,
            kSecAttrAccount: account,
            kSecAttrAccessGroup: accessGroup
        ]
        let attributes: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return errSecSuccess
        }
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData] = data
            addQuery[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
            return SecItemAdd(addQuery as CFDictionary, nil)
        }
        return updateStatus
    }

    private static func readKeychainData(account: String, accessGroup: String) -> Data? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: keychainService,
            kSecAttrAccount: account,
            kSecAttrAccessGroup: accessGroup,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return data
    }

    fileprivate static func writeSharedBlob(_ data: Data, fileName: String, account: String) {
        let prov = readProvisioningEntitlements()

        for (_, dir) in resolvedAppGroupDirectories(from: prov) {
            let file = dir.appendingPathComponent(fileName)
            try? data.write(to: file, options: .atomic)
        }

        for group in resolvedKeychainAccessGroups(from: prov) {
            if writeKeychainData(data, account: account, accessGroup: group) == errSecSuccess {
                break
            }
        }

        if let appSupportDir = localFallbackDirectoryURL() {
            let file = appSupportDir.appendingPathComponent(fileName)
            try? data.write(to: file, options: .atomic)
        }
    }

    fileprivate static func readSharedBlobs(fileName: String, account: String) -> [Data] {
        let prov = readProvisioningEntitlements()
        var blobs: [Data] = []

        for (_, dir) in resolvedAppGroupDirectories(from: prov) {
            let file = dir.appendingPathComponent(fileName)
            if let data = try? Data(contentsOf: file) {
                blobs.append(data)
            }
        }

        for group in resolvedKeychainAccessGroups(from: prov) {
            if let data = readKeychainData(account: account, accessGroup: group) {
                blobs.append(data)
            }
        }

        if let appSupportDir = localFallbackDirectoryURL() {
            let file = appSupportDir.appendingPathComponent(fileName)
            if let data = try? Data(contentsOf: file) {
                blobs.append(data)
            }
        }

        return blobs
    }

    private static func localFallbackDirectoryURL() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = appSupport.appendingPathComponent("YOYU", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private struct WidgetStateEnvelope: Codable {
        var updatedAt: Date
        var state: YoyuState?
    }

    private static let stateFileName = "today-widget-state.json"
    private static let stateKeychainAccount = "today-widget-state"

    private static func compactStateForWidget(_ state: YoyuState) -> YoyuState {
        let dayStart = BudgetCalendar().startOfDay(state.cycle.dailyAnchorDate)
        var compact = state
        compact.records = state.records.filter { $0.createdAt >= dayStart }
        return compact
    }

    public static func write(_ payload: YoyuWidgetPayload, state: YoyuState? = nil) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(payload) {
            writeSharedBlob(data, fileName: "today-widget.json", account: keychainAccount)
        }
        let envelope = WidgetStateEnvelope(
            updatedAt: payload.updatedAt,
            state: state.map(compactStateForWidget)
        )
        if let stateData = try? encoder.encode(envelope) {
            writeSharedBlob(stateData, fileName: stateFileName, account: stateKeychainAccount)
        }
    }

    public static func readState(matchingUpdatedAt updatedAt: Date? = nil) -> YoyuState? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let candidates = readSharedBlobs(fileName: stateFileName, account: stateKeychainAccount)
            .compactMap { try? decoder.decode(WidgetStateEnvelope.self, from: $0) }
        guard let latest = candidates.max(by: { $0.updatedAt < $1.updatedAt }) else {
            return nil
        }
        if let updatedAt, latest.updatedAt < updatedAt {
            return nil
        }
        return latest.state
    }

    public static func read() -> YoyuWidgetPayload {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let candidates = readSharedBlobs(fileName: "today-widget.json", account: keychainAccount)
            .compactMap { try? decoder.decode(YoyuWidgetPayload.self, from: $0) }

        if let latest = candidates.sorted(by: { lhs, rhs in
            if lhs.updatedAt != rhs.updatedAt {
                return lhs.updatedAt > rhs.updatedAt
            }
            return lhs.isConfigured && !rhs.isConfigured
        }).first {
            return latest
        }

        return YoyuWidgetPayload(
            isConfigured: false,
            todayAvailableCents: 0,
            daysUntilPayday: 1,
            remainingRatio: 0,
            displayState: .unconfigured
        )
    }

    public static func diagnosticSummary() -> String {
        let prov = readProvisioningEntitlements()
        let activeGroups = resolvedAppGroupDirectories(from: prov)
        if let firstGroup = activeGroups.first {
            return "AppGroup 已连通 (\(firstGroup.id))"
        }
        let keychainGroups = resolvedKeychainAccessGroups(from: prov)
        if let firstKC = keychainGroups.first {
            let probeData = Data("probe".utf8)
            if readKeychainData(account: keychainAccount, accessGroup: firstKC) != nil {
                return "Keychain 已互通 (\(firstKC))"
            }
            let testQuery: [CFString: Any] = [
                kSecClass: kSecClassGenericPassword,
                kSecAttrService: "cn.bobochang.yoyu.probe",
                kSecAttrAccount: "check",
                kSecAttrAccessGroup: firstKC
            ]
            SecItemDelete(testQuery as CFDictionary)
            var addQ = testQuery
            addQ[kSecValueData] = probeData
            let addStatus = SecItemAdd(addQ as CFDictionary, nil)
            if addStatus == errSecSuccess {
                SecItemDelete(testQuery as CFDictionary)
                return "Keychain 共享已连通 (\(firstKC))"
            }
            let provGroups = prov.applicationGroups.isEmpty ? "无" : prov.applicationGroups.joined(separator: ",")
            return "沙盒隔离 (描述文件Group:\(provGroups) · KC:\(addStatus))"
        }
        let provGroups = prov.applicationGroups.isEmpty ? "无" : prov.applicationGroups.joined(separator: ",")
        return "本地沙盒回退 (描述文件Group:\(provGroups))"
    }
}

/// Manages 4x2 interactive widget keypad draft text & queued quick entries across the exact same
/// shared App Group / Keychain channel used by `WidgetSnapshotStore`.
public enum WidgetQuickEntryStore {
    private static let fileName = "widget-quick-entry.json"
    private static let account = "widget-quick-entry"

    public static func loadState() -> WidgetQuickEntryState {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let candidates = WidgetSnapshotStore
            .readSharedBlobs(fileName: fileName, account: account)
            .compactMap { try? decoder.decode(WidgetQuickEntryState.self, from: $0) }
        return candidates.max(by: { $0.updatedAt < $1.updatedAt }) ?? WidgetQuickEntryState()
    }

    public static func saveState(_ state: WidgetQuickEntryState) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(state) else { return }
        WidgetSnapshotStore.writeSharedBlob(data, fileName: fileName, account: account)
    }

    @discardableResult
    public static func applyKey(_ key: String, now: Date = Date()) -> WidgetQuickEntryState {
        var state = loadState()
        state.draftText = NumericAmountInput.apply(key: key, to: state.draftText)
        state.updatedAt = now
        saveState(state)
        return state
    }

    @discardableResult
    public static func commitDraft(now: Date = Date()) -> PendingWidgetEntry? {
        var state = loadState()
        let cents = NumericAmountInput.cents(from: state.draftText)
        guard cents > 0 else { return nil }
        let entry = PendingWidgetEntry(amountCents: cents, createdAt: now)
        state.draftText = ""
        state.pendingEntries.append(entry)
        state.updatedAt = now
        saveState(state)
        return entry
    }

    public static func markConsumed(ids: [UUID], now: Date = Date()) {
        guard !ids.isEmpty else { return }
        let idSet = Set(ids)
        var state = loadState()
        let filtered = state.pendingEntries.filter { !idSet.contains($0.id) }
        guard filtered.count != state.pendingEntries.count else { return }
        state.pendingEntries = filtered
        state.updatedAt = now
        saveState(state)
    }

    public static func clearDraft(now: Date = Date()) {
        var state = loadState()
        guard !state.draftText.isEmpty else { return }
        state.draftText = ""
        state.updatedAt = now
        saveState(state)
    }

    public static func clearAll(now: Date = Date()) {
        saveState(WidgetQuickEntryState(draftText: "", pendingEntries: [], updatedAt: now))
    }

    public static func effectiveSnapshot(
        calendar: BudgetCalendar = BudgetCalendar(),
        now: Date = Date()
    ) -> (payload: YoyuWidgetPayload, quickState: WidgetQuickEntryState) {
        let base = WidgetSnapshotStore.read()
        let quick = loadState()

        if let sharedState = WidgetSnapshotStore.readState(matchingUpdatedAt: base.updatedAt) {
            let resolver = BudgetResolver(calendar: calendar)
            let reconciled = resolver.reconcileWidgetEntries(
                sharedState,
                pendingEntries: quick.pendingEntries,
                now: now
            )
            return (reconciled.resolution.snapshot.widgetPayload, quick)
        }

        guard base.isConfigured, base.displayState != .pending else {
            return (base, quick)
        }

        var adjusted = base
        let elapsedDays = max(0, calendar.calendarDays(from: base.updatedAt, to: now))
        if elapsedDays > 0 {
            adjusted.daysUntilPayday = max(1, base.daysUntilPayday - elapsedDays)
        }

        let todayStart = calendar.startOfDay(now)
        let pendingCents = quick.pendingEntries
            .filter { $0.createdAt >= todayStart }
            .reduce(0) { $0 + $1.amountCents }

        guard pendingCents > 0 else {
            return (adjusted, quick)
        }

        adjusted.todayAvailableCents = base.todayAvailableCents - pendingCents
        if base.freeBaselineCents > 0 {
            adjusted.remainingRatio = min(
                1.0,
                max(0.0, Double(adjusted.todayAvailableCents) / Double(base.freeBaselineCents))
            )
        } else {
            adjusted.remainingRatio = 0
        }
        if base.displayState != .zeroBalance && adjusted.todayAvailableCents < 0 {
            adjusted.displayState = .overspent
        }
        return (adjusted, quick)
    }
}
