import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// One scrolling surface, stable diffable identities and reusable icon hosts.
/// Folder geometry and the persisted order stay independent of animation layers.
struct LCHomeNativeGrid: UIViewControllerRepresentable {
    var ids: [String]
    var side: CGFloat
    var columns: Int
    var rows: Int
    var spacing: CGFloat
    var inset: CGFloat
    var topInset: CGFloat = 10
    @Binding var page: Int
    var editing: Bool
    var reduceMotion: Bool
    var enabled = true
    var contentToken: [ObjectIdentifier]
    var folderToken: [LCHomeLayout.Folder]
    var artwork: (String) -> AnyView
    var edit: () -> Void
    var done: () -> Void
    var begin: (String) -> Void
    var end: (String) -> Void
    var hover: (String, String, Bool) -> Void
    var exitHover: () -> Void
    var drop: (String) -> Void
    var dropAtEnd: (Int) -> Void
    var frames: ([String: CGRect]) -> Void

    func makeUIViewController(context: Context) -> LCHomeGridController { LCHomeGridController() }
    func updateUIViewController(_ controller: LCHomeGridController, context: Context) {
        controller.configure(self)
    }
}

final class LCHomePageLayout: UICollectionViewLayout {
    var columns = 4, rows = 6
    var side: CGFloat = 62, spacing: CGFloat = 16, inset: CGFloat = 20, topInset: CGFloat = 10
    private var attributes: [UICollectionViewLayoutAttributes] = []
    override func prepare() {
        super.prepare()
        guard let view = collectionView else { return }
        let count = view.numberOfSections > 0 ? view.numberOfItems(inSection: 0) : 0
        let capacity = max(1, columns * rows)
        let width = max(1, view.bounds.width)
        let cellWidth = max(1, (width - inset * 2 - CGFloat(columns - 1) * 10) / CGFloat(columns))
        attributes = (0..<count).map { index in
            let slot = index % capacity
            let item = UICollectionViewLayoutAttributes(forCellWith: IndexPath(item: index, section: 0))
            item.frame = CGRect(x: CGFloat(index / capacity) * width + inset + CGFloat(slot % columns) * (cellWidth + 10),
                                y: topInset + CGFloat(slot / columns) * (side + 30 + spacing), width: cellWidth, height: side + 30)
            return item
        }
    }
    override var collectionViewContentSize: CGSize {
        guard let view = collectionView else { return .zero }
        let count = view.numberOfSections > 0 ? view.numberOfItems(inSection: 0) : 0
        let pages = max(1, (count + columns * rows - 1) / max(1, columns * rows))
        return CGSize(width: view.bounds.width * CGFloat(pages),
                      height: max(view.bounds.height, topInset + CGFloat(rows) * (side + 30) + CGFloat(rows - 1) * spacing + 12))
    }
    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? { attributes.filter { $0.frame.intersects(rect) } }
    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        attributes.indices.contains(indexPath.item) ? attributes[indexPath.item] : nil
    }
    override func shouldInvalidateLayout(forBoundsChange bounds: CGRect) -> Bool { collectionView?.bounds.size != bounds.size }
    override func targetContentOffset(forProposedContentOffset point: CGPoint, withScrollingVelocity velocity: CGPoint) -> CGPoint {
        guard let view = collectionView else { return point }
        let width = max(1, view.bounds.width)
        let current = (view.contentOffset.x / width).rounded()
        let proposed = (point.x / width).rounded()
        let target = abs(velocity.x) > 0.25 && proposed == current ? current + (velocity.x > 0 ? 1 : -1) : proposed
        return CGPoint(x: min(max(0, target * width), max(0, collectionViewContentSize.width - width)),
                       y: min(max(0, point.y), max(0, collectionViewContentSize.height - view.bounds.height)))
    }
}

private final class LCHomeGridCell: UICollectionViewCell {
    var host: UIHostingController<AnyView>?
    var itemID = ""
    private let ring = CALayer()

