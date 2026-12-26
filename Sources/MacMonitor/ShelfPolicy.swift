import Foundation

enum ControlTab: String { case displays, ipad, shelf }

struct ShelfShake {
    private var anchor = CGPoint.zero
    private var axis: Bool?
    private var direction = 0
    private var turns = 0
    private var last = -Double.infinity
    private var start = 0.0
    mutating func sample(_ point: CGPoint, at time: Double, sensitivity: Double) -> Bool {
        if time - last > 0.22 || time - start > 0.88 {
            anchor = point; axis = nil; turns = 0; direction = 0; start = time
        }
        last = time
        let dx = point.x - anchor.x, dy = point.y - anchor.y
        let threshold = 54 - 40 * sensitivity
        if axis == nil && max(abs(dx),abs(dy)) >= threshold { axis = abs(dx) >= abs(dy) }
        guard let horizontal = axis else { return false }
        let delta = horizontal ? dx : dy
        if direction != 0 && delta * Double(direction) > 0 { anchor = point; return false }
        guard abs(delta) >= threshold else { return false }
        if direction != 0 { turns += 1 }
        direction = delta > 0 ? 1 : -1; anchor = point
        return turns >= 3
    }
}

enum ShelfPolicy {
    static func origin(pointer: CGPoint, size: CGSize, visible: CGRect) -> CGPoint {
        CGPoint(x: max(visible.minX, min(pointer.x - size.width/2, visible.maxX - size.width)),
                y: max(visible.minY, min(pointer.y - size.height/2, visible.maxY - size.height)))
    }
    static func canMove(_ urls: [URL?]) -> Bool {
        !urls.isEmpty && urls.allSatisfy { $0?.isFileURL == true }
    }
}
