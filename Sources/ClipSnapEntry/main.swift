import AppKit
import ClipSnapKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = ClipSnapAppDelegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) {
        app.run()
    }
}
