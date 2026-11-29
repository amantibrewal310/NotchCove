import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Coding agent that shelf items are handed to (menu bar → Agent).
enum CodingAgent: String, Setting {
    case claudeCode, codex, pi, openCode

    static let defaultsKey = "CodingAgent"
    static let defaultValue = CodingAgent.claudeCode

    var title: String {
        switch self {
        case .claudeCode: "Claude Code"
        case .codex: "Codex"
        case .pi: "Pi"
        case .openCode: "OpenCode"
        }
    }

    /// Short name for the shelf card.
    var shortTitle: String {
        switch self {
        case .claudeCode: "Claude"
        default: title
        }
    }

    /// Shell command that starts an interactive session, with the prompt read
    /// from `$NOTCHCOVE_PROMPT` when there is one.
    func command(withPrompt: Bool) -> String {
        let (binary, promptFlag) = switch self {
        case .claudeCode: ("claude", "")
        case .codex: ("codex", "")
        case .pi: ("pi", "")
        case .openCode: ("opencode", "--prompt ")
        }
        return withPrompt ? "\(binary) \(promptFlag)\"$NOTCHCOVE_PROMPT\"" : binary
    }
}

/// What the agent card does with items (menu bar → Agent Handoff).
enum AgentHandoffMode: String, Setting {
    case pasteIntoTerminal, newSession

    static let defaultsKey = "AgentHandoffMode"
    static let defaultValue = AgentHandoffMode.pasteIntoTerminal

    var title: String {
        switch self {
        case .pasteIntoTerminal: "Paste Into Open Terminal"
        case .newSession: "Start New Session"
        }
    }
}

/// Terminal app the agent runs in (menu bar → Agent Terminal). Only installed
/// ones are offered.
enum TerminalApp: String, Setting {
    case ghostty, iTerm, terminal, wezTerm, kitty, alacritty

    static let defaultsKey = "AgentTerminal"
    /// A third-party terminal someone installed is likely the one they use.
    static var defaultValue: TerminalApp { allCases.first(where: \.isInstalled) ?? .terminal }

    var title: String {
        switch self {
        case .ghostty: "Ghostty"
        case .iTerm: "iTerm"
        case .terminal: "Terminal"
        case .wezTerm: "WezTerm"
        case .kitty: "kitty"
        case .alacritty: "Alacritty"
        }
    }

    private var bundleId: String {
        switch self {
        case .ghostty: "com.mitchellh.ghostty"
        case .iTerm: "com.googlecode.iterm2"
        case .terminal: "com.apple.Terminal"
        case .wezTerm: "com.github.wez.wezterm"
        case .kitty: "net.kovidgoyal.kitty"
        case .alacritty: "org.alacritty"
        }
    }

    var appURL: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) }
    var isInstalled: Bool { appURL != nil }

    var runningApp: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first
    }

    /// Whether the terminal has a window, on any Space. Reading only owners and
    /// layers needs no Screen Recording permission.
    var hasWindow: Bool {
        guard let pid = runningApp?.processIdentifier,
              let windows = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        return windows.contains { window in
            guard window[kCGWindowOwnerPID as String] as? pid_t == pid,
                  window[kCGWindowLayer as String] as? Int == 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: CGFloat]
            else { return false }
            return (bounds["Height"] ?? 0) >= 100
        }
    }

    /// Brings the terminal to the front, then calls `done` once it is frontmost
    /// (or gave up after a second).
    func activate(then done: @escaping @MainActor () -> Void) {
        guard let appURL else { return NSSound.beep() }
        let bundleId = bundleId
        // Launch Services activates reliably, even from an app that isn't active.
        NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration()) { _, _ in
            Task { @MainActor in
                for _ in 0..<20 where NSWorkspace.shared.frontmostApplication?.bundleIdentifier != bundleId {
                    try? await Task.sleep(for: .milliseconds(50))
                }
                done()
            }
        }
    }

    /// Runs `script` in a new window. Ghostty, iTerm and Terminal open scripts
    /// like documents; the others take the command as launch arguments, and
    /// WezTerm and kitty hand it to their running instance.
    func run(script: URL, in directory: URL) {
        guard let appURL else { return NSSound.beep() }
        let config = NSWorkspace.OpenConfiguration()
        switch self {
        case .ghostty, .iTerm, .terminal:
            NSWorkspace.shared.open([script], withApplicationAt: appURL, configuration: config)
            return
        case .wezTerm:
            config.arguments = ["start", "--cwd", directory.path, "--", script.path]
        case .kitty:
            config.arguments = ["--single-instance", "--directory", directory.path, script.path]
        case .alacritty:
            config.arguments = ["--working-directory", directory.path, "-e", script.path]
        }
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: appURL, configuration: config)
    }
}

