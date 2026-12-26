import AppKit
import SwiftUI
import QuickLookThumbnailing

struct ShelfItem: Identifiable {
    let id = UUID()
    let file: URL?
    let writer: NSPasteboardWriting
    let name: String
    var preview: NSImage?
    var bytes: Int64?
    init?(item:NSPasteboardItem) {
        if let path = item.string(forType:.fileURL), let url = URL(string:path), url.isFileURL {
            file = url; writer = url as NSURL; name = url.lastPathComponent
        } else if let data = item.data(forType:.png) ?? item.data(forType:.tiff), let image = NSImage(data:data) {
            file = nil; writer = image; name = L("Hình ảnh"); preview = image; bytes = Int64(data.count)
        } else if let raw = item.string(forType:.URL), let url = URL(string:raw), !url.isFileURL {
            file = nil; writer = url as NSURL; name = raw; bytes = Int64(raw.utf8.count)
        } else if let text = item.string(forType:.string), !text.isEmpty {
            file = nil; writer = text as NSString; name = String(text.prefix(120)); bytes = Int64(text.utf8.count)
        } else { return nil }
    }
    var icon:NSImage { preview ?? NSImage(systemSymbolName:file == nil ? "doc.text" : "doc",accessibilityDescription:nil)! }
}

final class ShelfState: ObservableObject {
    @Published var items = [ShelfItem]()
    @Published var move = false
    @Published var pinned = false
    @Published var hover = false
    @Published var dragging = false
    @Published var warning = false
    @Published var language = UserDefaults.standard.string(forKey:"appLanguage") ?? "automatic"
    var dismiss: () -> Void = {}
    var shouldClose: () -> Bool = { true }
    private var requests = [UUID:QLThumbnailGenerator.Request]()
    private var work = [UUID:Operation]()
    private static let queue:OperationQueue = {
        let q = OperationQueue(); q.maxConcurrentOperationCount = 2; q.qualityOfService = .utility; return q
    }()
    var canMove:Bool { ShelfPolicy.canMove(items.map(\.file)) }
    func append(_ incoming:[ShelfItem]) {
        warning = false
        for entry in incoming {
            if let url = entry.file, items.contains(where: { $0.file == url }) { continue }
            items.append(entry)
            guard let url = entry.file else { continue }
            let id = entry.id
            let request = QLThumbnailGenerator.Request(fileAt:url,size:CGSize(width:40,height:40),scale:2,representationTypes:.all)
            requests[id] = request
            QLThumbnailGenerator.shared.generateBestRepresentation(for:request) { [weak self] thumb,_ in
                DispatchQueue.main.async {
                    guard let self,let index = self.items.firstIndex(where:{$0.id==id}) else { return }
                    self.requests[id] = nil
                    self.items[index].preview = thumb?.nsImage ?? NSWorkspace.shared.icon(forFile:url.path)
                }
            }
            let op = BlockOperation()
            op.addExecutionBlock { [weak op,weak self] in
                guard let op, !op.isCancelled else { return }
                let bytes = Self.size(url,op)
                DispatchQueue.main.async { [weak self] in
                    guard let self,let i = self.items.firstIndex(where:{$0.id==id}) else { return }
                    self.work[id] = nil; self.items[i].bytes = bytes
                }
            }
            work[id] = op; Self.queue.addOperation(op)
        }
        if !canMove { move = false }
    }
    private static func size(_ url:URL,_ op:Operation) -> Int64? {
        let keys:Set<URLResourceKey> = [.fileSizeKey,.isDirectoryKey,.isSymbolicLinkKey]
        guard let data = try? url.resourceValues(forKeys:keys) else { return nil }
        if data.isDirectory != true || data.isSymbolicLink == true { return data.fileSize.map(Int64.init) }
        var failed = false
        guard let files = FileManager.default.enumerator(at:url,includingPropertiesForKeys:Array(keys),errorHandler:{ _,_ in failed=true;return false }) else {return nil}
        var total:Int64 = 0
        for case let child as URL in files {
            guard !op.isCancelled, let meta = try? child.resourceValues(forKeys:keys) else { return nil }
            if meta.isDirectory != true { total += Int64(meta.fileSize ?? 0) }
        }
        return failed ? nil : total
    }
    func remove(_ ids:Set<UUID>) {
        for id in ids {
            if let request = requests.removeValue(forKey:id) { QLThumbnailGenerator.shared.cancel(request) }
            work.removeValue(forKey:id)?.cancel()
        }
        items.removeAll { ids.contains($0.id) }
        if items.isEmpty { move = false }
    }
    func reset() { remove(Set(items.map(\.id))); hover = false; warning = false }
    func finish(_ ids:Set<UUID>,operation:NSDragOperation,requestedMove:Bool) {
        dragging = false
        guard operation.contains(requestedMove ? .move : .copy) else { warning = !operation.isEmpty; return }
        move = false
        if requestedMove || (shouldClose() && !pinned) { remove(ids) }
        if items.isEmpty && shouldClose() && !pinned { dismiss() }
    }
}

