import Foundation

/// Value-only split layout shared by guest windows and native simulator fixtures.
struct LCWorkspaceRect: Equatable {
    var x: Double, y: Double, width: Double, height: Double
}
enum LCWorkspaceGeometry {
    static func frames(mode: Int, count: Int, width: Double, height: Double, fraction: Double, secondary: Double) -> [LCWorkspaceRect] {
        guard width.isFinite, height.isFinite, width > 0, height > 0, count > 0 else { return [] }
        let count = min(3, count), gap = min(10, width / 8, height / 8)
        func bounded(_ value: Double) -> Double { value.isFinite ? min(0.72, max(0.28, value)) : 0.5 }
        let fraction = bounded(fraction), secondary = bounded(secondary)
        if count == 1 { return [.init(x: 0, y: 0, width: width, height: height)] }
        let vertical = width < 600
        if count == 2 {
            let length = max(0, (vertical ? height : width) - gap), first = length * fraction
            return vertical ? [.init(x: 0, y: 0, width: width, height: first), .init(x: 0, y: first + gap, width: width, height: length - first)]
                : [.init(x: 0, y: 0, width: first, height: height), .init(x: first + gap, y: 0, width: length - first, height: height)]
        }
        if vertical {
            let available = max(0, height - gap * 2), first = available * fraction, second = (available - first) * secondary
            return [.init(x: 0, y: 0, width: width, height: first), .init(x: 0, y: first + gap, width: width, height: second),
                    .init(x: 0, y: first + second + gap * 2, width: width, height: available - first - second)]
        }
        let first = max(0, width - gap) * fraction
        if mode == 3 || width < 900 {
            let secondHeight = max(0, height - gap) * secondary
            return [.init(x: 0, y: 0, width: first, height: height),
                    .init(x: first + gap, y: 0, width: width - first - gap, height: secondHeight),
                    .init(x: first + gap, y: secondHeight + gap, width: width - first - gap, height: height - secondHeight - gap)]
        }
        let available = max(0, width - gap * 2), leading = available * fraction, middle = (available - leading) * secondary
        return [.init(x: 0, y: 0, width: leading, height: height), .init(x: leading + gap, y: 0, width: middle, height: height),
                .init(x: leading + middle + gap * 2, y: 0, width: available - leading - middle, height: height)]
    }
}
