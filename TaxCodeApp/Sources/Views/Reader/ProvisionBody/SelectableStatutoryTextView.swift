//
//  SelectableStatutoryTextView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

#if os(macOS)
import AppKit

struct SelectableStatutoryTextView: NSViewRepresentable {
    let attributedText: AttributedString
    let fontSize: Double
    let citations: [CitationTarget]
    let searchQuery: String
    let activeMatchOccurrence: Int?
    let onOpenCitation: (CitationTarget, OpenDisposition) -> Void
    let onPopOutCitation: (CitationTarget) -> Void
    let onFindInSection: () -> Void
    let onFocusChange: (Bool) -> Void
    let onHoverChange: (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> StatutoryLinkTextView {
        let textView = StatutoryLinkTextView()
        textView.delegate = context.coordinator
        applyContentIfNeeded(to: textView, coordinator: context.coordinator)
        return textView
    }

    func updateNSView(_ nsView: StatutoryLinkTextView, context: Context) {
        nsView.citations = citations
        nsView.onOpenCitation = onOpenCitation
        nsView.onPopOutCitation = onPopOutCitation
        nsView.onFindInSection = onFindInSection
        nsView.onFocusChange = onFocusChange
        nsView.onHoverChange = onHoverChange
        applyContentIfNeeded(to: nsView, coordinator: context.coordinator)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: StatutoryLinkTextView, context: Context) -> CGSize? {
        let proposedWidth = proposal.width ?? nsView.bounds.width
        guard proposedWidth > 1,
              let container = nsView.textContainer,
              let layoutManager = nsView.layoutManager else {
            return nil
        }

        container.containerSize = NSSize(width: proposedWidth, height: .greatestFiniteMagnitude)
        layoutManager.ensureLayout(for: container)
        let used = layoutManager.usedRect(for: container)
        let height = max(ceil(used.height) + 2, ceil(fontSize * 1.3))
        return CGSize(width: proposedWidth, height: height)
    }

    private func applyContentIfNeeded(to textView: StatutoryLinkTextView, coordinator: Coordinator) {
        textView.citations = citations
        textView.onOpenCitation = onOpenCitation
        textView.onPopOutCitation = onPopOutCitation
        textView.onFindInSection = onFindInSection
        textView.onFocusChange = onFocusChange
        textView.onHoverChange = onHoverChange

        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard coordinator.lastAttributedText != attributedText
                || coordinator.lastFontSize != fontSize
                || coordinator.lastSearchQuery != trimmedQuery
                || coordinator.lastActiveMatchOccurrence != activeMatchOccurrence else {
            return
        }
        coordinator.lastAttributedText = attributedText
        coordinator.lastFontSize = fontSize
        coordinator.lastSearchQuery = trimmedQuery
        coordinator.lastActiveMatchOccurrence = activeMatchOccurrence

        let nsAttr = Self.makeNSAttributedString(
            from: attributedText,
            fontSize: fontSize,
            searchQuery: trimmedQuery,
            activeMatchOccurrence: activeMatchOccurrence
        )
        textView.textStorage?.setAttributedString(nsAttr)
        textView.invalidateIntrinsicContentSize()
        textView.window?.invalidateCursorRects(for: textView)
    }

    private static func makeNSAttributedString(
        from attributed: AttributedString,
        fontSize: Double,
        searchQuery: String,
        activeMatchOccurrence: Int?
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4

        let regularFont = NSFont.systemFont(ofSize: fontSize, weight: .regular)
        let semiboldFont = NSFont.systemFont(ofSize: fontSize, weight: .semibold)

        for run in attributed.runs {
            let chunk = String(attributed[run.range].characters)
            guard !chunk.isEmpty else { continue }

            let intent = run.inlinePresentationIntent
            let isBold = intent?.contains(.stronglyEmphasized) ?? false
            let isItalic = intent?.contains(.emphasized) ?? false

            var font = isBold ? semiboldFont : regularFont
            if isItalic {
                font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
            }

            var attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .paragraphStyle: paragraph,
                .foregroundColor: run.link != nil ? NSColor.linkColor : NSColor.labelColor,
            ]
            if let linkURL = run.link {
                attrs[.link] = linkURL
                attrs[.cursor] = NSCursor.pointingHand
                attrs[.underlineStyle] = 0
            }

            result.append(NSAttributedString(string: chunk, attributes: attrs))
        }

        if !searchQuery.isEmpty {
            let ranges = InSectionSearchEngine.matchRanges(of: searchQuery, in: result.string)
            for (idx, range) in ranges.enumerated() {
                let highlight: NSColor = (activeMatchOccurrence == idx)
                    ? NSColor.systemOrange.withAlphaComponent(0.62)
                    : NSColor.systemYellow.withAlphaComponent(0.38)
                result.addAttribute(.backgroundColor, value: highlight, range: range)
            }
        }

        return result
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var lastAttributedText: AttributedString?
        var lastFontSize: Double?
        var lastSearchQuery: String = ""
        var lastActiveMatchOccurrence: Int?

        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            guard let linkView = textView as? StatutoryLinkTextView else { return false }
            let rawString: String?
            if let url = link as? URL {
                rawString = url.absoluteString
            } else if let str = link as? String {
                rawString = str
            } else {
                rawString = nil
            }
            guard let rawString, rawString.hasPrefix("taxlaw://cite/") else {
                return false
            }
            let stripped = rawString
                .replacingOccurrences(of: "taxlaw://cite/", with: "")
                .removingPercentEncoding ?? ""
            if let target = CitationResolver.parse(stripped) {
                linkView.onOpenCitation?(target, .currentPane)
                return true
            }
            return false
        }
    }
}

