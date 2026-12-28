import AppKit

private final class PrivacyPolicyPanel: NSPanel {
    override func cancelOperation(_ sender: Any?) { close() }
}

/// One native window surface keeps the policy title bar and document visually connected.
private final class PrivacyPolicyBackgroundView: NSView {
    private final class HairlineView: NSView {
        override func draw(_ dirtyRect: NSRect) {
            let thickness = 1 / (window?.backingScaleFactor ?? 2)
            NSColor.separatorColor.setFill()
            NSRect(
                x: 0,
                y: bounds.height - thickness,
                width: bounds.width,
                height: thickness
            ).fill()
        }

        override func viewDidChangeEffectiveAppearance() {
            super.viewDidChangeEffectiveAppearance()
            needsDisplay = true
        }
    }

    private let hairline = HairlineView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        installMaterial()
        installHairline()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        installMaterial()
        installHairline()
    }

    private func installMaterial() {
        let material = NSVisualEffectView()
        material.material = .windowBackground
        material.blendingMode = .withinWindow
        material.state = .active
        material.translatesAutoresizingMaskIntoConstraints = false
        addSubview(material)
        NSLayoutConstraint.activate([
            material.topAnchor.constraint(equalTo: topAnchor),
            material.leadingAnchor.constraint(equalTo: leadingAnchor),
            material.trailingAnchor.constraint(equalTo: trailingAnchor),
            material.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    private func installHairline() {
        hairline.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hairline)
        NSLayoutConstraint.activate([
            hairline.leadingAnchor.constraint(equalTo: leadingAnchor),
            hairline.trailingAnchor.constraint(equalTo: trailingAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 1)
        ])
    }

    func pinHairline(to titlebarBottom: NSLayoutYAxisAnchor) {
        hairline.topAnchor.constraint(equalTo: titlebarBottom).isActive = true
    }
}

private func privacyPolicyContentSize(_ size: NSSize, in window: NSWindow) -> NSSize {
    let titlebarHeight = max(
        0,
        (window.contentView?.bounds.height ?? 0) - window.contentLayoutRect.height
    )
    return NSSize(width: size.width, height: size.height + titlebarHeight)
}

private func installPrivacyPolicyContent(in window: NSWindow) -> NSView {
    window.titlebarAppearsTransparent = true
    window.titlebarSeparatorStyle = .none
    window.styleMask.insert(.fullSizeContentView)

    let surface = PrivacyPolicyBackgroundView(frame: window.contentView?.bounds ?? .zero)
    window.contentView = surface

    let content = NSView(frame: window.contentLayoutRect)
    content.translatesAutoresizingMaskIntoConstraints = false
    surface.addSubview(content)
    if let guide = window.contentLayoutGuide as? NSLayoutGuide {
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: guide.topAnchor),
            content.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: surface.bottomAnchor)
        ])
        surface.pinHairline(to: content.topAnchor)
    }
    return content
}

@MainActor
final class PrivacyPolicyController: NSObject, NSTextViewDelegate {
    static let shared = PrivacyPolicyController()
    private static let policyTitle = "Privacy Policy"
    private var window: NSPanel?
    private var textView: NSTextView!

    func show() {
        if window == nil { buildWindow() }
        if window?.isVisible != true { window?.center() }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        resetDocumentGeometry()
        DispatchQueue.main.async { [weak self] in self?.resetDocumentGeometry() }
    }

    @objc func close() {
        window?.close()
    }

    // The read-only document receives Return before the default OK button.
    func textView(_ textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard command == #selector(NSResponder.insertNewline(_:)) else { return false }
        close()
        return true
    }

    private func buildWindow() {
        let panel = PrivacyPolicyPanel(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 580),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.title = Self.policyTitle
        panel.isReleasedWhenClosed = false
        panel.worksWhenModal = true
        panel.hidesOnDeactivate = false
        let content = installPrivacyPolicyContent(in: panel)
        panel.setContentSize(privacyPolicyContentSize(
            NSSize(width: 640, height: 580),
            in: panel
        ))
        panel.contentMinSize = privacyPolicyContentSize(
            NSSize(width: 420, height: 320),
            in: panel
        )

        let scroll = NSTextView.scrollableTextView()
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder

        guard let policyTextView = scroll.documentView as? NSTextView else {
            preconditionFailure("NSTextView.scrollableTextView() must contain an NSTextView")
        }
        textView = policyTextView
        textView.delegate = self
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.textContainerInset = NSSize(width: 28, height: 24)
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.maxSize = NSSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        )
        textView.textStorage?.setAttributedString(Self.policyText)
        textView.setAccessibilityLabel(Self.policyTitle)

        let close = NSButton(
            title: "OK",
            target: self,
            action: #selector(PrivacyPolicyController.close)
        )
        close.bezelStyle = .rounded
        close.keyEquivalent = "\r"

        for view in [scroll, close] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: content.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: close.topAnchor, constant: -14),
            close.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -28),
            close.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24)
        ])
        window = panel
    }

    /// Match the document width to the visible clip view and always open at its top-left edge.
    private func resetDocumentGeometry() {
        guard let scroll = textView.enclosingScrollView else { return }
        window?.contentView?.layoutSubtreeIfNeeded()
        let width = max(1, scroll.contentSize.width)
        textView.setFrameSize(NSSize(width: width, height: textView.frame.height))
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    static let policyText: NSAttributedString = {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "PRIVACY", withExtension: "md"),
              let policy = try? String(contentsOf: url, encoding: .utf8),
              !policy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return attributedPolicy("# Passmin Privacy Policy\n\nPassmin couldn’t load the privacy policy.")
        }
        return attributedPolicy(policy)
    }()

    /// Use the headings and paragraphs from the bundled policy.
    private static func attributedPolicy(_ markdown: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let normalized = markdown.replacingOccurrences(of: "\r\n", with: "\n")
        for block in normalized.components(separatedBy: "\n\n") {
            var text = block.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            let heading = text.prefix { $0 == "#" }.count
            let isHeading = (1...6).contains(heading) && text.dropFirst(heading).first == " "
            if isHeading { text = String(text.dropFirst(heading + 1)) }
            text = text.replacingOccurrences(of: "\n", with: " ")

            let size: CGFloat = isHeading ? (heading == 1 ? 24 : heading == 2 ? 18 : 15) : 14
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 4
            paragraph.paragraphSpacing = isHeading ? 12 : 18
            paragraph.paragraphSpacingBefore = isHeading && result.length > 0 ? 8 : 0
            result.append(NSAttributedString(string: text + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: size, weight: isHeading ? .semibold : .regular),
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: paragraph
            ]))
        }
        return result
    }
}
