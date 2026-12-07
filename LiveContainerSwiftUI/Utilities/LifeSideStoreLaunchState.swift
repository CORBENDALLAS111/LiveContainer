import SwiftUI

@MainActor
final class LifeSideStoreLaunchState: ObservableObject {
    static let shared = LifeSideStoreLaunchState()
    @Published private(set) var isLaunching = false
    @Published var errorMessage: String?
    private var model: LCAppModel?

    func launch(delegate: LCAppModelDelegate?, url: String?) async {
        guard !isLaunching else { return }
        isLaunching = true; errorMessage = nil
        defer { isLaunching = false; model?.delegate = nil }
        await Task.yield()
        let app = model ?? LCAppModel(appInfo: BuiltInSideStoreAppInfo.shared)
        model = app; app.delegate = delegate
        do {
            // Reuse a running guest window instead of interrupting the workspace.
            let multitask: Bool? = MultitaskManager.isMultitasking() ? true : nil
            try await app.runApp(multitask: multitask, bundleIdOverride: "builtinSideStore", urlStr: url)
        } catch { errorMessage = error.localizedDescription }
    }
}