    func animateInsertion(side: CGFloat, delay: TimeInterval) {
        let halo = CAShapeLayer()
        halo.name = "lifecontainer.insertHalo"
        let square = CGRect(x: (bounds.width - side) / 2, y: 0, width: side, height: side)
        halo.frame = square
        halo.path = UIBezierPath(roundedRect: halo.bounds, cornerRadius: side * 0.235).cgPath
        halo.strokeColor = tintColor.withAlphaComponent(0.55).cgColor
        halo.fillColor = UIColor.clear.cgColor
        halo.lineWidth = 1.5
        halo.opacity = 0
        layer.addSublayer(halo)
        let pulse = CAAnimationGroup()
        let expand = CABasicAnimation(keyPath: "transform.scale"); expand.fromValue = 0.8; expand.toValue = 1.2
        let fade = CAKeyframeAnimation(keyPath: "opacity"); fade.values = [0, 0.65, 0]; fade.keyTimes = [0, 0.25, 1]
        pulse.animations = [expand, fade]
        pulse.duration = 0.43
        pulse.beginTime = halo.convertTime(CACurrentMediaTime(), from: nil) + delay
        pulse.timingFunction = CAMediaTimingFunction(name: .easeOut)
        halo.add(pulse, forKey: "lifecontainer.insertHalo")
        DispatchQueue.main.asyncAfter(deadline: .now() + delay + 0.44) { halo.removeFromSuperlayer() }
    }
    func folderTarget(_ active: Bool, side: CGFloat) {
        if ring.superlayer == nil { contentView.layer.addSublayer(ring) }
        ring.frame = CGRect(x: (bounds.width - side) / 2 - 4, y: -4, width: side + 8, height: side + 8)
        ring.cornerRadius = side * 0.235 + 4
        ring.borderColor = tintColor.cgColor; ring.borderWidth = 2
        ring.opacity = active ? 1 : 0
        UIView.animate(withDuration: 0.16, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.transform = active ? CGAffineTransform(scaleX: 1.06, y: 1.06) : .identity
        }
    }
    func install(_ content: AnyView, id: String, owner: UIViewController) {
        itemID = id
        if let host { host.rootView = content; return }
        let host = UIHostingController(rootView: content)
        self.host = host
        owner.addChild(host)
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(host.view)
        NSLayoutConstraint.activate([host.view.topAnchor.constraint(equalTo: contentView.topAnchor), host.view.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: contentView.leadingAnchor), host.view.trailingAnchor.constraint(equalTo: contentView.trailingAnchor)])
        host.didMove(toParent: owner)
    }
    func jiggle(_ active: Bool) {
        let key = "lifecontainer.editJiggle"
        guard active else { contentView.layer.removeAnimation(forKey: key); return }
        guard contentView.layer.animation(forKey: key) == nil else { return }
        let seed = itemID.utf8.reduce(0) { ($0 + Int($1)) % 7 }
        let animation = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        animation.values = [-0.018, 0.018, -0.018]
        animation.duration = 0.27 + Double(seed) * 0.012
        animation.timeOffset = Double(seed) * 0.02
        animation.repeatCount = .infinity
        contentView.layer.add(animation, forKey: key)
    }
    override func prepareForReuse() {
        super.prepareForReuse()
        layer.sublayers?.filter { $0.name == "lifecontainer.insertHalo" }.forEach { $0.removeFromSuperlayer() }
        contentView.transform = .identity
        jiggle(false); ring.opacity = 0; alpha = 1; contentView.alpha = 1; transform = .identity
    }
    deinit { host?.willMove(toParent: nil); host?.view.removeFromSuperview(); host?.removeFromParent() }
}

