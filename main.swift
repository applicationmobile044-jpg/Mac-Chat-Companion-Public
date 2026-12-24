import AppKit

let app = NSApplication.shared
let delegate = Companion()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
