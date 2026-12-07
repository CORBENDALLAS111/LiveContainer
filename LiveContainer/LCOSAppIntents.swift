import Foundation
import AppIntents
import UIKit

// Compiled into the main executable so Shortcuts discovers metadata without loading a guest.
@available(iOS 16.0, *)
private enum LCShortcutCatalog {
    static func read() -> [String: Any] {
        let home = getenv("LC_HOME_PATH").map { String(cString: $0) } ?? NSHomeDirectory()
        let url = URL(fileURLWithPath: home).appendingPathComponent("Documents/LCOSAutomations.json")
        guard let data = try? Data(contentsOf: url), data.count <= 512_000,
              let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              value["version"] as? Int == 1 else { return [:] }
        return value
    }
    static func url(app: String, profile: String? = nil) throws -> URL {
        guard !app.isEmpty, app == (app as NSString).lastPathComponent else { throw CocoaError(.fileReadCorruptFile) }
        var components = URLComponents()
        components.scheme = read()["scheme"] as? String ?? "livecontainer"
        components.host = "livecontainer-launch"
        components.queryItems = [.init(name: "bundle-name", value: app)]
        if let profile { components.queryItems?.append(.init(name: "automation", value: profile)) }
        guard let url = components.url else { throw CocoaError(.fileReadCorruptFile) }
        return url
    }
}

@available(iOS 16.0, *)
struct LCShortcutApp: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Container app"
    static var defaultQuery = LCShortcutAppQuery()
    var id: String
    var name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}
@available(iOS 16.0, *)
struct LCShortcutAppQuery: EntityStringQuery {
    func suggestedEntities() async throws -> [LCShortcutApp] {
        (LCShortcutCatalog.read()["apps"] as? [[String: Any]] ?? []).compactMap {
            guard let id = $0["id"] as? String, let name = $0["name"] as? String else { return nil }
            return LCShortcutApp(id: id, name: name)
        }
    }
    func entities(for identifiers: [String]) async throws -> [LCShortcutApp] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }
    func entities(matching string: String) async throws -> [LCShortcutApp] {
        try await suggestedEntities().filter { $0.name.localizedCaseInsensitiveContains(string) }
    }
}
@available(iOS 16.0, *)
struct LCShortcutProfile: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Automation"
    static var defaultQuery = LCShortcutProfileQuery()
    var id: String
    var name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}
@available(iOS 16.0, *)
struct LCShortcutProfileQuery: EntityStringQuery {
    func suggestedEntities() async throws -> [LCShortcutProfile] {
        (LCShortcutCatalog.read()["profiles"] as? [[String: Any]] ?? []).compactMap {
            guard let id = $0["id"] as? String, let name = $0["name"] as? String else { return nil }
            return LCShortcutProfile(id: id, name: name)
        }
    }
    func entities(for identifiers: [String]) async throws -> [LCShortcutProfile] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }
    func entities(matching string: String) async throws -> [LCShortcutProfile] {
        try await suggestedEntities().filter { $0.name.localizedCaseInsensitiveContains(string) }
    }
}
@available(iOS 16.0, *)
struct LCLaunchGuestIntent: AppIntent {
    static var title: LocalizedStringResource = "Launch container app"
    static var description = IntentDescription("Launch an installed LiveContainer app using its usual authentication and JIT settings.")
    @Parameter(title: "App") var app: LCShortcutApp
    static var openAppWhenRun: Bool = true
    static var parameterSummary: some ParameterSummary { Summary("Launch \(\.$app)") }
    @MainActor func perform() async throws -> some IntentResult {
        guard await UIApplication.shared.open(try LCShortcutCatalog.url(app: app.id)) else { throw LCShortcutError.cannotOpen }
        return .result()
    }
}
@available(iOS 16.0, *)
struct LCRunAutomationIntent: AppIntent {
    static var title: LocalizedStringResource = "Run container automation"
    static var description = IntentDescription("Run a saved foreground scenario. Enable scenarios in LiveContainer Settings first.")
    @Parameter(title: "Automation") var automation: LCShortcutProfile
    static var openAppWhenRun: Bool = true
    static var parameterSummary: some ParameterSummary { Summary("Run \(\.$automation)") }
    @MainActor func perform() async throws -> some IntentResult {
        let catalog = LCShortcutCatalog.read()
        guard catalog["enabled"] as? Bool == true,
              let profile = (catalog["profiles"] as? [[String: Any]])?.first(where: { $0["id"] as? String == automation.id }),
              let app = profile["app"] as? String else { throw LCShortcutError.unavailable }
        guard await UIApplication.shared.open(try LCShortcutCatalog.url(app: app, profile: automation.id)) else { throw LCShortcutError.unavailable }
        return .result()
    }
}
@available(iOS 16.0, *)
enum LCShortcutError: Error, CustomLocalizedStringResourceConvertible {
    case unavailable
    case cannotOpen
    case workspaceUnavailable
    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .unavailable: "Enable automations in LiveContainer Settings and check that the scenario still exists."
        case .cannotOpen: "LiveContainer could not open the launch link. Open the app once and try again."
        case .workspaceUnavailable: "This workspace is unavailable. Save a workspace in LifeContainer+ on your iPad."
        }
    }
}