final class StatutoryLinkTextView: NSTextView {
    var citations: [CitationTarget] = []
    var onOpenCitation: ((CitationTarget, OpenDisposition) -> Void)?
    var onPopOutCitation: ((CitationTarget) -> Void)?
    var onFindInSection: (() -> Void)?
    var onFocusChange: ((Bool) -> Void)?
    var onHoverChange: ((Bool) -> Void)?
    private var hoverTrackingArea: NSTrackingArea?

    convenience init() {
        let storage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 0
        layoutManager.addTextContainer(container)
        self.init(frame: .zero, textContainer: container)
    }

    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        isEditable = false
        isSelectable = true
        drawsBackground = false
        isRichText = true
        importsGraphics = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticDataDetectionEnabled = false
        isHorizontallyResizable = false
        isVerticallyResizable = false
        textContainerInset = .zero
        textContainer?.lineFragmentPadding = 0
        textContainer?.widthTracksTextView = true
        linkTextAttributes = [
            .foregroundColor: NSColor.linkColor,
            .cursor: NSCursor.pointingHand,
        ]
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        window?.invalidateCursorRects(for: self)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        onHoverChange?(true)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        onHoverChange?(false)
    }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted {
            onFocusChange?(true)
        }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            onFocusChange?(false)
        }
        return resigned
    }

    private func isControlF(_ event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard mods == .control else { return false }
        return event.charactersIgnoringModifiers?.lowercased() == "f"
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if isControlF(event) {
            onFindInSection?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if isControlF(event) {
            onFindInSection?()
            return
        }
        super.keyDown(with: event)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let baseMenu = super.menu(for: event) ?? NSMenu()
        guard !citations.isEmpty else { return baseMenu }

        baseMenu.addItem(.separator())
        let citationsMenu = NSMenu(title: "Citations")
        for target in citations {
            let targetMenu = NSMenu(title: target.canonicalString)
            targetMenu.addItem(ClosureMenuItem(title: "Open") { [weak self] in
                self?.onOpenCitation?(target, .currentPane)
            })
            targetMenu.addItem(ClosureMenuItem(title: "Open in New Tab") { [weak self] in
                self?.onOpenCitation?(target, .newTab)
            })
            targetMenu.addItem(ClosureMenuItem(title: "Open in Split View") { [weak self] in
                self?.onOpenCitation?(target, .splitPane)
            })
            targetMenu.addItem(ClosureMenuItem(title: "Open in Separate Window") { [weak self] in
                self?.onPopOutCitation?(target)
            })
            let item = NSMenuItem(title: target.canonicalString, action: nil, keyEquivalent: "")
            item.submenu = targetMenu
            citationsMenu.addItem(item)
        }
        let sectionItem = NSMenuItem(title: "Citations", action: nil, keyEquivalent: "")
        sectionItem.submenu = citationsMenu
        baseMenu.addItem(sectionItem)
        return baseMenu
    }
}

private final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(trigger), keyEquivalent: "")
        self.target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func trigger() {
        handler()
    }
}
#endif
