import SwiftUI

/// Edit > Copy reaches the app only when no editor has selected text.
@MainActor
final class PassminAppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation, NSWindowDelegate {
    weak var session: Session?
    weak var store: ProStore?
    private var proWindow: NSWindow?
    private var helpWindow: NSWindow?

    var mainWindowIsActive: Bool {
        guard let window = NSApp.keyWindow else { return false }
        return window === NSApp.mainWindow && window.attachedSheet == nil
            && window !== proWindow && window !== helpWindow
    }

    private var canCopyResult: Bool {
        guard mainWindowIsActive, let session, let store else { return false }
        return store.canCopyResult(from: session)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.action != #selector(NSText.copy(_:)) || canCopyResult
    }

    @objc func copy(_ sender: Any?) {
        guard canCopyResult, let session else { return }
        store?.copyResult(from: session)
    }

    func showPro(_ store: ProStore) {
        if proWindow == nil {
            proWindow = makeWindow("Passmin Pro") { ProView(store: store, close: $0) }
        }
        proWindow?.makeKeyAndOrderFront(nil)
    }

    func showHelp() {
        if helpWindow == nil {
            helpWindow = makeWindow("Passmin Help") { PassminHelp(close: $0) }
        }
        helpWindow?.makeKeyAndOrderFront(nil)
    }

    private func makeWindow<Content: View>(_ title: String, content: (@escaping () -> Void) -> Content) -> NSWindow {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = title
        window.isReleasedWhenClosed = false
        window.delegate = self
        let view = NSHostingView(rootView: content { [weak window] in window?.performClose(nil) })
        window.contentView = view
        window.setContentSize(view.fittingSize)
        window.center()
        return window
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender !== proWindow || store?.progress == nil
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === proWindow {
            proWindow = nil
            store?.showingPro = false
        } else if window === helpWindow {
            helpWindow = nil
        }
    }

    func closeAuxiliaryWindows() {
        proWindow?.close()
        helpWindow?.close()
        PrivacyPolicyController.shared.close()
        MinToolsAboutPanelController.shared.close()
    }
}

@main
struct PassminApp: App {
    @NSApplicationDelegateAdaptor(PassminAppDelegate.self) private var delegate
    @StateObject private var session = Session()
    @StateObject private var store = ProStore()
    @State private var showingWelcome = false
    @State private var welcomeTitle = ""

    var body: some Scene {
        Window("Passmin", id: "main") {
            let welcome = store.access.trialWelcome()
            VStack(spacing: 0) {
                Workspace(session: session)
                if store.access.isFree() { AccessBanner() }
            }
            .environmentObject(store)
            .onAppear {
                delegate.session = session
                delegate.store = store
            }
            .task { await store.observePurchases() }
            .task { await store.refresh() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                Task { await store.refresh() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                Task { await store.refresh() }
            }
            .onChange(of: welcome, initial: true) { _, notice in
                // A purchase or trial expiry must not dismiss an alert while it opens.
                guard let notice, !showingWelcome else { return }
                welcomeTitle = notice.title
                showingWelcome = true
            }
            .alert(welcomeTitle, isPresented: $showingWelcome) {
                Button("Continue") { store.acceptWelcome() }
            } message: {
                Text("""
                You can copy as often as you like during the free trial. It ends automatically without starting a subscription or charging you.

                After the trial, you get one free copy per day across all three generator modes. Copying again that day requires Pro, even for the same result.

                You can always generate and reveal results for free. Converter copies are unlimited.
                """)
            }
            // Use onReceive to bring Pro forward even when showingPro is already true.
            .onReceive(store.$showingPro) { show in
                if show { delegate.showPro(store) }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                session.clear()
            }
            .onDisappear {
                delegate.closeAuxiliaryWindows()
                session.clear()
            }
        }
        .defaultSize(width: 886, height: 682)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Passmin") {
                    MinToolsAboutPanelController.shared.show(applicationName: "Passmin")
                }
                Divider()
                Button("Passmin Pro…") { store.showingPro = true }
                    .disabled(!store.access.isReady || (!store.showingPro && store.progress != nil))
                Button("Privacy Policy…") { PrivacyPolicyController.shared.show() }
            }
            CommandGroup(replacing: .help) {
                Button("Passmin Help") { delegate.showHelp() }
                    .keyboardShortcut("?", modifiers: .command)
                    .disabled(!store.access.isReady)
            }
            CommandGroup(replacing: .newItem) { }
            CommandMenu("Tools") {
                ForEach(Array(Tool.allCases.enumerated()), id: \.element) { index, tool in
                    Button(tool.rawValue) {
                        guard delegate.mainWindowIsActive else { return }
                        session.tool = tool
                    }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))))
                }
                Divider()
                ForEach(Array(OutputKind.allCases.enumerated()), id: \.element) { index, kind in
                    Button(kind.rawValue) {
                        guard delegate.mainWindowIsActive else { return }
                        session.selectGeneratorMode(kind)
                    }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.option, .command])
                }
                Divider()
                Button("Generate Again") {
                    guard delegate.mainWindowIsActive else { return }
                    session.generate()
                }
                .keyboardShortcut("r")
                .disabled(session.tool != .generator)
                Button(session.revealed ? "Hide Result" : "Reveal Result") {
                    guard delegate.mainWindowIsActive else { return }
                    session.revealed.toggle()
                }
                .keyboardShortcut("y")
                .disabled(session.tool != .generator || session.result.isEmpty)
                Button("Clear All") {
                    guard delegate.mainWindowIsActive else { return }
                    session.clear()
                }
                .keyboardShortcut("k")
            }
        }
    }
}