@available(iOS 16.0, *)
struct LCShortcutWorkspace: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Workspace"
    static var defaultQuery = LCShortcutWorkspaceQuery()
    var id: String
    var name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

@available(iOS 16.0, *)
struct LCShortcutWorkspaceQuery: EntityStringQuery {
    func suggestedEntities() async throws -> [LCShortcutWorkspace] {
        let home = getenv("LC_HOME_PATH").map { String(cString: $0) } ?? NSHomeDirectory()
        let url = URL(fileURLWithPath: home).appendingPathComponent("Documents/LCOSWorkspaces.json")
        guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size]) as? NSNumber,
              size.intValue <= 256_000, let data = try? Data(contentsOf: url),
              let file = try? JSONSerialization.jsonObject(with: data) as? [String: Any], file["version"] as? Int == 1,
              let rows = file["workspaces"] as? [[String: Any]] else { return [] }
        return rows.prefix(50).compactMap { row in
            guard let id = row["id"] as? String, UUID(uuidString: id) != nil,
                  let name = row["name"] as? String, !name.isEmpty else { return nil }
            return LCShortcutWorkspace(id: id, name: name)
        }
    }

    func entities(for identifiers: [String]) async throws -> [LCShortcutWorkspace] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [LCShortcutWorkspace] {
        try await suggestedEntities().filter { $0.name.localizedCaseInsensitiveContains(string) }
    }
}

@available(iOS 16.0, *)
struct LCOpenWorkspaceIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Workspace"
    static var description = IntentDescription("Open a saved LifeContainer+ workspace on iPad.")
    static var openAppWhenRun = true
    @Parameter(title: "Workspace") var workspace: LCShortcutWorkspace
    static var parameterSummary: some ParameterSummary { Summary("Open \(\.$workspace)") }

    @MainActor func perform() async throws -> some IntentResult {
        guard UIDevice.current.userInterfaceIdiom == .pad,
              try await !LCShortcutWorkspaceQuery().entities(for: [workspace.id]).isEmpty else {
            throw LCShortcutError.workspaceUnavailable
        }
        var link = URLComponents()
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]]
        link.scheme = (types?.first?["CFBundleURLSchemes"] as? [String])?.first ?? "livecontainer"
        link.host = "open-workspace"
        link.queryItems = [URLQueryItem(name: "id", value: workspace.id)]
        guard let url = link.url, await UIApplication.shared.open(url) else { throw LCShortcutError.cannotOpen }
        return .result()
    }
}
@available(iOS 16.0, *)
struct LCOSAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LCLaunchGuestIntent(), phrases: ["Launch an app in \(.applicationName)"], shortTitle: "Launch App", systemImageName: "app.badge")
        AppShortcut(intent: LCRunAutomationIntent(), phrases: ["Run an automation in \(.applicationName)"], shortTitle: "Run Automation", systemImageName: "play.rectangle")
        AppShortcut(intent: LCOpenWorkspaceIntent(), phrases: ["Open a workspace in \(.applicationName)"], shortTitle: "Open Workspace", systemImageName: "rectangle.split.2x1")
    }
}
