import AppKit
import Carbon.HIToolbox
import SwiftUI

final class ShelfManager: ObservableObject {
    private let defaults: UserDefaults
    @Published var enabled: Bool { didSet { defaults.set(enabled, forKey:"shelf.enabled"); start() } }
    @Published var shake: Bool { didSet { defaults.set(shake, forKey:"shelf.shake"); watchDrag() } }
    @Published var sensitivity: Double { didSet { defaults.set(sensitivity, forKey:"shelf.sensitivity") } }
    @Published var autoClose: Bool { didSet { defaults.set(autoClose, forKey:"shelf.close") } }
    @Published var multiple: Bool { didSet { defaults.set(multiple, forKey:"shelf.multiple") } }
    @Published var spaces: Bool { didSet { defaults.set(spaces, forKey:"shelf.spaces"); panels.forEach(configure) } }
    @Published private(set) var conflict = false
    private var panels = [ShelfPanel]()
    private var key: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var monitors = [Any]()
    private var motion = ShelfShake()
    private var shown = false
    private var dragRevision: Int?
    private var screenObserver: NSObjectProtocol?
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults:["shelf.shake":true,"shelf.sensitivity":0.5,"shelf.close":true,"shelf.multiple":true,"shelf.spaces":true])
        enabled = defaults.bool(forKey:"shelf.enabled")
        shake = defaults.bool(forKey:"shelf.shake")
        sensitivity = defaults.double(forKey:"shelf.sensitivity")
        autoClose = defaults.bool(forKey:"shelf.close")
        multiple = defaults.bool(forKey:"shelf.multiple")
        spaces = defaults.bool(forKey:"shelf.spaces")
    }
    func start() {
        stop()
        guard enabled else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, ptr in
            var id = EventHotKeyID()
            guard let ptr, let event,
                  GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,
                    MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr, id.signature == 0x4D4D5348, id.id == 1
            else { return OSStatus(eventNotHandledErr) }
            Unmanaged<ShelfManager>.fromOpaque(ptr).takeUnretainedValue().open(drag: false)
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        conflict = status != noErr || RegisterEventHotKey(UInt32(kVK_ANSI_D),UInt32(optionKey),
            EventHotKeyID(signature:0x4D4D5348,id:1),GetApplicationEventTarget(),0,&key) != noErr
        watchDrag()
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object:nil,queue:.main) { [weak self] _ in
            guard let self else { return }
            for panel in self.panels where !NSScreen.screens.contains(where: { $0.visibleFrame.contains(NSPoint(x:panel.frame.midX,y:panel.frame.maxY-20)) }) {
                self.position(panel)
            }
        }
    }
    private func watchDrag() {
        monitors.forEach(NSEvent.removeMonitor); monitors.removeAll()
        motion = ShelfShake(); shown = false
        guard enabled && shake else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown,.leftMouseDragged,.leftMouseUp]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] in self?.track($0) }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] in self?.track($0); return $0 }) { monitors.append(m) }
    }
    private func track(_ event:NSEvent) {
        guard event.type == .leftMouseDragged else {
            motion = ShelfShake(); shown = false
            dragRevision = event.type == .leftMouseDown ? NSPasteboard(name:.drag).changeCount : nil
            return
        }
        guard !shown, !panels.contains(where: { $0.state.dragging }),
              motion.sample(NSEvent.mouseLocation,at:event.timestamp,sensitivity:sensitivity),
              dragRevision != NSPasteboard(name:.drag).changeCount,
              NSPasteboard(name:.drag).availableType(from:ShelfHost.accepted) != nil else { return }
        shown = true; open(drag:true)
    }
    private func configure(_ panel:ShelfPanel) {
        panel.collectionBehavior = [spaces ? .canJoinAllSpaces : .moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
    }
    private func position(_ panel:ShelfPanel) {
        let point = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main else { return }
        panel.setFrameOrigin(ShelfPolicy.origin(pointer:point,size:panel.frame.size,visible:screen.visibleFrame))
    }
    private func open(drag:Bool) {
        guard enabled else { return }
        let panel: ShelfPanel
        if let old = panels.last(where: { !$0.state.dragging && (!multiple || $0.state.items.isEmpty) }) {
            panel = old
        } else {
            panel = ShelfPanel()
            panel.state.dismiss = { [weak self,weak panel] in
                guard let panel else { return }
                self?.panels.removeAll { $0 === panel }
                panel.state.reset(); panel.close()
            }
            panel.state.shouldClose = { [weak self] in self?.autoClose == true }
            panels.append(panel)
        }
        configure(panel); position(panel)
        if drag { panel.orderFrontRegardless() } else { panel.makeKeyAndOrderFront(nil) }
    }
    func stop() {
        if let key { UnregisterEventHotKey(key); self.key = nil }
        if let handler { RemoveEventHandler(handler); self.handler = nil }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver); self.screenObserver = nil }
        monitors.forEach(NSEvent.removeMonitor); monitors.removeAll()
        for panel in panels { panel.state.reset(); panel.close() }
        panels.removeAll()
    }
    deinit { stop() }
}