final class ShelfPanel:NSPanel {
    let state = ShelfState()
    override var canBecomeKey:Bool { true }
    override func cancelOperation(_ sender:Any?) { if !state.dragging { state.dismiss() } }
    override func sendEvent(_ event:NSEvent) {
        if event.type == .keyDown && event.keyCode == 53 && !state.dragging { state.dismiss(); return }
        super.sendEvent(event)
    }
    init() {
        super.init(contentRect:NSRect(x:0,y:0,width:320,height:246),styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        isReleasedWhenClosed = false; hidesOnDeactivate = false; isFloatingPanel = true
        level = .floating; hasShadow = true; isOpaque = false; backgroundColor = .clear
        isMovableByWindowBackground = false
        let host = ShelfHost(rootView:ShelfView(state:state))
        host.registerForDraggedTypes(ShelfHost.accepted)
        contentView = host
    }
}
final class ShelfHost:NSHostingView<ShelfView> {
    static let accepted:[NSPasteboard.PasteboardType] = [.fileURL,.URL,.png,.tiff,.string]
    override func draggingEntered(_ sender:NSDraggingInfo)->NSDragOperation {
        guard !rootView.state.dragging, sender.draggingSourceOperationMask.contains(.copy),
              sender.draggingPasteboard.availableType(from:Self.accepted) != nil else { return [] }
        rootView.state.hover = true; return .copy
    }
    override func draggingUpdated(_ sender:NSDraggingInfo)->NSDragOperation { rootView.state.hover ? .copy : [] }
    override func draggingExited(_ sender:NSDraggingInfo?) { rootView.state.hover = false }
    override func prepareForDragOperation(_ sender:NSDraggingInfo)->Bool { rootView.state.hover }
    override func performDragOperation(_ sender:NSDraggingInfo)->Bool {
        let state = rootView.state; state.hover = false
        let entries = (sender.draggingPasteboard.pasteboardItems ?? []).compactMap(ShelfItem.init)
        guard !entries.isEmpty else { return false }
        state.append(entries); window?.makeKey(); return true
    }
}

struct ShelfHandle:NSViewRepresentable {
    var state:ShelfState
    var single:UUID? = nil
    func makeNSView(context:Context)->HandleView { HandleView() }
    func updateNSView(_ view:HandleView,context:Context) { view.state = state; view.single = single }
}
final class HandleView:NSView,NSDraggingSource {
    weak var state:ShelfState?
    var single:UUID?
    private var ids = Set<UUID>()
    private var move = false
    private var down:NSPoint?
    override var mouseDownCanMoveWindow:Bool { false }
    override func acceptsFirstMouse(for event:NSEvent?)->Bool { true }
    override func mouseDown(with event:NSEvent) { down = event.locationInWindow }
    override func mouseDragged(with event:NSEvent) {
        guard let state, !state.dragging, let start = down,
            hypot(event.locationInWindow.x-start.x,event.locationInWindow.y-start.y)>3 else { return }
        down = nil
        let entries = state.items.filter { single == nil || single == $0.id }
        guard !entries.isEmpty else { return }
        ids = Set(entries.map(\.id)); move = state.move && state.canMove
        let center = convert(event.locationInWindow,from:nil)
        let items = entries.map { entry -> NSDraggingItem in
            let drag = NSDraggingItem(pasteboardWriter:entry.writer)
            drag.setDraggingFrame(NSRect(x:center.x-18,y:center.y-18,width:36,height:36),contents:entry.icon)
            return drag
        }
        state.dragging = true; state.warning = false
        beginDraggingSession(with:items,event:event,source:self).draggingFormation = .pile
    }
    func draggingSession(_ session:NSDraggingSession,sourceOperationMaskFor context:NSDraggingContext)->NSDragOperation { move ? .move : .copy }
    func ignoreModifierKeys(for session:NSDraggingSession)->Bool { true }
    func draggingSession(_ session:NSDraggingSession,endedAt screenPoint:NSPoint,operation:NSDragOperation) {
        state?.finish(ids,operation:operation,requestedMove:move); ids.removeAll()
    }
}
