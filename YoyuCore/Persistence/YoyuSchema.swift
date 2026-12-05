import Foundation
import SwiftData

@Model
public final class StoredYoyuState {
    @Attribute(.unique) public var singletonKey: String
    public var payloadData: Data
    public var updatedAt: Date

    public init(singletonKey: String = "default", payloadData: Data, updatedAt: Date = Date()) {
        self.singletonKey = singletonKey
        self.payloadData = payloadData
        self.updatedAt = updatedAt
    }
}

public enum YoyuSchema {
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema([StoredYoyuState.self])
        if inMemory {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            return try ModelContainer(for: schema, configurations: [config])
        }

        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dbDir = appSupport
            .appendingPathComponent("YOYU", isDirectory: true)
            .appendingPathComponent("Database", isDirectory: true)
        try FileManager.default.createDirectory(at: dbDir, withIntermediateDirectories: true)
        let storeURL = dbDir.appendingPathComponent("Yoyu.store")
        let config = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
