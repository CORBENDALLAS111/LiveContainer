import Foundation

struct LCWorkspace: Codable, Equatable, Identifiable {
    struct Pane: Codable, Equatable {
        var bundle: String
        var container: String?
    }

    var id = UUID()
    var name: String
    var panes: [Pane]
    var mode: Int
    var fraction = 0.5
    var secondary = 0.5

    var isValid: Bool {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 60, (2...3).contains(panes.count),
              panes.count == 2 ? mode == 1 : (2...3).contains(mode),
              (0.28...0.72).contains(fraction), (0.28...0.72).contains(secondary) else { return false }
        return panes.allSatisfy { pane in
            Self.isPathComponent(pane.bundle) && (pane.container.map(Self.isPathComponent) ?? true)
        } && panes.enumerated().allSatisfy { index, pane in
            !panes.prefix(index).contains { $0 == pane || ($0.bundle == pane.bundle && ($0.container == nil || pane.container == nil)) }
        }
    }

    private static func isPathComponent(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 255 && value != "." && value != ".." &&
            !value.contains("/") && !value.contains("\\") && !value.contains("\0")
    }
}

struct LCWorkspaceLibrary: Codable {
    var version = 1
    var workspaces: [LCWorkspace] = []
    var last: LCWorkspace?

    static var url: URL {
        let home = getenv("LC_HOME_PATH").map { String(cString: $0) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home).appendingPathComponent("Documents/LCOSWorkspaces.json")
    }

    static func load(from url: URL = Self.url) -> Self {
        guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size]) as? NSNumber,
              size.intValue <= 256_000, let data = try? Data(contentsOf: url),
              var library = try? JSONDecoder().decode(Self.self, from: data), library.version == 1 else { return .init() }
        var seen = Set<UUID>()
        library.workspaces = Array(library.workspaces.filter { $0.isValid && seen.insert($0.id).inserted }.prefix(50))
        if library.last?.isValid != true { library.last = nil }
        return library
    }

    func save(to url: URL = Self.url) throws {
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
