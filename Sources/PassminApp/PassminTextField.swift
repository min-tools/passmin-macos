import Combine
import SwiftUI

struct PassminTextField: View {
    let placeholder: String
    @Binding var text: String
    var plain = false
    var focusOnAppear = false
    @State private var focused = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        StableTextInput(placeholder: placeholder, text: $text, plain: plain,
                        focusOnAppear: focusOnAppear, focused: $focused)
            .frame(height: StableTextInput.height)
            .padding(.horizontal, plain ? 0 : 6)
            .padding(.vertical, plain ? 0 : 2)
            .background {
                if !plain {
                    shape.fill(Color(nsColor: .textBackgroundColor))
                    shape.stroke(focused ? Color.accentColor : .primary.opacity(0.1),
                                 lineWidth: focused ? 1.5 : 1)
                }
            }
    }
}

/// Keep one editor visible so gaining focus doesn't briefly replace the field.
private struct StableTextInput: NSViewRepresentable {
    static let height: CGFloat = 20
    let placeholder: String
    @Binding var text: String
    let plain: Bool
    let focusOnAppear: Bool
    @Binding var focused: Bool

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false

        let editor = context.coordinator.editor
        let font = plain ? NSFont.systemFont(ofSize: 17, weight: .medium) : .systemFont(ofSize: NSFont.systemFontSize)
        editor.font = font
        editor.textColor = .labelColor
        editor.insertionPointColor = .controlAccentColor
        editor.drawsBackground = false
        editor.isRichText = false
        editor.importsGraphics = false
        editor.allowsUndo = true
        editor.isContinuousSpellCheckingEnabled = false
        editor.isGrammarCheckingEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isAutomaticTextCompletionEnabled = false
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticDataDetectionEnabled = false

        // Clip a single line and scroll sideways as the insertion point moves.
        editor.isVerticallyResizable = false
        editor.isHorizontallyResizable = true
        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        editor.textContainerInset = NSSize(width: 0, height: floor((Self.height - lineHeight) / 2))
        editor.textContainer?.lineFragmentPadding = 0
        editor.textContainer?.widthTracksTextView = false
        editor.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainer?.maximumNumberOfLines = 1
        editor.textContainer?.lineBreakMode = .byClipping
        editor.minSize = NSSize(width: 0, height: Self.height)
        editor.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: Self.height)
        editor.frame = NSRect(x: 0, y: 0, width: 1, height: Self.height)
        editor.placeholder = NSAttributedString(string: placeholder, attributes: [
            .font: font, .foregroundColor: NSColor.placeholderTextColor
        ])
        editor.setAccessibilityRole(.textField)
        editor.setAccessibilityPlaceholderValue(placeholder)
        editor.delegate = context.coordinator
        editor.needsInitialFocus = focusOnAppear
        if !plain { editor.onFocusChange = { focused = $0 } }
        scroll.documentView = editor
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.text = $text
        let editor = context.coordinator.editor
        // Keep the selection while typing. A reset invalidates the old undo ranges.
        if editor.string != text, !editor.hasMarkedText() {
            editor.string = text
            context.coordinator.history.removeAllActions()
            editor.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
            editor.needsDisplay = true
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        let editor = StableInputTextView(frame: .zero)
        let history = UndoManager()
        var text: Binding<String>

        init(text: Binding<String>) { self.text = text }

        func undoManager(for view: NSTextView) -> UndoManager? { history }

        func textDidChange(_ notification: Notification) {
            guard !editor.hasMarkedText() else { return }
            text.wrappedValue = String(editor.string.map { $0.isNewline ? " " : $0 })
        }
    }
}

private final class StableInputTextView: NSTextView {
    var placeholder: NSAttributedString?
    var onFocusChange: ((Bool) -> Void)?
    var needsInitialFocus = false
    private var keyWindowObserver: AnyCancellable?

    // Hide the empty input-source popup that can flash beside the caret on cold launch.
    override func preferredTextAccessoryPlacement() -> NSTextCursorAccessoryPlacement { .invisible }

    // Let the first click place the caret even when it also activates Passmin.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // With just a caret, let AppKit look further up the responder chain for Copy.
    override func responds(to action: Selector!) -> Bool {
        if action == #selector(NSText.copy(_:)), selectedRange().length == 0 { return false }
        return super.responds(to: action)
    }

    // Leave the inputs idle while AppKit picks the window's first responder.
    override var acceptsFirstResponder: Bool {
        window?.isVisible == true && super.acceptsFirstResponder
    }

    // Converter can appear in an active window or before the window opens.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        keyWindowObserver = nil
        guard needsInitialFocus, let window else { return }
        keyWindowObserver = NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification, object: window)
            .sink { [weak self] _ in self?.focusWhenReady() }
        focusWhenReady()
    }

    private func focusWhenReady() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.needsInitialFocus, let window = self.window,
                  window.isVisible, window.isKeyWindow else { return }
            window.makeFirstResponder(self)
        }
    }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        needsInitialFocus = false
        keyWindowObserver = nil
        DispatchQueue.main.async { [weak self] in self?.onFocusChange?(true) }
        return true
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        DispatchQueue.main.async { [weak self] in self?.onFocusChange?(false) }
        return true
    }

    override func insertTab(_ sender: Any?) { window?.selectNextKeyView(sender) }
    override func insertBacktab(_ sender: Any?) { window?.selectPreviousKeyView(sender) }
    override func insertNewline(_ sender: Any?) { window?.makeFirstResponder(nil) }

    override func didChangeText() {
        super.didChangeText()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if string.isEmpty { placeholder?.draw(at: textContainerOrigin) }
    }
}
