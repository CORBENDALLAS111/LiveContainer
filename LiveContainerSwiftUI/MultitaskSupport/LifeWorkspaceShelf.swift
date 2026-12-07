import SwiftUI

@available(iOS 16.0, *)
struct LifeWorkspaceShelf: View {
    let apps: [LCAppModel]
    let delegate: LCAppModelDelegate
    @ObservedObject private var controller = LifeWorkspaceController.shared
    @AppStorage("LifeWorkspaceOfferResume", store: LCUtils.appGroupUserDefault) private var offerResume = true
    @State private var draft: LCWorkspace?
    @State private var removal: LCWorkspace?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                if offerResume, let last = controller.library.last {
                    launchChip(last, title: "life.workspace.resume".loc, image: "arrow.clockwise")
                }
                ForEach(controller.library.workspaces) { workspace in
                    launchChip(workspace, title: workspace.name, image: symbol(workspace.mode))
                        .contextMenu {
                            Button { draft = workspace } label: { Label("life.workspace.edit".loc, systemImage: "slider.horizontal.3") }
                            Button(role: .destructive) { removal = workspace } label: { Label("lc.common.delete".loc, systemImage: "trash") }
                        }
                }
                Button {
                    draft = LCWorkspace(name: "", panes: [], mode: 1)
                } label: {
                    Label("life.workspace.new".loc, systemImage: "plus.rectangle.on.rectangle")
                        .font(.subheadline.weight(.medium)).frame(minHeight: 44).padding(.horizontal, 14)
                        .lcGlass(in: Capsule(), interactive: true)
                }.buttonStyle(.plain).disabled(controller.opening != nil)
            }
            .padding(.horizontal, 20).padding(.vertical, 4)
        }
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84), value: controller.library.workspaces.map(\.id))
        .sheet(item: $draft) { item in
            LifeWorkspaceEditor(workspace: item, apps: apps.filter(LifeWorkspaceController.canUse), save: controller.save)
        }
        .confirmationDialog("life.workspace.delete".loc, isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }), presenting: removal) { workspace in
            Button("lc.common.delete".loc, role: .destructive) { controller.remove(workspace) }
        }
        .alert("lc.common.error".loc, isPresented: Binding(get: { controller.errorMessage != nil }, set: { if !$0 { controller.errorMessage = nil } })) {
            Button("lc.common.ok".loc, role: .cancel) { controller.errorMessage = nil }
        } message: { Text(controller.errorMessage ?? "") }
    }

    private func launchChip(_ workspace: LCWorkspace, title: String, image: String) -> some View {
        Button {
            Task { await controller.open(workspace, apps: apps, delegate: delegate) }
        } label: {
            HStack(spacing: 8) {
                if controller.opening == workspace.id { ProgressView().controlSize(.small) }
                else { Image(systemName: image) }
                Text(title).lineLimit(1)
            }
            .font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(minHeight: 44)
            .lcGlass(in: Capsule(), interactive: true)
        }.buttonStyle(.plain).disabled(controller.opening != nil)
    }

    private func symbol(_ mode: Int) -> String {
        if mode == 1 { return "rectangle.split.2x1" }
        return mode == 2 ? "rectangle.split.3x1" : "rectangle.split.2x2"
    }
}

@available(iOS 16.0, *)
private struct LifeWorkspaceEditor: View {
    @State private var workspace: LCWorkspace
    @State private var appCount: Int
    let apps: [LCAppModel]
    let save: (LCWorkspace) -> Void
    @Environment(\.dismiss) private var dismiss

