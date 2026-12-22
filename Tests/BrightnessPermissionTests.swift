import AppKit
private var requests = 0
func CGPreflightListenEventAccess() -> Bool { false }
func CGRequestListenEventAccess() -> Bool { requests += 1; return false }
@main enum Check {
    static func main() {
        let keys = BrightnessKeys()
        keys.start()
        keys.start(retry: true)
        precondition(requests == 0 && !keys.isRunning)
        keys.start(requestPermission: true)
        precondition(requests == 1 && !keys.isRunning)
        keys.enabled = false
        keys.start(requestPermission: true)
        precondition(requests == 1 && !keys.isRunning)
        print("PASS: no prompts on launch, Retry or disabled keys, one explicit input request, denied stays inactive")
    }
}
