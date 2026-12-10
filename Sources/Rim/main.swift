import AppKit

if CommandLine.arguments.contains("--probe") {
    // Diagnostics: confirms the private frameworks respond on this macOS build.
    print("volume:", Volume.get().map { String(format: "%.2f", $0) } ?? "unavailable", "muted:", Volume.isMuted())
    print("brightness:", Brightness.get().map { String(format: "%.2f", $0) } ?? "unavailable")
    var frames = 0
    var lastPrint = Date.distantPast
    let count = TouchSource.start { frame in
        frames += 1
        guard !frame.states.isEmpty, Date().timeIntervalSince(lastPrint) > 0.25 else { return }
        lastPrint = Date()
        let desc = frame.touches.map { String(format: "(%.2f, %.2f)", $0.x, $0.y) }.joined(separator: " ")
        print("device \(frame.device) states \(frame.states) touching \(desc)")
    }
    print("trackpads started:", count)
    let seconds = Double(CommandLine.arguments.last.flatMap(Double.init) ?? 10)
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
        print("frames received:", frames)
        exit(0)
    }
    dispatchMain()
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
