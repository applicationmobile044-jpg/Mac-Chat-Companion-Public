import AppKit
import WebKit
import Vision

// The remote web page has no script-message handler and no access to the runner.
// The only path to Process is the native run button and explicit native approval.
final class Companion: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate {
    let chatURL = URL(string: "https://chatgpt.com/")!
    let codexURL = URL(string: "https://chatgpt.com/codex")!
    let browserState = NSTextField(wrappingLabelWithString: "ChatGPT : utilise ton navigateur habituel pour une connexion fiable.")
    var browserTimeout: Timer?
    var browserAttempt = 0
    var embeddedActive = false
    var window: NSWindow!
    var web: WKWebView!
    let command = NSTextView()
    let output = NSTextView()
    let status = NSTextField(labelWithString: "Prêt")
    let folderStatus = NSTextField(labelWithString: "Dossier personnel")
    let runButton = NSButton(title: "Vérifier et exécuter…", target: nil, action: nil)
    let stopButton = NSButton(title: "Arrêter", target: nil, action: nil)
    var folder = FileManager.default.homeDirectoryForCurrentUser
    var child: Process?
    var pipe: Pipe?
    var ocrBusy = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 740),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "Mac Chat Companion — client non officiel"
        window.minSize = NSSize(width: 720, height: 460)
        window.center()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        // No JavaScript bridge, no localhost HTTP server, no credential interception.
        let embeddedWebView = WKWebView(frame: .zero, configuration: config)
        web = embeddedWebView
        embeddedWebView.navigationDelegate = self
        embeddedWebView.uiDelegate = self
        let browserButtons = NSStackView(views: [
            button("Ouvrir ChatGPT", #selector(openBrowser)),
            button("Améliorer avec Codex", #selector(openCodex))
        ])
        browserButtons.orientation = .horizontal
        browserButtons.spacing = 6
        let webControls = NSStackView(views: [
            button("Essayer intégré", #selector(home)),
            button("←", #selector(back)),
            button("Actualiser", #selector(reloadPage)),
            button("Diagnostic", #selector(copyBrowserDiagnostic))
        ])
        webControls.orientation = .horizontal
        webControls.spacing = 6
        let browserGuide = NSTextField(wrappingLabelWithString:
            "Sur Catalina, l’ancien moteur WebKit peut rester blanc. Ouvre ChatGPT dans ton navigateur habituel (Firefox, si disponible). Pour modifier les sources, ouvre Codex et connecte uniquement Mac-Chat-Companion-Public. Relis les changements avant de les accepter.")
        browserGuide.textColor = .secondaryLabelColor
        let left = NSStackView(views: [browserButtons, browserState, browserGuide, webControls, embeddedWebView])
        left.orientation = .vertical
        left.alignment = .leading
        left.spacing = 8
        let browserViews: [NSView] = [browserState, browserGuide, embeddedWebView]
        for v in browserViews {
            v.widthAnchor.constraint(equalTo: left.widthAnchor).isActive = true
        }
        embeddedWebView.isHidden = true
        embeddedWebView.setContentHuggingPriority(.defaultLow, for: .vertical)
        let headline = NSTextField(labelWithString: "Console locale")
        headline.font = .boldSystemFont(ofSize: 20)
        let explanation = NSTextField(wrappingLabelWithString: "Demande à ChatGPT de proposer une commande. Copie-la ici, vérifie-la puis autorise son exécution. Le site ne peut rien lancer directement.")
        explanation.textColor = .secondaryLabelColor
        let editor = scroll(command, editable: true)
        editor.heightAnchor.constraint(greaterThanOrEqualToConstant: 92).isActive = true
        let logs = scroll(output, editable: false)
        logs.heightAnchor.constraint(greaterThanOrEqualToConstant: 100).isActive = true
        output.string = "Aucun résultat pour le moment."
        runButton.target = self
        runButton.action = #selector(confirmRun)
        stopButton.target = self
        stopButton.action = #selector(stop)
        stopButton.isEnabled = false
        let controls = NSStackView(views: [runButton, stopButton])
        controls.orientation = .horizontal
        let diagnostics = NSStackView(views: [
            button("Infos Mac", #selector(diagnostic)), button("Dossier…", #selector(chooseFolder))
        ])
        diagnostics.orientation = .horizontal
        let ocrControls = NSStackView(views: [button("OCR image…", #selector(chooseImage)), button("Capturer une zone…", #selector(captureZone))])
        ocrControls.orientation = .horizontal
        let right = NSStackView(views: [headline, explanation, diagnostics, ocrControls, folderStatus,
                                        editor, controls, status, logs, button("Copier le résultat", #selector(copyLogs))])
        right.orientation = .vertical
        right.alignment = .leading
        right.spacing = 10
        for v in [explanation, editor, logs] {
            v.widthAnchor.constraint(equalTo: right.widthAnchor).isActive = true
        }
        right.widthAnchor.constraint(greaterThanOrEqualToConstant: 300).isActive = true
        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin
        split.addArrangedSubview(padded(left))
        split.addArrangedSubview(padded(right))
        window.contentView = split
        split.setPosition(690, ofDividerAt: 0)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        // Ne pas démarrer WebKit automatiquement sur Catalina.
    }

    private func padded(_ content: NSView) -> NSView {
        let v = NSView()
        content.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -12),
            content.topAnchor.constraint(equalTo: v.topAnchor, constant: 12),
            content.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -12)
        ])
        return v
    }

    private func button(_ title: String, _ action: Selector) -> NSButton {
        return NSButton(title: title, target: self, action: action)
    }

    private func scroll(_ view: NSTextView, editable: Bool) -> NSScrollView {
        let scroller = NSScrollView()
        scroller.borderType = .bezelBorder
        scroller.hasVerticalScroller = true
        view.isEditable = editable
        view.isRichText = false
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        view.isVerticallyResizable = true
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        scroller.documentView = view
        return scroller
    }

    @objc func home() {
        embeddedActive = true
        web.isHidden = false
        browserState.stringValue = "Connexion intégrée en cours…"
        armBrowserTimeout()
        web.load(URLRequest(url: chatURL, timeoutInterval: 25))
    }

    @objc func back() {
        guard embeddedActive, web.canGoBack else { return }
        web.goBack()
    }

    @objc func reloadPage() {
        guard embeddedActive else { home(); return }
        armBrowserTimeout()
        web.reload()
    }

    @objc func openBrowser() {
        let opened = NSWorkspace.shared.open(chatURL)
        browserState.stringValue = opened
            ? "ChatGPT ouvert dans ton navigateur. La console reste disponible ici."
            : "Impossible d’ouvrir le navigateur. Ouvre https://chatgpt.com dans Firefox."
    }

    @objc func openCodex() {
        let opened = NSWorkspace.shared.open(codexURL)
        browserState.stringValue = opened
            ? "Codex ouvert : connecte le dépôt Mac-Chat-Companion-Public et demande un correctif."
            : "Ouvre https://chatgpt.com/codex dans ton navigateur."
    }

    @objc func copyBrowserDiagnostic() {
        let report = "Mac Chat Companion\nmacOS " + ProcessInfo.processInfo.operatingSystemVersionString
            + "\nÉtat : " + browserState.stringValue
            + "\nDépôt public : applicationmobile044-jpg/Mac-Chat-Companion-Public"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)
        browserState.stringValue = "Diagnostic copié (sans compte ni contenu du chat)."
    }

    private func armBrowserTimeout() {
        browserTimeout?.invalidate()
        browserAttempt += 1
        let attempt = browserAttempt
        browserTimeout = Timer.scheduledTimer(withTimeInterval: 25, repeats: false) { [weak self] _ in
            guard let self = self, self.embeddedActive, self.browserAttempt == attempt else { return }
            self.showBrowserFailure("Chargement intégré trop long (25 s).")
        }
    }

    private func showBrowserFailure(_ reason: String) {
        browserTimeout?.invalidate()
        browserTimeout = nil
        embeddedActive = false
        web.stopLoading()
        web.isHidden = true
        browserState.stringValue = reason + " Utilise Ouvrir ChatGPT pour continuer."
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        guard embeddedActive else { return }
        browserState.stringValue = "Chargement intégré…"
        armBrowserTimeout()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard embeddedActive else { return }
        browserTimeout?.invalidate()
        browserTimeout = nil
        browserState.stringValue = "Navigation terminée. Si la page reste blanche, ouvre ChatGPT dans ton navigateur."
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        reportBrowserError(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        reportBrowserError(error)
    }

    private func reportBrowserError(_ error: Error) {
        guard embeddedActive else { return }
        let e = error as NSError
        if e.domain == NSURLErrorDomain && e.code == NSURLErrorCancelled { return }
        showBrowserFailure("Erreur WebKit : " + e.domain + " (" + String(e.code) + ").")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard embeddedActive else { return }
        showBrowserFailure("Le processus WebKit s’est arrêté.")
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Only normal HTTPS browsing; never open a file or custom URL scheme from the page.
        guard navigationAction.request.url?.scheme == "https" else {
            decisionHandler(.cancel); return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url, url.scheme == "https" {
            webView.load(navigationAction.request)
        }
        return nil
    }

    @objc func diagnostic() {
        command.string = "sw_vers\nuname -m\ndf -h ."
    }

    @objc func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder
        if panel.runModal() == .OK, let url = panel.url {
            folder = url
            folderStatus.stringValue = url.path
            folderStatus.toolTip = url.path
        }
    }

    @objc func chooseImage() {
        guard child == nil, !ocrBusy else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedFileTypes = ["png", "jpg", "jpeg", "tiff", "heic", "bmp"]
        if panel.runModal() == .OK, let url = panel.url {
            recognizeImage(url, removeAfter: false)
        }
    }

    @objc func captureZone() {
        guard child == nil, !ocrBusy else { return }
        let alert = NSAlert()
        alert.messageText = "Capturer une zone pour en lire le texte ?"
        alert.informativeText = "Le Mac te demandera de sélectionner une zone. L’image et son texte restent locaux. Tu peux ensuite relire et copier le texte."
        alert.addButton(withTitle: "Annuler")
        alert.addButton(withTitle: "Sélectionner")
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("macchat-ocr-" + UUID().uuidString + ".png")
        ocrBusy = true
        runButton.isEnabled = false
        status.stringValue = "Sélection d’une zone…"
        DispatchQueue.global(qos: .userInitiated).async {
            let capture = Process()
            capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            capture.arguments = ["-i", "-x", tmp.path]
            do {
                try capture.run()
                capture.waitUntilExit()
                let success = capture.terminationStatus == 0 && FileManager.default.fileExists(atPath: tmp.path)
                DispatchQueue.main.async {
                    if success {
                        self.recognizeImage(tmp, removeAfter: true)
                    } else {
                        try? FileManager.default.removeItem(at: tmp)
                        self.ocrBusy = false
                        self.runButton.isEnabled = true
                        self.status.stringValue = "Capture annulée ou indisponible."
                    }
                }
            } catch {
                try? FileManager.default.removeItem(at: tmp)
                DispatchQueue.main.async {
                    self.ocrBusy = false
                    self.runButton.isEnabled = true
                    self.status.stringValue = "Capture impossible : " + error.localizedDescription
                }
            }
        }
    }

    private func recognizeImage(_ url: URL, removeAfter: Bool) {
        ocrBusy = true
        runButton.isEnabled = false
        status.stringValue = "Lecture de l’image sur ce Mac…"
        DispatchQueue.global(qos: .userInitiated).async {
            defer { if removeAfter { try? FileManager.default.removeItem(at: url) } }
            var recognized = ""
            var errorText: String?
            do {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                try VNImageRequestHandler(url: url, options: [:]).perform([request])
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                recognized = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
            } catch {
                errorText = error.localizedDescription
            }
            let result = recognized
            let failure = errorText
            DispatchQueue.main.async {
                self.output.string = failure == nil ? (result.isEmpty ? "(aucun texte reconnu)" : result) : "(aucun résultat)"
                self.status.stringValue = failure.map { "OCR : " + $0 } ?? "OCR terminé — relis le texte avant de le copier."
                self.ocrBusy = false
                self.runButton.isEnabled = true
            }
        }
    }

    @objc func confirmRun() {
        guard child == nil, !ocrBusy else { return }
        let text = command.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 4096 else {
            status.stringValue = "Commande vide ou trop longue (4 Ko max)."; return
        }
        let approvedFolder = folder
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Autoriser cette commande sur ton Mac ?"
        alert.informativeText = "Elle s’exécutera avec tes droits dans :\n" + approvedFolder.path +
            "\n\nUne commande peut modifier ou effacer tes fichiers. Vérifie tout le texte. Aucun accès administrateur n’est demandé par cette application."
        let details = NSTextView()
        let scrolling = scroll(details, editable: false)
        scrolling.frame = NSRect(x: 0, y: 0, width: 460, height: 140)
        details.string = text
        alert.accessoryView = scrolling
        alert.addButton(withTitle: "Annuler")
        alert.addButton(withTitle: "Exécuter")
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        execute(text, directory: approvedFolder)
    }

    private func execute(_ text: String, directory: URL) {
        let p = Process()
        let out = Pipe()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = ["-c", text]
        p.currentDirectoryURL = directory
        // Do not inherit unrelated application credentials or environment variables.
        p.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin:/opt/homebrew/bin",
                         "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
                         "LANG": "en_US.UTF-8"]
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = out
        p.standardError = out
        output.string = ""
        child = p
        pipe = out
        runButton.isEnabled = false
        stopButton.isEnabled = true
        status.stringValue = "Exécution…"
        do {
            try p.run()
            out.fileHandleForWriting.closeFile()
        } catch {
            out.fileHandleForWriting.closeFile()
            child = nil
            pipe = nil
            status.stringValue = "Erreur : " + error.localizedDescription
            runButton.isEnabled = true
            stopButton.isEnabled = false
            return
        }
        // Read to EOF on a background queue rather than buffering unbounded stdout.
        let reader = out.fileHandleForReading
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var buffer = Data()
            var dropped = false
            while true {
                let chunk = reader.availableData
                if chunk.isEmpty { break }
                let room = max(0, 256_000 - buffer.count)
                buffer.append(chunk.prefix(room))
                if chunk.count > room { dropped = true }
            }
            p.waitUntilExit()
            let result = String(decoding: buffer, as: UTF8.self)
                + (dropped ? "\n[Sortie tronquée à 256 Ko]" : "")
            DispatchQueue.main.async {
                guard let self = self, self.child === p else { return }
                self.output.string = result.isEmpty ? "(aucune sortie)" : result
                self.status.stringValue = "Terminé — code " + String(p.terminationStatus)
                self.child = nil
                self.pipe = nil
                self.runButton.isEnabled = true
                self.stopButton.isEnabled = false
            }
        }

    }

    @objc func stop() {
        if let process = child, process.isRunning {
            process.terminate()
            status.stringValue = "Arrêt demandé. Des sous-processus peuvent encore être actifs."
        }
    }

    @objc func copyLogs() {
        let alert = NSAlert()
        alert.messageText = "Copier le résultat ?"
        alert.informativeText = "Vérifie qu'il ne contient pas de donnée privée avant de le coller dans le chat."
        alert.addButton(withTitle: "Copier")
        alert.addButton(withTitle: "Annuler")
        if alert.runModal() == .alertFirstButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(output.string, forType: .string)
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { return true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if child?.isRunning == true {
            let alert = NSAlert()
            alert.messageText = "Une commande tourne encore"
            alert.informativeText = "Arrête-la et attends la fin avant de fermer."
            alert.runModal()
            return .terminateCancel
        }
        return .terminateNow
    }
}