final class LCHomeGridController: UIViewController, UICollectionViewDelegate, UICollectionViewDragDelegate, UICollectionViewDropDelegate, UIGestureRecognizerDelegate {
    private let layout = LCHomePageLayout()
    private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private var dataSource: UICollectionViewDiffableDataSource<Int, String>!
    private var configuration: LCHomeNativeGrid?
    private var ids: [String] = []
    private var token: [ObjectIdentifier] = []
    private var folders: [LCHomeLayout.Folder] = []
    private var signature = ""
    private var inserted = Set<String>()
    private var activeID: String?
    private var activeOwner: LCHomeGridController?
    private var liftPoint = CGPoint.zero
    private var activated = false
    private var lastHover: String?
    private var edgeDirection = 0
    private var edgePaging: Task<Void, Never>?
    private var lastSize = CGSize.zero
    private func trace(_ value: String) {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "LCOSHomeGestureTests") {
            let old = UserDefaults.standard.string(forKey: "LCOSBlankTrace") ?? ""
            UserDefaults.standard.set(String((old + " | " + value).suffix(1800)), forKey: "LCOSBlankTrace")
        }
        #endif
    }
    private lazy var blankPress: UILongPressGestureRecognizer = {
        let gesture = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
        gesture.minimumPressDuration = 0.45; gesture.allowableMovement = 10; gesture.delegate = self
        return gesture
    }()
    private lazy var blankTap: UITapGestureRecognizer = {
        let gesture = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        gesture.require(toFail: blankPress); gesture.delegate = self
        return gesture
    }()
    override func loadView() {
        view = grid
        grid.backgroundColor = .clear
        grid.clipsToBounds = false
        grid.showsHorizontalScrollIndicator = false; grid.showsVerticalScrollIndicator = false
        grid.decelerationRate = .fast; grid.isDirectionalLockEnabled = true
        grid.contentInsetAdjustmentBehavior = .never
        grid.delegate = self; grid.dragDelegate = self; grid.dropDelegate = self
        grid.dragInteractionEnabled = true
        grid.register(LCHomeGridCell.self, forCellWithReuseIdentifier: "icon")
        grid.addGestureRecognizer(blankPress); grid.addGestureRecognizer(blankTap)
        dataSource = UICollectionViewDiffableDataSource<Int, String>(collectionView: grid) { [weak self] view, path, id in
            guard let self, let config = self.configuration else { return nil }
            let cell = view.dequeueReusableCell(withReuseIdentifier: "icon", for: path) as! LCHomeGridCell
            cell.install(AnyView(config.artwork(id).id(id)), id: id, owner: self)
            cell.jiggle(config.editing && !config.reduceMotion && self.activeID != id)
            return cell
        }
    }
    func configure(_ next: LCHomeNativeGrid) {
        loadViewIfNeeded()
        let nextSignature = "\(next.side):\(next.editing):\(next.reduceMotion):\(traitCollection.userInterfaceStyle.rawValue)"
        let refresh = signature != nextSignature || token != next.contentToken
        let relayout = layout.side != next.side || layout.columns != next.columns || layout.rows != next.rows || layout.spacing != next.spacing || layout.inset != next.inset || layout.topInset != next.topInset
        let folderRefresh = folders != next.folderToken
        configuration = next; signature = nextSignature; token = next.contentToken; folders = next.folderToken
        layout.side = next.side; layout.columns = max(1, next.columns); layout.rows = max(1, next.rows)
        layout.spacing = next.spacing; layout.inset = next.inset; layout.topInset = next.topInset
        grid.isUserInteractionEnabled = next.enabled
        if ids != next.ids {
            inserted = ids.isEmpty ? [] : Set(next.ids).subtracting(ids)
            ids = next.ids
            var snapshot = NSDiffableDataSourceSnapshot<Int, String>()
            snapshot.appendSections([0]); snapshot.appendItems(ids)
            dataSource.apply(snapshot, animatingDifferences: !next.reduceMotion && grid.window != nil) { [weak self] in
                self?.publishFrames()
            }
        }
        if relayout { layout.invalidateLayout() }
        if refresh || folderRefresh {
            for case let cell as LCHomeGridCell in grid.visibleCells {
                guard ids.contains(cell.itemID), refresh || cell.itemID.hasPrefix("folder:") else { continue }
                cell.install(AnyView(next.artwork(cell.itemID).id(cell.itemID)), id: cell.itemID, owner: self)
                cell.jiggle(next.editing && !next.reduceMotion && activeID != cell.itemID)
            }
        }
        if !grid.isDragging && !grid.isDecelerating && activeID == nil && grid.bounds.width > 0 {
            let target = CGFloat(next.page) * grid.bounds.width
            if abs(grid.contentOffset.x - target) > grid.bounds.width * 0.5 {
                grid.setContentOffset(CGPoint(x: target, y: 0), animated: !next.reduceMotion)
            }
        }
    }
    #if DEBUG
    func previewRemoval(_ bundleID: String) async {
        guard UserDefaults.standard.bool(forKey: "LCOSHomeGestureTests"),
              let cell = grid.visibleCells.compactMap({ $0 as? LCHomeGridCell }).first(where: { $0.itemID.hasPrefix(bundleID + ":") }),
              let snapshot = LCHomeDustAnimator.capture(cell.contentView) else { return }
        await LCHomeDustAnimator.dissolve(snapshot, hiding: cell.contentView)
    }
    #endif
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if lastSize != grid.bounds.size {
            lastSize = grid.bounds.size; layout.invalidateLayout(); grid.layoutIfNeeded()
            if let config = configuration { grid.contentOffset = CGPoint(x: CGFloat(config.page) * grid.bounds.width, y: 0) }
            publishFrames()
        }
    }
    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        guard previous?.userInterfaceStyle != traitCollection.userInterfaceStyle, let config = configuration else { return }
        signature = ""; configure(config)
    }
    private func publishFrames() {
        var result: [String: CGRect] = [:]
        for case let cell as LCHomeGridCell in grid.visibleCells where cell.itemID.hasPrefix("folder:") {
            guard let side = configuration?.side else { continue }
            result[cell.itemID] = cell.convert(CGRect(x: (cell.bounds.width - side) / 2, y: 0, width: side, height: side), to: nil)
        }
        // Never mutate SwiftUI state from inside its representable update/layout pass.
        if let callback = configuration?.frames { DispatchQueue.main.async { callback(result) } }
    }
    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        guard let cell = cell as? LCHomeGridCell, let config = configuration else { return }
        cell.jiggle(config.editing && !config.reduceMotion && activeID != cell.itemID)
        if inserted.remove(cell.itemID) != nil && !config.reduceMotion {
            let delay = Double(indexPath.item % layout.columns) * 0.02
            cell.animateInsertion(side: config.side, delay: delay)
            cell.contentView.alpha = 0
            cell.contentView.transform = CGAffineTransform(translationX: 0, y: 8).scaledBy(x: 0.78, y: 0.78)
            UIView.animate(withDuration: 0.42, delay: delay,
                           usingSpringWithDamping: 0.76, initialSpringVelocity: 0.25, options: [.allowUserInteraction, .beginFromCurrentState]) {
                cell.contentView.alpha = 1; cell.contentView.transform = .identity
            }
        }
    }
    func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        (cell as? LCHomeGridCell)?.jiggle(false)
    }
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { settled() }
    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { settled() }
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) { if !decelerate { settled() } }
    private func settled() {
        guard let config = configuration, grid.bounds.width > 0 else { return }
        let page = min(max(0, Int((grid.contentOffset.x / grid.bounds.width).rounded())), max(0, (ids.count - 1) / (layout.columns * layout.rows)))
        if config.page != page { config.page = page }
        publishFrames()
    }
    @objc private func held(_ gesture: UILongPressGestureRecognizer) { if gesture.state == .began { configuration?.edit() } }
    @objc private func tapped(_ gesture: UITapGestureRecognizer) { if gesture.state == .ended { configuration?.done() } }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        configuration?.enabled == true && grid.indexPathForItem(at: touch.location(in: grid)) == nil
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    func collectionView(_ collectionView: UICollectionView, itemsForBeginning session: UIDragSession, at indexPath: IndexPath) -> [UIDragItem] {
        trace("items:\(indexPath.item)")
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return [] }
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: "org.livecontainer.desktop-app", visibility: .ownProcess) { completion in completion(Data(id.utf8), nil); return nil }
        let item = UIDragItem(itemProvider: provider); item.localObject = id
        return [item]
    }
    func collectionView(_ collectionView: UICollectionView, dragSessionWillBegin session: UIDragSession) {
        trace("lift")
        activeID = session.items.first?.localObject as? String
        activeOwner = self; liftPoint = session.location(in: grid); activated = false
    }
    func collectionView(_ collectionView: UICollectionView, dragSessionDidEnd session: UIDragSession) {
        stopEdgePaging()
        if let id = activeID, activated { configuration?.end(id) }
        activeID = nil; activated = false; activeOwner = nil; lastHover = nil
        for case let cell as LCHomeGridCell in grid.visibleCells { cell.folderTarget(false, side: configuration?.side ?? 62) }
    }
    func collectionView(_ collectionView: UICollectionView, dragSessionIsRestrictedToDraggingApplication session: UIDragSession) -> Bool { true }
    func collectionView(_ collectionView: UICollectionView, dragPreviewParametersForItemAt indexPath: IndexPath) -> UIDragPreviewParameters? {
        guard let cell = grid.cellForItem(at: indexPath), let side = configuration?.side else { return nil }
        let parameters = UIDragPreviewParameters(); parameters.backgroundColor = .clear
        parameters.visiblePath = UIBezierPath(roundedRect: CGRect(x: (cell.bounds.width - side) / 2, y: 0, width: side, height: side), cornerRadius: side * 0.235)
        return parameters
    }
    func collectionView(_ collectionView: UICollectionView, canHandle session: UIDropSession) -> Bool { session.items.first?.localObject is String }
    func collectionView(_ collectionView: UICollectionView, dropSessionDidUpdate session: UIDropSession, withDestinationIndexPath destination: IndexPath?) -> UICollectionViewDropProposal {
        guard let source = session.items.first?.localObject as? String else { return UICollectionViewDropProposal(operation: .cancel) }
        let point = session.location(in: grid)
        let visibleX = point.x - grid.contentOffset.x
        updateEdgePaging(visibleX < 28 ? -1 : (visibleX > grid.bounds.width - 28 ? 1 : 0))
        if !activated, activeID == source, hypot(point.x - liftPoint.x, point.y - liftPoint.y) > 8 {
            trace("activate")
            activated = true; configuration?.begin(source)
        }
        if let destination, let target = dataSource.itemIdentifier(for: destination), target != source,
           let frame = layout.layoutAttributesForItem(at: destination)?.frame {
            let center = abs(point.x - frame.midX) < (configuration?.side ?? 62) * 0.25 && point.y < frame.minY + (configuration?.side ?? 62)
            let key = target + (center ? ":folder" : ":move")
            if key != lastHover {
                lastHover = key
                trace("hover:\(target):\(center)")
                for case let cell as LCHomeGridCell in grid.visibleCells { cell.folderTarget(center && cell.itemID == target, side: configuration?.side ?? 62) }
                UISelectionFeedbackGenerator().selectionChanged()
                configuration?.hover(source, target, center)
            }
        } else if lastHover != nil {
            clearDropHover()
        }
        return UICollectionViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath)
    }
    private func clearDropHover() {
        lastHover = nil; configuration?.exitHover()
        for case let cell as LCHomeGridCell in grid.visibleCells { cell.folderTarget(false, side: configuration?.side ?? 62) }
    }
    private func stopEdgePaging() { edgePaging?.cancel(); edgePaging = nil; edgeDirection = 0 }
    private func updateEdgePaging(_ direction: Int) {
        guard direction != edgeDirection else { return }
        stopEdgePaging(); edgeDirection = direction
        guard direction != 0 else { return }
        edgePaging = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 650_000_000)
                guard !Task.isCancelled, let self, self.grid.bounds.width > 0 else { return }
                let width = self.grid.bounds.width
                let current = Int((self.grid.contentOffset.x / width).rounded())
                let last = max(0, (self.ids.count - 1) / (self.layout.columns * self.layout.rows))
                let next = min(last, max(0, current + direction))
                guard next != current else { return }
                self.clearDropHover()
                self.configuration?.page = next
                self.grid.setContentOffset(CGPoint(x: CGFloat(next) * width, y: 0), animated: self.configuration?.reduceMotion != true)
                UISelectionFeedbackGenerator().selectionChanged()
            }
        }
    }
    func collectionView(_ collectionView: UICollectionView, dropSessionDidExit session: UIDropSession) {
        stopEdgePaging(); clearDropHover()
    }
    func collectionView(_ collectionView: UICollectionView, dropSessionDidEnd session: UIDropSession) {
        stopEdgePaging(); clearDropHover()
    }
    func collectionView(_ collectionView: UICollectionView, performDropWith coordinator: UICollectionViewDropCoordinator) {
        trace("drop:\(coordinator.destinationIndexPath?.item ?? -1)")
        stopEdgePaging()
        if let target = coordinator.destinationIndexPath.flatMap({ dataSource.itemIdentifier(for: $0) }) {
            configuration?.drop(target)
        } else {
            configuration?.dropAtEnd(Int((grid.contentOffset.x / max(1, grid.bounds.width)).rounded()))
        }
        if let destination = coordinator.destinationIndexPath {
            for item in coordinator.items { coordinator.drop(item.dragItem, toItemAt: destination) }
        }
        activeID = nil; activated = false; lastHover = nil
        for case let cell as LCHomeGridCell in grid.visibleCells { cell.folderTarget(false, side: configuration?.side ?? 62) }
    }
}
