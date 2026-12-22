import Foundation
@main enum CaffeineTimerTests {
    static func main() {
        precondition(CaffeineTimer.duration(minutes: .nan) == 3600)
        precondition(CaffeineTimer.duration(minutes: -1) == 300)
        precondition(CaffeineTimer.duration(minutes: 999) == 28800)
        let end = Date(timeIntervalSince1970: 1000)
        precondition(CaffeineTimer.remaining(deadline: end, now: end.addingTimeInterval(-0.2)) == 1)
        precondition(CaffeineTimer.remaining(deadline: end, now: end) == 0)
        precondition(CaffeineTimer.remaining(deadline: end, now: end.addingTimeInterval(60)) == 0)
        precondition(CaffeineTimer.clock(3661) == "01:01:01")
        print("PASS: bounded Caffeine duration, countdown rounding and expiry after wake")
    }
}
