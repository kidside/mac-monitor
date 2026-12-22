import Foundation

enum CaffeineTimer {
    static func duration(minutes: Double) -> Int {
        guard minutes.isFinite else { return 3600 }
        return Int(min(480, max(5, (minutes / 5).rounded() * 5))) * 60
    }
    static func remaining(deadline: Date, now: Date) -> Int {
        max(0, Int(min(28800, ceil(deadline.timeIntervalSince(now)))))
    }
    static func clock(_ seconds: Int) -> String {
        let value = max(0, seconds)
        return String(format: "%02d:%02d:%02d", value / 3600, (value / 60) % 60, value % 60)
    }
}
