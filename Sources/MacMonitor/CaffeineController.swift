import AppKit
import Combine
import IOKit.pwr_mgt

final class CaffeineController: ObservableObject {
    @Published var minutes: Double = 60
    @Published private(set) var remaining = 0
    @Published private(set) var active = false
    @Published private(set) var error: String?
    private var assertion = IOPMAssertionID(0)
    private var deadline: Date?
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?

    init() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.updateRemaining() }
    }
    func start() {
        stop()
        error = nil
        let seconds = CaffeineTimer.duration(minutes: minutes)
        let properties: [String: Any] = [
            kIOPMAssertionTypeKey: kIOPMAssertionTypePreventUserIdleDisplaySleep,
            kIOPMAssertionNameKey: "Mac Monitor Caffeine",
            kIOPMAssertionLevelKey: kIOPMAssertionLevelOn,
            kIOPMAssertionTimeoutKey: Double(seconds),
            kIOPMAssertionTimeoutActionKey: kIOPMAssertionTimeoutActionRelease
        ]
        let created = IOPMAssertionCreateWithProperties(properties as CFDictionary, &assertion)
        // The OS timeout also releases the assertion if the app timer is delayed.
        guard created == kIOReturnSuccess else {
            assertion = 0
            error = "Không bật được Caffeine. Hãy thử lại."
            return
        }
        deadline = Date().addingTimeInterval(TimeInterval(seconds))
        remaining = seconds
        active = true
        timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.updateRemaining() }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
    }
    private func updateRemaining() {
        guard active, let deadline else { return }
        remaining = CaffeineTimer.remaining(deadline: deadline, now: Date())
        if remaining == 0 { stop() }
    }
    func stop() {
        timer?.invalidate(); timer = nil
        if active { IOPMAssertionRelease(assertion) }
        assertion = 0; active = false; deadline = nil; remaining = 0
    }
    deinit {
        stop()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }
}