    init(workspace: LCWorkspace, apps: [LCAppModel], save: @escaping (LCWorkspace) -> Void) {
        _workspace = State(initialValue: workspace)
        _appCount = State(initialValue: max(2, workspace.panes.count))
        self.apps = apps
        self.save = save
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("life.workspace.name".loc, text: $workspace.name)
                Section("life.workspace.title".loc) {
                    Picker("life.workspace.panes".loc, selection: $appCount) { Text("2").tag(2); Text("3").tag(3) }
                        .pickerStyle(.segmented)
                        .onChange(of: appCount) { count in workspace.mode = count == 2 ? 1 : 3 }
                    if appCount == 3 {
                        Picker("life.workspace.title".loc, selection: $workspace.mode) {
                            Text("life.workspace.three".loc).tag(2)
                            Text("life.workspace.mainAside".loc).tag(3)
                        }
                    }
                    preview
                    Slider(value: $workspace.fraction, in: 0.28...0.72) { Text("life.workspace.primarySize".loc) }
                    if appCount == 3 {
                        Slider(value: $workspace.secondary, in: 0.28...0.72) { Text("life.workspace.secondarySize".loc) }
                    }
                }
                Section("life.workspace.panes".loc) {
                    ForEach(0..<appCount, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 8) {
                            Picker("life.workspace.pane %d".localizeWithFormat(index + 1), selection: paneBinding(index)) {
                                Text("life.workspace.chooseApp".loc).tag("")
                                if let existing = pane(at: index), !apps.contains(where: { $0.appInfo.relativeBundlePath == existing.bundle }), !existing.bundle.isEmpty {
                                    Text(existing.bundle).tag(existing.bundle)
                                }
                                ForEach(apps, id: \.self) { app in
                                    if let path = app.appInfo.relativeBundlePath { Text(app.displayName).tag(path) }
                                }
                            }
                            if let pane = pane(at: index), let app = apps.first(where: { $0.appInfo.relativeBundlePath == pane.bundle }), !app.uiContainers.isEmpty {
                                Picker("life.workspace.data".loc, selection: containerBinding(index)) {
                                    Text("life.workspace.defaultData".loc).tag("")
                                    if let container = pane.container, !app.uiContainers.contains(where: { $0.folderName == container }) {
                                        Text("life.workspace.missingData".loc).tag(container)
                                    }
                                    ForEach(app.uiContainers, id: \.folderName) { container in
                                        Text(container.name).tag(container.folderName)
                                    }
                                }.font(.subheadline)
                            }
                        }
                    }
                }
            }
            .navigationTitle("life.workspace.editor".loc)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("lc.common.cancel".loc) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("life.workspace.save".loc) { save(result); dismiss() }.disabled(!result.isValid)
                }
            }
        }
    }

    private var result: LCWorkspace {
        var result = workspace
        result.name = result.name.trimmingCharacters(in: .whitespacesAndNewlines)
        result.panes = Array(result.panes.prefix(appCount))
        return result
    }

    private var preview: some View {
        GeometryReader { geometry in
            // Use an iPad-sized coordinate space so the preview depicts the chosen wide layout.
            let frames = LCWorkspaceGeometry.frames(mode: workspace.mode, count: appCount, width: 1100, height: 670,
                                                    fraction: workspace.fraction, secondary: workspace.secondary)
            let sx = geometry.size.width / 1100
            let sy = geometry.size.height / 670
            ZStack(alignment: .topLeading) {
                ForEach(frames.indices, id: \.self) { index in
                    let frame = frames[index]
                    let app = apps.first { $0.appInfo.relativeBundlePath == pane(at: index)?.bundle }
                    RoundedRectangle(cornerRadius: 12).fill(Color.accentColor.opacity(0.13))
                        .overlay {
                            if let app {
                                Image(uiImage: app.appInfo.iconIsDarkIcon(false) ?? UIImage()).resizable().scaledToFit()
                                    .frame(width: 32, height: 32).clipShape(RoundedRectangle(cornerRadius: 7))
                            } else { Text("\(index + 1)").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                        }
                        .frame(width: frame.width * sx, height: frame.height * sy)
                        .offset(x: frame.x * sx, y: frame.y * sy)
                }
            }
        }.frame(height: 126).accessibilityHidden(true)
    }

    private func pane(at index: Int) -> LCWorkspace.Pane? {
        workspace.panes.indices.contains(index) ? workspace.panes[index] : nil
    }

    private func paneBinding(_ index: Int) -> Binding<String> {
        Binding(get: { pane(at: index)?.bundle ?? "" }, set: { value in
            guard pane(at: index)?.bundle != value else { return }
            while workspace.panes.count <= index { workspace.panes.append(.init(bundle: "", container: nil)) }
            let app = apps.first { $0.appInfo.relativeBundlePath == value }
            workspace.panes[index] = .init(bundle: value, container: app?.uiSelectedContainer?.folderName)
        })
    }

    private func containerBinding(_ index: Int) -> Binding<String> {
        Binding(get: { pane(at: index)?.container ?? "" }, set: { value in
            guard workspace.panes.indices.contains(index) else { return }
            workspace.panes[index].container = value.isEmpty ? nil : value
        })
    }
}
