import Foundation
import UIKit

@objc(LifeWorkspaceBridge)
final class LifeWorkspaceBridge: NSObject {
    @objc static func frames(mode: Int, count: Int, bounds: CGRect, fraction: Double, secondary: Double) -> [NSValue] {
        LCWorkspaceGeometry.frames(mode: mode, count: count, width: bounds.width, height: bounds.height,
                                   fraction: fraction, secondary: secondary).map {
            NSValue(cgRect: CGRect(x: bounds.minX + $0.x, y: bounds.minY + $0.y, width: $0.width, height: $0.height))
        }
    }
}