/// Hands shelf items to the chosen coding agent: pastes them into the open
/// terminal, or opens the agent in a new window with them as context.
/// Starts the user's own CLI: no API keys, no network, no Automation prompt.
@MainActor
enum AgentHandoff {
    static func handOff(_ urls: [URL]) {
        switch AgentHandoffMode.current {
        case .pasteIntoTerminal: pasteIntoTerminal(urls)
        case .newSession: startSession(urls)
        }
    }

    /// Pastes the paths into the terminal's front window, where an agent is
    /// likely running, without pressing Return so more can be typed. Starts a
    /// new session when the terminal has no window open.
    static func pasteIntoTerminal(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let terminal = TerminalApp.current
        guard terminal.hasWindow else { return startSession(urls) }

        // Escaped the way terminals write dropped files, so agents treat them
        // as paths (Claude Code attaches images it finds this way).
        let text = urls.map { $0.isFileURL ? escapedPath($0.path) : $0.absoluteString }.joined(separator: " ") + " "
        let pasteboard = NSPasteboard.general
        let saved = pasteboard.pasteboardItems?.map { item in
            item.types.compactMap { type in item.data(forType: type).map { (type, $0) } }
        } ?? []
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let changeCount = pasteboard.changeCount

        // Typing ⌘V takes Accessibility; without it the paths wait on the clipboard.
        guard canTypeKeys() else { return terminal.activate {} }
        terminal.activate {
            typeCommandV()
            // Gives the clipboard back, unless something else was copied meanwhile.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                guard pasteboard.changeCount == changeCount else { return }
                pasteboard.clearContents()
                pasteboard.writeObjects(saved.map { types in
                    let item = NSPasteboardItem()
                    for (type, data) in types { item.setData(data, forType: type) }
                    return item
                })
            }
        }
    }

    /// Opens a new terminal window running the agent, with the items in the prompt.
    static func startSession(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let agent = CodingAgent.current
        let fileURLs = urls.filter(\.isFileURL)
        let directory = workingDirectory(for: fileURLs)

        // A lone folder is a project to work in, not something to read.
        let isProject = urls.count == 1 && fileURLs.first.map(isDirectory) == true
        let prompt = isProject ? nil : self.prompt(for: urls)

        do {
            let script = try writeScript(agent: agent, prompt: prompt, directory: directory)
            TerminalApp.current.run(script: script, in: directory)
        } catch {
            clog("[Agent] \(error)")
            NSSound.beep()
        }
    }

    // MARK: Prompt

    private static let promptKey = "AgentPrompt"
    private static let defaultPrompt = "I've shared these from NotchCove. Read them, then ask me what I'd like to do:"

    /// Opening words of new sessions, set in menu bar → Edit Agent Prompt….
    static var customPrompt: String {
        UserDefaults.standard.string(forKey: promptKey) ?? defaultPrompt
    }

    private static func prompt(for urls: [URL]) -> String {
        let list = urls.map { "- " + ($0.isFileURL ? $0.path : $0.absoluteString) }.joined(separator: "\n")
        let intro = customPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        return intro.isEmpty ? list : "\(intro)\n\n\(list)"
    }

    private static var promptPanel: AgentPromptPanel?

    static func editPrompt() {
        if promptPanel == nil {
            promptPanel = AgentPromptPanel(prompt: customPrompt) { prompt in
                if let prompt {
                    UserDefaults.standard.set(prompt, forKey: promptKey)
                } else {
                    UserDefaults.standard.removeObject(forKey: promptKey)
                }
            }
        }
        promptPanel?.show()
    }

    // MARK: Paste

    private static var askedForAccessibility = false

    /// Whether NotchCove may type keys, asking for Accessibility once per launch.
    private static func canTypeKeys() -> Bool {
        if AXIsProcessTrusted() { return true }
        if !askedForAccessibility {
            askedForAccessibility = true
            AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        }
        return false
    }

    private static func typeCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: isDown)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }

    private static func escapedPath(_ path: String) -> String {
        let special = Set(" \t'\"\\()[]{}<>&;|$`!*?#~")
        return path.map { special.contains($0) ? "\\\($0)" : String($0) }.joined()
    }

    /// Deepest folder holding every item (a folder counts as itself), or home
    /// when that would be the disk root or /Users.
    private static func workingDirectory(for urls: [URL]) -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let dirs = urls.map { isDirectory($0) ? $0 : $0.deletingLastPathComponent() }
        guard var common = dirs.first?.standardizedFileURL.pathComponents else { return home }
        for dir in dirs.dropFirst() {
            let parts = dir.standardizedFileURL.pathComponents
            common = Array(zip(common, parts).prefix { $0 == $1 }.map(\.0))
        }
        guard common.count > 2 else { return home }
        return URL(fileURLWithPath: NSString.path(withComponents: common), isDirectory: true)
    }

    private static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// A self-deleting script that runs the agent through the user's login
    /// shell (so PATH from nvm, Homebrew etc. applies), then leaves that shell
    /// open. The prompt travels in an environment variable, so no quoting
    /// differs between zsh, bash and fish.
    private static func writeScript(agent: CodingAgent, prompt: String?, directory: URL) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("NotchCove", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let script = folder.appendingPathComponent("agent-\(UUID().uuidString.prefix(8)).command")

        var lines = [
            "#!/bin/zsh",
            "rm -f \"$0\"",
            "cd \(shellQuoted(directory.path)) || exit 1",
        ]
        if let prompt { lines.append("export NOTCHCOVE_PROMPT=\(shellQuoted(prompt))") }
        let run = "\(agent.command(withPrompt: prompt != nil)); exec $SHELL -l"
        lines.append("exec \"${SHELL:-/bin/zsh}\" -lic \(shellQuoted(run))")

        try (lines.joined(separator: "\n") + "\n").write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
        return script
    }

    private static func shellQuoted(_ string: String) -> String {
        "'" + string.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

/// Editor for the agent prompt. A non-activating panel, like the shelf: macOS
/// doesn't let NotchCove become the active app, but this still gets the keyboard.
private final class AgentPromptPanel: NSPanel {
    private let textView: NSTextView
    /// Called with the new prompt, or nil to go back to the default one.
    private let save: (String?) -> Void

    init(prompt: String, save: @escaping (String?) -> Void) {
        let scrollView = NSTextView.scrollableTextView()
        textView = scrollView.documentView as! NSTextView
        self.save = save
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 220),
            styleMask: [.titled, .closable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        title = "Agent Prompt"
        level = .modalPanel
        isReleasedWhenClosed = false
        hidesOnDeactivate = false

        let info = NSTextField(wrappingLabelWithString:
            "Starts new agent sessions, followed by the paths of the items. Leave it empty to send only the paths.")
        info.textColor = .secondaryLabelColor

        scrollView.borderType = .bezelBorder
        textView.isRichText = false
        textView.font = .systemFont(ofSize: NSFont.systemFontSize)
        textView.textContainerInset = NSSize(width: 4, height: 6)
        textView.string = prompt

        let useDefault = NSButton(title: "Use Default", target: self, action: #selector(useDefault))
        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel))
        cancel.keyEquivalent = "\u{1b}"
        // Return adds a line, so ⌘Return saves.
        let saveButton = NSButton(title: "Save", target: self, action: #selector(saveClicked))
        saveButton.keyEquivalent = "\r"
        saveButton.keyEquivalentModifierMask = .command
        saveButton.bezelColor = .controlAccentColor
        let buttons = NSStackView(views: [useDefault, NSView(), cancel, saveButton])

        let stack = NSStackView(views: [info, scrollView, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 16, right: 20)
        for view in [info, scrollView, buttons] {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -40).isActive = true
        }
        scrollView.heightAnchor.constraint(equalToConstant: 110).isActive = true
        contentView = stack
    }

    func show() {
        center()
        makeKeyAndOrderFront(nil)
        makeFirstResponder(textView)
        textView.selectAll(nil)
    }

    @objc private func saveClicked() { save(textView.string); close() }
    @objc private func useDefault() { save(nil); close() }
    @objc private func cancel() { close() }
}
