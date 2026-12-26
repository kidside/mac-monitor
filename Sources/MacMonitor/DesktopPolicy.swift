import Foundation
import CoreGraphics

struct DesktopOutput {
    let id: CGDirectDisplayID
    let uuid: String
    let frame: CGRect
    let active: Bool
    var mirrorSource: CGDirectDisplayID = 0
    var inMirrorSet: Bool = false
}

struct DisplayPlacement: Equatable {
    let id: CGDirectDisplayID
    let x, y: Int32
}

enum DesktopPolicy {
    static func sources(_ outputs: [DesktopOutput]) -> [DesktopOutput] {
        outputs.filter { $0.active && $0.mirrorSource == 0 }
    }
    static func positions(_ outputs: [DesktopOutput]) -> [DisplayPlacement] {
        sources(outputs).compactMap {
            guard $0.frame.origin.x.isFinite, $0.frame.origin.y.isFinite,
                  let x = Int32(exactly: $0.frame.origin.x), let y = Int32(exactly: $0.frame.origin.y) else { return nil }
            return DisplayPlacement(id: $0.id, x: x, y: y)
        }
    }
    static func mainLayout(_ outputs: [DesktopOutput], target: CGDirectDisplayID) -> [DisplayPlacement]? {
        guard let selected = outputs.first(where: { $0.id == target }) else { return nil }
        let sourceID = selected.mirrorSource == 0 ? selected.id : selected.mirrorSource
        let positions = positions(outputs)
        guard let origin = positions.first(where: { $0.id == sourceID }) else { return nil }
        var translated: [DisplayPlacement] = []
        for position in positions {
            guard let x = Int32(exactly: Int64(position.x) - Int64(origin.x)),
                  let y = Int32(exactly: Int64(position.y) - Int64(origin.y)) else { return nil }
            translated.append(DisplayPlacement(id: position.id, x: x, y: y))
        }
        // Configure the selected origin first if macOS sees overlapping sources.
        return translated.sorted { ($0.id == sourceID ? 0 : 1) < ($1.id == sourceID ? 0 : 1) }
    }
    static func relocated(_ record: RecoveryRecord, x: Int32, y: Int32) -> RecoveryRecord {
        RecoveryRecord(uuid: record.uuid, displayID: record.displayID, modeID: record.modeID,
                       x: x, y: y, reconnect: record.reconnect, modeProfile: record.modeProfile, sidecar: record.sidecar, builtin: record.builtin)
    }
    static func startupRecovery(_ records: [RecoveryRecord], outputs: [DesktopOutput]) -> [RecoveryRecord] {
        var occupied = sources(outputs).map(\.frame)
        return records.compactMap { record in
            guard record.reconnect, let output = outputs.first(where: {
                $0.uuid == record.uuid || ($0.id == record.displayID && $0.uuid == "display-\($0.id)")
            }), !output.active, output.mirrorSource == 0, !output.inMirrorSet else { return nil }
            let width = max(640, min(16384, record.modeProfile?.width ?? 1920))
            let height = max(480, min(16384, record.modeProfile?.height ?? 1080))
            var frame = CGRect(x: Int(record.x), y: Int(record.y), width: width, height: height)
            if occupied.contains(where: { existing in
                let intersection = existing.intersection(frame)
                return !intersection.isNull && intersection.width > 0 && intersection.height > 0
            }) {
                // Never displace the live main display to recover an old output.
                frame.origin = CGPoint(x: occupied.map(\.maxX).max() ?? 0, y: 0)
            }
            guard let x = Int32(exactly: frame.origin.x), let y = Int32(exactly: frame.origin.y) else { return nil }
            occupied.append(frame)
            return relocated(record, x: x, y: y)
        }
    }
}

extension DesktopPolicy {
    // Rebuild touching edges in logical points, anchored at the main screen.
    // Keep the original snapshot untouched for the confirmation rollback.
    static func resized(_ records: [RecoveryRecord], target: String, size: CGSize) -> [RecoveryRecord] {
        guard let index = records.firstIndex(where: { $0.uuid == target }),
              let main = records.firstIndex(where: { $0.x == 0 && $0.y == 0 }),
              size.width > 0, size.height > 0 else { return records }
        let frames = records.compactMap { record -> CGRect? in
            guard let p = record.modeProfile, p.width > 0, p.height > 0 else { return nil }
            return CGRect(x: Int(record.x), y: Int(record.y), width: p.width, height: p.height)
        }
        guard frames.count == records.count, frames[index].size != size else { return records }
        var next = frames
        next[index].size = size
        var queue = [main], seen: Set<Int> = [main]
        var cursor = 0
        while cursor < queue.count {
            let i = queue[cursor]
            cursor += 1
            let a = frames[i], anchor = next[i]
            for j in frames.indices where !seen.contains(j) {
                let b = frames[j]
                var f = next[j]
                if (a.maxX == b.minX || a.minX == b.maxX) && a.maxY > b.minY && b.maxY > a.minY {
                    f.origin.x = a.maxX == b.minX ? anchor.maxX : anchor.minX - f.width
                    f.origin.y = anchor.minY + b.minY - a.minY
                    if a.maxY == b.maxY && a.minY != b.minY || f.minY >= anchor.maxY { f.origin.y = anchor.maxY - f.height }
                    if f.maxY <= anchor.minY { f.origin.y = anchor.minY }
                } else if (a.maxY == b.minY || a.minY == b.maxY) && a.maxX > b.minX && b.maxX > a.minX {
                    f.origin.y = a.maxY == b.minY ? anchor.maxY : anchor.minY - f.height
                    f.origin.x = anchor.minX + b.minX - a.minX
                    if a.maxX == b.maxX && a.minX != b.minX || f.minX >= anchor.maxX { f.origin.x = anchor.maxX - f.width }
                    if f.maxX <= anchor.minX { f.origin.x = anchor.minX }
                } else { continue }
                next[j] = f
                seen.insert(j)
                queue.append(j)
            }
        }
        var result = records
        for i in next.indices {
            guard !next[..<i].contains(where: { !$0.intersection(next[i]).isEmpty }),
                  let x = Int32(exactly: next[i].minX), let y = Int32(exactly: next[i].minY) else { return records }
            result[i] = relocated(records[i], x: x, y: y)
        }
        return result
    }
}