/// Keep instructions and the bundled attribution available offline.
struct PassminHelp: View {
    let close: () -> Void

    static let credits: String = {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "Credits", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return "Passmin couldn’t load the word list credits."
        }
        return text
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Passmin Help").font(.title2.bold())
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Use ⌥⌘1 for passphrases, ⌥⌘2 for passwords or ⌥⌘3 for PINs. These shortcuts work from either tool.")
                    Text("In Generator, press ⌘R for a new result. Changing modes or generator settings also replaces the result. Passmin keeps no history.")
                    Text("Press ⌘Y to reveal or hide the same result. Each mode remembers your choice, even after you quit.")
                    Text("⌘C copies selected text as usual, without a timer. In Generator, if nothing is selected, ⌘C copies the current result even when it’s hidden.")
                    Text("In Converter, enter a service name to see its phone keypad digits and their sum. Anyone who knows the name gets the same digits. Click a value to copy it.")
                    Text("Passmin clears copied results and Converter values after 30 seconds or when you quit, whichever comes first. You can paste repeatedly until then. Newer clipboard contents stay untouched.")
                    Text("The Mac App Store trial lasts 30 days from the original download. After that, you get one free copy per day across all three generator modes. Only successful copies count. Copying again before local midnight requires Pro, even for the same result. Converter copies are unlimited.")
                    Text("⌘K clears the result, service name and Passmin’s clipboard copy. It keeps your settings and leaves the daily limit unchanged.")
                    Text("Word list credits").font(.headline)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Self.credits.split(separator: "\n"), id: \.self) { line in
                            if line.hasPrefix("https://"), let url = URL(string: String(line)) {
                                Link(String(line), destination: url)
                            } else {
                                Text(verbatim: String(line))
                            }
                        }
                    }
                    .font(.callout)
                    .textSelection(.enabled)
                }
            }
            Button("OK", action: close)
                .keyboardShortcut(.defaultAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(24)
        .frame(width: 520, height: 460)
    }
}

struct Workspace: View {
    @ObservedObject var session: Session

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
                .ignoresSafeArea(.container, edges: .top)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(session.tool.rawValue).font(.system(size: 25, weight: .bold, design: .rounded))
                    Spacer()
                    if session.copied {
                        Label("Copied for 30 seconds", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 28).padding(.vertical, 14)
                ScrollView {
                    Group {
                        switch session.tool {
                        case .generator: GeneratorView(session: session)
                        case .converter: Converter(session: session)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28).padding(.bottom, 26)
                    .id(session.sessionID)
                }
                .id(session.tool)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 806, minHeight: 570)
        .contentShape(Rectangle())
        .onTapGesture {
            guard let window = NSApp.keyWindow, window.firstResponder is NSTextView else { return }
            window.makeFirstResponder(nil)
        }
        .alert("Couldn’t copy to the clipboard.", isPresented: $session.copyFailed) { }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 9) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 38, height: 38)
                Text("Passmin").font(.system(size: 21, weight: .bold, design: .rounded))
            }
            .padding(.leading, 4).padding(.bottom, 22)
            ForEach(Tool.allCases) { tool in
                SidebarRow(tool: tool, selected: tool == session.tool) {
                    session.tool = tool
                }
            }
            Spacer()
            Button { session.clear() } label: {
                Label("Clear All", systemImage: "eraser")
                    .fontWeight(.semibold)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 9)
        }
        .padding(.top, 18).padding(.bottom, 22).padding(.horizontal, 12)
        .frame(width: 184)
        .background(SidebarTheme.background.ignoresSafeArea(.container, edges: .top))
    }
}

/// Use the same row colors in both appearances as Agemin and Netmin.
private enum SidebarTheme {
    static let background = adaptive(light: 0xF5F5F7, dark: 0x232325)
    static let selection = adaptive(light: 0xE3ECFA, dark: 0x22324A)
    static let hover = adaptive(light: 0xEDEDF0, dark: 0x2C2C2E)

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let value = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
                           green: CGFloat((value >> 8) & 0xFF) / 255,
                           blue: CGFloat(value & 0xFF) / 255, alpha: 1)
        })
    }
}

private struct SidebarRow: View {
    let tool: Tool
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        let tile = RoundedRectangle(cornerRadius: 28 * 0.27, style: .continuous)
        let tint = Color(nsColor: selected ? .controlAccentColor : .secondaryLabelColor)
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: tool.symbol)
                    .font(.system(size: 28 * 0.44, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(tint.opacity(0.12), in: tile)
                    .overlay(tile.stroke(tint.opacity(contrast == .increased ? 0.42 : 0.12),
                                         lineWidth: contrast == .increased ? 1.5 : 1))
                Text(tool.rawValue)
                    .font(.system(size: 13.5, weight: selected ? .semibold : .regular))
                    .foregroundStyle(Color(nsColor: .labelColor))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 42)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .background(selected ? SidebarTheme.selection : hovering ? SidebarTheme.hover : .clear, in: shape)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .animation(.easeOut(duration: 0.12), value: selected)
    }
}
