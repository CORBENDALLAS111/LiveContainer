import SwiftUI

@available(iOS 16.0, *)
@MainActor
@objc(LifeWorkspaceController)
final class LifeWorkspaceController: NSObject, ObservableObject {
    static let shared = LifeWorkspaceController()
    @Published private(set) var library = LCWorkspaceLibrary.load()
    @Published private(set) var opening: UUID?
    @Published var errorMessage: String?

    static func canUse(_ app: LCAppModel) -> Bool {
        !app.appInfo.isLocked && !app.appInfo.isHidden && !app.appInfo.is32bit &&
            app.appInfo.defaultClassicMode == 0 && app.appInfo.relativeBundlePath != nil
    }

    func save(_ workspace: LCWorkspace) {
        guard workspace.isValid else { errorMessage = "life.workspace.invalid".loc; return }
        var next = library
        if let index = next.workspaces.firstIndex(where: { $0.id == workspace.id }) {
            next.workspaces[index] = workspace
        } else {
            guard next.workspaces.count < 50 else { errorMessage = "life.workspace.limit".loc; return }
            next.workspaces.append(workspace)
        }
        persist(next)
    }

    func remove(_ workspace: LCWorkspace) {
        var next = library
        next.workspaces.removeAll { $0.id == workspace.id }
        persist(next)
    }

    private func persist(_ next: LCWorkspaceLibrary) {
        do {
            try next.save()
            library = next
        } catch { errorMessage = error.localizedDescription }
    }

    private func remember(_ workspace: LCWorkspace) {
        guard workspace.isValid else { return }
        var next = library
        next.last = workspace
        persist(next)
    }

    private static func workspace(from snapshot: NSDictionary, name: String) -> LCWorkspace? {
        guard let rows = snapshot["panes"] as? [[String: String]], let mode = snapshot["mode"] as? Int,
              let fraction = snapshot["fraction"] as? Double, let secondary = snapshot["secondary"] as? Double else { return nil }
        let panes = rows.compactMap { row -> LCWorkspace.Pane? in
            guard let bundle = row["bundle"], bundle != "builtinSideStore",
                  let app = DataManager.shared.model.apps.first(where: { $0.appInfo.relativeBundlePath == bundle }), canUse(app) else { return nil }
            return LCWorkspace.Pane(bundle: bundle, container: row["container"])
        }
        guard panes.count == rows.count else { return nil }
        let workspace = LCWorkspace(name: name, panes: panes, mode: mode, fraction: fraction, secondary: secondary)
        return workspace.isValid ? workspace : nil
    }

    @objc(rememberSnapshot:)
    static func rememberSnapshot(_ snapshot: NSDictionary) {
        let controller = shared
        guard controller.opening == nil,
              let workspace = workspace(from: snapshot, name: "life.workspace.last".loc),
              controller.library.last?.panes != workspace.panes || controller.library.last?.mode != workspace.mode ||
                controller.library.last?.fraction != workspace.fraction || controller.library.last?.secondary != workspace.secondary else { return }
        controller.remember(workspace)
    }

    @objc(promptToSaveSnapshot:from:)
    static func promptToSaveSnapshot(_ snapshot: NSDictionary, from presenter: UIViewController?) {
        guard let presenter, let draft = workspace(from: snapshot, name: "life.workspace.last".loc) else { return }
        let alert = UIAlertController(title: "life.workspace.saveCurrent".loc, message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "life.workspace.name".loc; $0.autocapitalizationType = .sentences }
        alert.addAction(UIAlertAction(title: "lc.common.cancel".loc, style: .cancel))
        alert.addAction(UIAlertAction(title: "life.workspace.save".loc, style: .default) { [weak alert] _ in
            var workspace = draft
            workspace.name = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            shared.save(workspace)
        })
        presenter.present(alert, animated: true)
    }

    func open(_ workspace: LCWorkspace, apps: [LCAppModel], delegate: LCAppModelDelegate) async {
        guard UIDevice.current.userInterfaceIdiom == .pad, workspace.isValid, opening == nil else { return }
        guard UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows).contains(where: \.isKeyWindow) else {
            errorMessage = "life.workspace.launchUnavailable".loc
            return
        }
        let host = MultitaskDockManager.shared.windowHostingView
        opening = workspace.id
        errorMessage = nil
        var resolved = workspace
        for index in resolved.panes.indices where resolved.panes[index].container == nil {
            let app = apps.first { $0.appInfo.relativeBundlePath == resolved.panes[index].bundle }
            resolved.panes[index].container = app?.uiSelectedContainer?.folderName
        }
        guard resolved.isValid else { opening = nil; errorMessage = "life.workspace.invalid".loc; return }
        let panes: [[String: String]] = resolved.panes.map { pane in
            var values = ["bundle": pane.bundle]
            values["container"] = pane.container
            return values
        }
        host.beginSavedWorkspace(mode: resolved.mode, fraction: resolved.fraction, secondary: resolved.secondary, panes: panes)
        var failures: [String] = []
        var started = 0
        defer {
            host.finishSavedWorkspace()
            opening = nil
            if started > 0 { remember(resolved) }
            if !failures.isEmpty { errorMessage = failures.joined(separator: "\n") }
        }
        await Task.yield()
        for (index, pane) in resolved.panes.enumerated() {
            guard let app = apps.first(where: { $0.appInfo.relativeBundlePath == pane.bundle }), Self.canUse(app) else {
                failures.append("\(pane.bundle): \("life.workspace.incompatible".loc)")
                continue
            }
            do {
                if !host.containsWorkspaceWindow(bundle: pane.bundle, container: pane.container) {
                    let oldDelegate = app.delegate
                    let oldContainer = app.uiSelectedContainer
                    app.delegate = delegate
                    defer { app.delegate = oldDelegate; if let oldContainer { app.uiSelectedContainer = oldContainer } }
                    try await app.runApp(multitask: true, containerFolderName: pane.container, inWorkspace: true)
                    guard host.containsWorkspaceWindow(bundle: pane.bundle, container: pane.container) else {
                        throw "life.workspace.launchUnavailable".loc
                    }
                    resolved.panes[index].container = app.uiSelectedContainer?.folderName
                    if let container = resolved.panes[index].container { host.updateSavedWorkspaceContainer(container, at: index) }
                }
                started += 1
                host.revealSavedWorkspace()
            } catch { failures.append("\(app.displayName): \(error.localizedDescription)") }
        }
    }
}
