import Foundation

enum NestStore {
    static let kind = "PetNest.Room"
    static let homeURL = URL(string: "petnest://home")

    enum Failure: Error { case missingGroup }

    #if targetEnvironment(simulator)
    static let takingScreenshots = ProcessInfo.processInfo.arguments.contains("-petnest-screenshots")
    #else
    static let takingScreenshots = false
    #endif

    private static var groupFolder: URL? {
        #if targetEnvironment(simulator)
        guard !takingScreenshots,
              Bundle.main.object(forInfoDictionaryKey: "PetSigningAllowed") as? String == "YES"
        else { return nil }
        #endif
        guard let group = Bundle.main.object(forInfoDictionaryKey: "PetGroupIdentifier") as? String,
              group.hasPrefix("group."), !group.contains("$(") else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    }

    static let localOnly: Bool = {
        #if targetEnvironment(simulator)
        return groupFolder == nil
        #else
        return false
        #endif
    }()

    private static func file() throws -> URL {
        #if targetEnvironment(simulator) && !WIDGET_EXTENSION
        if localOnly {
            if takingScreenshots {
                return FileManager.default.temporaryDirectory.appendingPathComponent("pet-shots.json")
            }
            let folder = try FileManager.default.url(for: .applicationSupportDirectory,
                                                     in: .userDomainMask, appropriateFor: nil, create: true)
            return folder.appendingPathComponent("pet-simulator.json")
        }
        #endif
        guard let folder = groupFolder else { throw Failure.missingGroup }
        return folder.appendingPathComponent("pet-v1.json")
    }

    static func load() throws -> PetState? {
        let path = try file()
        do {
            return try JSONDecoder().decode(PetState.self, from: Data(contentsOf: path))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    #if !WIDGET_EXTENSION
    @MainActor static func save(_ state: PetState) throws {
        try JSONEncoder().encode(state).write(to: file(), options: .atomic)
    }
    #endif
}
