//
//  ProvisionBlockCompiler.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import Foundation
import TaxData

/// Represents one active statutory or regulatory nesting level (e.g. `(a)` -> `(1)` -> `(A)` -> `(i)`).
struct ScopeFrame: Hashable, Sendable {
    let depth: Int          // 1-based nesting level
    let anchorPath: String  // e.g. "a", "a/1", "a/1/A"
    let designator: String  // e.g. "(a)", "(1)", "(A)"
    let heading: String?
    let kind: String        // e.g. "subsection", "paragraph", "cfr-level-1"
}

/// Hierarchical outline node used by the Xcode-style jump bar.
struct JumpOutlineNode: Identifiable, Hashable, Sendable {
    let id: String          // block.id of the first block in this scope
    let anchorPath: String
    let depth: Int
    let designator: String
    let heading: String?
    var children: [JumpOutlineNode]

    var displayTitle: String {
        if let heading, !heading.isEmpty {
            return "\(designator) \(heading)"
        }
        return designator
    }
}

/// A single flat, gutter-aligned reading/editing unit:
/// - `gutterLabel`: Minimized designator shown in the delineated left gutter (e.g., `"(a)"`, `"(1)"`, `"(i)"`).
/// - `heading`: Clean plain-string heading rendered in its own standalone `Text` view.
/// - `content`: Either a selectable `AttributedString` body (rendered in a native `Text` view) or a table.
struct RenderedProvisionBlock: Identifiable, Sendable {
    enum ContentKind: Sendable {
        case none
        case textBlock(defaultAttributed: AttributedString, citations: [CitationTarget], isExtract: Bool)
        case table(node: DocumentNode)
    }

    let id: String
    let storageKey: String
    let anchorPath: String?
    let gutterLabel: String?
    let heading: String?
    let plainBody: String
    let plainTextLowercased: String
    let scopeChain: [ScopeFrame]
    var openedScopeDepths: Set<Int>
    var closedScopeDepths: Set<Int>
    let content: ContentKind
}

enum ProvisionBlockCompiler {
    private static let skippedKeys: Set<String> = [
        "num", "SECTNO", "heading", "SUBJECT", "HEAD", "HD", "RESERVED",
        "notes", "note", "sourceCredit", "toc", "TOC", "CONTENTS", "CFRTOC",
        "CITA", "SECAUTH", "EDNOTE", "AUTH", "SOURCE", "PRTPAGE", "NOTE",
    ]

    private static let proseElementKeys: Set<String> = [
        "chapeau", "content", "p", "P", "FP", "continuation", "proviso",
    ]

    static func compile(sectionID: String, provision: Provision, corpus: CitationTarget.CorpusKind) -> [RenderedProvisionBlock] {
        var blocks: [RenderedProvisionBlock] = []
        blocks.reserveCapacity(64)
        var usedIDs = Set<String>()
        var serial = 0
        var cfrScopeStack: [ScopeFrame] = []

        func makeIDs(preferredAnchor: String?) -> (viewID: String, storageKey: String) {
            serial += 1
            let storageKey = "\(sectionID)#\(preferredAnchor ?? "b\(serial)")#\(serial)"
            if let anchor = preferredAnchor, !anchor.isEmpty {
                let candidate = "anchor:\(anchor)"
                if usedIDs.insert(candidate).inserted {
                    return (candidate, storageKey)
                }
            }
            return ("blk:\(serial)", storageKey)
        }

        func isTableElement(_ node: DocumentNode) -> Bool {
            node.key == "table" || node.key == "TABLE" || node.key == "GPOTABLE"
        }

        func containsTableDescendant(_ node: DocumentNode) -> Bool {
            if isTableElement(node) { return true }
            return node.elements.contains(where: containsTableDescendant)
        }

        enum ProseOrTable {
            case prose([DocumentNode.Content])
            case table(DocumentNode)
        }

        func collectSegments(from items: [DocumentNode.Content], into segments: inout [ProseOrTable], buffered: inout [DocumentNode.Content]) {
            for item in items {
                if case .element(let elem) = item {
                    if isTableElement(elem) {
                        if !buffered.isEmpty {
                            segments.append(.prose(buffered))
                            buffered.removeAll()
                        }
                        segments.append(.table(elem))
                    } else if containsTableDescendant(elem) {
                        collectSegments(from: elem.children, into: &segments, buffered: &buffered)
                    } else {
                        buffered.append(item)
                    }
                } else {
                    buffered.append(item)
                }
            }
        }

        func emitProseWithTables(
            contents: [DocumentNode.Content],
            anchorPrefix: String,
            gutter: String?,
            heading: String?,
            scopeChain: [ScopeFrame],
            inExtract: Bool
        ) {
            var segments: [ProseOrTable] = []
            var buffered: [DocumentNode.Content] = []
            collectSegments(from: contents, into: &segments, buffered: &buffered)
            if !buffered.isEmpty {
                segments.append(.prose(buffered))
            }

            var usedLeadingMeta = false
            for seg in segments {
                switch seg {
                case .prose(let chunk):
                    let (attr, cites, plain) = buildAttributedFromChildren(chunk)
                    if plain.isEmpty && (usedLeadingMeta || (gutter == nil && heading == nil)) {
                        continue
                    }
                    let g = usedLeadingMeta ? nil : gutter
                    let h = usedLeadingMeta ? nil : heading
                    let ids = makeIDs(preferredAnchor: usedLeadingMeta ? nil : anchorPrefix)
                    let combinedPlain = [g, h, plain].compactMap { $0 }.joined(separator: " ").lowercased()
                    blocks.append(RenderedProvisionBlock(
                        id: ids.viewID,
                        storageKey: ids.storageKey,
                        anchorPath: anchorPrefix.isEmpty ? nil : anchorPrefix,
                        gutterLabel: g,
                        heading: h,
                        plainBody: plain,
                        plainTextLowercased: combinedPlain,
                        scopeChain: scopeChain,
                        openedScopeDepths: [],
                        closedScopeDepths: [],
                        content: plain.isEmpty ? .none : .textBlock(defaultAttributed: attr, citations: cites, isExtract: inExtract)
                    ))
                    usedLeadingMeta = true

                case .table(let tableNode):
                    if !usedLeadingMeta && (gutter != nil || heading != nil) {
                        let ids = makeIDs(preferredAnchor: anchorPrefix)
                        let combinedPlain = [gutter, heading].compactMap { $0 }.joined(separator: " ").lowercased()
                        blocks.append(RenderedProvisionBlock(
                            id: ids.viewID,
                            storageKey: ids.storageKey,
                            anchorPath: anchorPrefix.isEmpty ? nil : anchorPrefix,
                            gutterLabel: gutter,
                            heading: heading,
                            plainBody: "",
                            plainTextLowercased: combinedPlain,
                            scopeChain: scopeChain,
                            openedScopeDepths: [],
                            closedScopeDepths: [],
                            content: .none
                        ))
                        usedLeadingMeta = true
                    }
                    let tIDs = makeIDs(preferredAnchor: nil)
                    blocks.append(RenderedProvisionBlock(
                        id: tIDs.viewID,
                        storageKey: tIDs.storageKey,
                        anchorPath: anchorPrefix.isEmpty ? nil : anchorPrefix,
                        gutterLabel: nil,
                        heading: nil,
                        plainBody: "",
                        plainTextLowercased: tableNode.normalizedText.lowercased(),
                        scopeChain: scopeChain,
                        openedScopeDepths: [],
                        closedScopeDepths: [],
                        content: .table(node: tableNode)
                    ))
                }
            }

            if !usedLeadingMeta && (gutter != nil || heading != nil) {
                let ids = makeIDs(preferredAnchor: anchorPrefix)
                let combinedPlain = [gutter, heading].compactMap { $0 }.joined(separator: " ").lowercased()
                blocks.append(RenderedProvisionBlock(
                    id: ids.viewID,
                    storageKey: ids.storageKey,
                    anchorPath: anchorPrefix.isEmpty ? nil : anchorPrefix,
                    gutterLabel: gutter,
                    heading: heading,
                    plainBody: "",
                    plainTextLowercased: combinedPlain,
                    scopeChain: scopeChain,
                    openedScopeDepths: [],
                    closedScopeDepths: [],
                    content: .none
                ))
            }
        }

        func emitUSLMOrGenericChildren(of node: DocumentNode, anchorPrefix: String, scopeChain: [ScopeFrame], inExtract: Bool) {
            let children = node.elements.filter { !skippedKeys.contains($0.key) }
            var index = 0

            while index < children.count {
                let elem = children[index]

                if Provision.structuralKeys.contains(elem.key) {
                    emitStructuralNode(elem, anchorPrefix: anchorPrefix, scopeChain: scopeChain, inExtract: inExtract)
                    index += 1
                } else if elem.key == "table" || elem.key == "TABLE" || elem.key == "GPOTABLE" {
                    let ids = makeIDs(preferredAnchor: nil)
                    blocks.append(RenderedProvisionBlock(
                        id: ids.viewID,
                        storageKey: ids.storageKey,
                        anchorPath: anchorPrefix.isEmpty ? nil : anchorPrefix,
                        gutterLabel: nil,
                        heading: nil,
                        plainBody: "",
                        plainTextLowercased: elem.normalizedText.lowercased(),
                        scopeChain: scopeChain,
                        openedScopeDepths: [],
                        closedScopeDepths: [],
                        content: .table(node: elem)
                    ))
                    index += 1
                } else if elem.key == "DIV",
                          let nestedTable = elem.firstDescendant(where: { $0.key == "TABLE" || $0.key == "table" || $0.key == "GPOTABLE" }) {
                    let ids = makeIDs(preferredAnchor: nil)
                    blocks.append(RenderedProvisionBlock(
                        id: ids.viewID,
                        storageKey: ids.storageKey,
                        anchorPath: anchorPrefix.isEmpty ? nil : anchorPrefix,
                        gutterLabel: nil,
                        heading: nil,
                        plainBody: "",
                        plainTextLowercased: nestedTable.normalizedText.lowercased(),
                        scopeChain: scopeChain,
                        openedScopeDepths: [],
                        closedScopeDepths: [],
                        content: .table(node: nestedTable)
                    ))
                    index += 1
                } else if elem.key == "EXTRACT" || elem.key == "EXAMPLE" || elem.key == "quotedContent" {
                    if elem.elements.isEmpty {
                        emitCFRStyleParagraph(node: elem, anchorPrefix: anchorPrefix, isExtract: true)
                    } else {
                        emitUSLMOrGenericChildren(of: elem, anchorPrefix: anchorPrefix, scopeChain: scopeChain, inExtract: true)
                    }
                    index += 1
                } else if corpus == .cfr {
                    emitCFRStyleParagraph(node: elem, anchorPrefix: anchorPrefix, isExtract: inExtract)
                    index += 1
                } else {
                    emitProseWithTables(contents: elem.children, anchorPrefix: anchorPrefix, gutter: nil, heading: nil, scopeChain: scopeChain, inExtract: inExtract)
                    index += 1
                }
            }
        }

        func emitStructuralNode(_ elem: DocumentNode, anchorPrefix: String, scopeChain: [ScopeFrame], inExtract: Bool) {
            let childProv = Provision(raw: elem)
            let localDes = Provision.normalizeDesignator(childProv.value ?? childProv.number) ?? ""
            let nextAnchor = anchorPrefix.isEmpty
                ? localDes
                : (localDes.isEmpty ? anchorPrefix : "\(anchorPrefix)/\(localDes)")

            let gutter = cleanGutterDesignator(childProv.number)
            let heading = cleanHeadingString(childProv.heading)

            var nextScopeChain = scopeChain
            if !nextAnchor.isEmpty {
                let designator = gutter ?? "(\(localDes))"
                let frame = ScopeFrame(
                    depth: scopeChain.count + 1,
                    anchorPath: nextAnchor,
                    designator: designator,
                    heading: heading,
                    kind: childProv.kind
                )
                nextScopeChain.append(frame)
            }

            let innerElements = elem.elements.filter { !skippedKeys.contains($0.key) }

            if corpus == .irc, let firstInner = innerElements.first, proseElementKeys.contains(firstInner.key) {
                emitProseWithTables(
                    contents: firstInner.children,
                    anchorPrefix: nextAnchor,
                    gutter: gutter,
                    heading: heading,
                    scopeChain: nextScopeChain,
                    inExtract: inExtract
                )

                for remaining in innerElements.dropFirst() {
                    if Provision.structuralKeys.contains(remaining.key) {
                        emitStructuralNode(remaining, anchorPrefix: nextAnchor, scopeChain: nextScopeChain, inExtract: inExtract)
                    } else if remaining.key == "table" || remaining.key == "TABLE" || remaining.key == "GPOTABLE" {
                        let tIDs = makeIDs(preferredAnchor: nil)
                        blocks.append(RenderedProvisionBlock(
                            id: tIDs.viewID,
                            storageKey: tIDs.storageKey,
                            anchorPath: nextAnchor.isEmpty ? nil : nextAnchor,
                            gutterLabel: nil,
                            heading: nil,
                            plainBody: "",
                            plainTextLowercased: remaining.normalizedText.lowercased(),
                            scopeChain: nextScopeChain,
                            openedScopeDepths: [],
                            closedScopeDepths: [],
                            content: .table(node: remaining)
                        ))
                    } else {
                        emitProseWithTables(
                            contents: remaining.children,
                            anchorPrefix: nextAnchor,
                            gutter: nil,
                            heading: nil,
                            scopeChain: nextScopeChain,
                            inExtract: inExtract
                        )
                    }
                }
            } else {
                if gutter != nil || heading != nil {
                    let ids = makeIDs(preferredAnchor: nextAnchor)
                    let combinedPlain = [gutter, heading].compactMap { $0 }.joined(separator: " ").lowercased()
                    blocks.append(RenderedProvisionBlock(
                        id: ids.viewID,
                        storageKey: ids.storageKey,
                        anchorPath: nextAnchor.isEmpty ? nil : nextAnchor,
                        gutterLabel: gutter,
                        heading: heading,
                        plainBody: "",
                        plainTextLowercased: combinedPlain,
                        scopeChain: nextScopeChain,
                        openedScopeDepths: [],
                        closedScopeDepths: [],
                        content: .none
                    ))
                }
                emitUSLMOrGenericChildren(of: elem, anchorPrefix: nextAnchor, scopeChain: nextScopeChain, inExtract: inExtract)
            }
        }

        // MARK: - CFR Paragraph Decomposition: `(b) <I>Heading</I>—(1) <I>Subheading.</I> Body...`

        func pushCFRTokens(_ tokens: [String], heading: String?) {
            for (idx, tok) in tokens.enumerated() {
                let targetDepth = cfrDepth(for: tok, stack: cfrScopeStack)
                cfrScopeStack.removeAll { $0.depth >= targetDepth }
                let effectiveDepth = min(targetDepth, (cfrScopeStack.last?.depth ?? 0) + 1)
                let path = cfrScopeStack.last.map { "\($0.anchorPath)/\(tok)" } ?? tok
                let frameHeading = (idx == tokens.count - 1) ? heading : nil
                cfrScopeStack.append(ScopeFrame(
                    depth: effectiveDepth,
                    anchorPath: path,
                    designator: "(\(tok))",
                    heading: frameHeading,
                    kind: "cfr-level-\(effectiveDepth)"
                ))
            }
        }

        func emitCFRStyleParagraph(node: DocumentNode, anchorPrefix: String, isExtract: Bool) {
            var slice = node.children[...]

            var currentGutter: String? = nil
            var currentHeading: String? = nil
            var currentAnchor: String? = nil
            var pendingTokens: [String] = []

            while true {
                trimLeadingWhitespace(in: &slice)
                guard let (parsedDesignator, parsedAnchorToken, parsedTokens, afterDesignator) = peelLeadingDesignator(from: slice) else {
                    break
                }

                currentGutter = parsedDesignator
                pendingTokens = parsedTokens
                if currentAnchor == nil {
                    currentAnchor = parsedAnchorToken
                }
                slice = afterDesignator
                trimLeadingWhitespace(in: &slice)

                if let firstContent = slice.first,
                   case .element(let elem) = firstContent,
                   isCFRHeadingElement(elem) {
                    currentHeading = cleanHeadingString(elem.normalizedText)
                    slice = slice.dropFirst()

                    stripLeadingPeriodOrDashBeforeProse(in: &slice, preserveChainedDashDesignator: true)

                    if startsWithChainedDashAndDesignator(slice) {
                        stripLeadingDashesAndSpaces(in: &slice)
                        pushCFRTokens(pendingTokens, heading: currentHeading)
                        let scopePath = cfrScopeStack.last?.anchorPath ?? parsedAnchorToken
                        let ids = makeIDs(preferredAnchor: scopePath)
                        let combinedPlain = [currentGutter, currentHeading].compactMap { $0 }.joined(separator: " ").lowercased()
                        blocks.append(RenderedProvisionBlock(
                            id: ids.viewID,
                            storageKey: ids.storageKey,
                            anchorPath: scopePath,
                            gutterLabel: currentGutter,
                            heading: currentHeading,
                            plainBody: "",
                            plainTextLowercased: combinedPlain,
                            scopeChain: cfrScopeStack,
                            openedScopeDepths: [],
                            closedScopeDepths: [],
                            content: .none
                        ))
                        currentGutter = nil
                        currentHeading = nil
                        currentAnchor = nil
                        pendingTokens = []
                        continue
                    }
                }
                break
            }

            if currentGutter == nil && currentHeading == nil {
                trimLeadingWhitespace(in: &slice)
                if let firstContent = slice.first,
                   case .element(let elem) = firstContent,
                   isCFRHeadingElement(elem) {
                    let candidate = elem.normalizedText
                    if candidate.lowercased().hasPrefix("example") {
                        currentHeading = cleanHeadingString(candidate)
                        slice = slice.dropFirst()
                        stripLeadingPeriodOrDashBeforeProse(in: &slice, preserveChainedDashDesignator: false)
                    }
                }
            }

            if !pendingTokens.isEmpty {
                pushCFRTokens(pendingTokens, heading: currentHeading)
            }

            let (attr, cites, plain) = buildAttributedFromChildren(Array(slice))
            guard currentGutter != nil || currentHeading != nil || !plain.isEmpty else { return }

            let effectiveAnchor = pendingTokens.isEmpty
                ? (cfrScopeStack.last?.anchorPath ?? (anchorPrefix.isEmpty ? nil : anchorPrefix))
                : (cfrScopeStack.last?.anchorPath ?? currentAnchor)
            let preferredAnchor = pendingTokens.isEmpty ? nil : effectiveAnchor
            let ids = makeIDs(preferredAnchor: preferredAnchor)
            let combinedPlain = [currentGutter, currentHeading, plain].compactMap { $0 }.joined(separator: " ").lowercased()

            blocks.append(RenderedProvisionBlock(
                id: ids.viewID,
                storageKey: ids.storageKey,
                anchorPath: effectiveAnchor,
                gutterLabel: currentGutter,
                heading: currentHeading,
                plainBody: plain,
                plainTextLowercased: combinedPlain,
                scopeChain: cfrScopeStack,
                openedScopeDepths: [],
                closedScopeDepths: [],
                content: plain.isEmpty ? .none : .textBlock(defaultAttributed: attr, citations: cites, isExtract: isExtract)
            ))
        }

        emitUSLMOrGenericChildren(of: provision.raw, anchorPrefix: "", scopeChain: [], inExtract: false)
        annotateScopeBoundaries(&blocks)
        return blocks
    }

    // MARK: - Scope Boundaries & Outline Tree

    private static func annotateScopeBoundaries(_ blocks: inout [RenderedProvisionBlock]) {
        for i in blocks.indices {
            let current = blocks[i].scopeChain
            let prev = i > 0 ? blocks[i - 1].scopeChain : []
            let next = i + 1 < blocks.count ? blocks[i + 1].scopeChain : []

            var opened = Set<Int>()
            for frame in current {
                if !prev.contains(where: { $0.depth == frame.depth && $0.anchorPath == frame.anchorPath }) {
                    opened.insert(frame.depth)
                }
            }

            var closed = Set<Int>()
            for frame in current {
                if !next.contains(where: { $0.depth == frame.depth && $0.anchorPath == frame.anchorPath }) {
                    closed.insert(frame.depth)
                }
            }

            blocks[i].openedScopeDepths = opened
            blocks[i].closedScopeDepths = closed
        }
    }

    static func buildOutline(from blocks: [RenderedProvisionBlock]) -> [JumpOutlineNode] {
        final class BuilderNode {
            let id: String
            let anchorPath: String
            let depth: Int
            let designator: String
            var heading: String?
            var children: [BuilderNode] = []

            init(id: String, anchorPath: String, depth: Int, designator: String, heading: String?) {
                self.id = id
                self.anchorPath = anchorPath
                self.depth = depth
                self.designator = designator
                self.heading = heading
            }

            func freeze() -> JumpOutlineNode {
                JumpOutlineNode(
                    id: id,
                    anchorPath: anchorPath,
                    depth: depth,
                    designator: designator,
                    heading: heading,
                    children: children.map { $0.freeze() }
                )
            }
        }

        var roots: [BuilderNode] = []
        var byPath: [String: BuilderNode] = [:]

        for block in blocks {
            for (idx, frame) in block.scopeChain.enumerated() {
                if let existing = byPath[frame.anchorPath] {
                    if existing.heading == nil, let h = frame.heading, !h.isEmpty {
                        existing.heading = h
                    }
                } else {
                    let node = BuilderNode(
                        id: block.id,
                        anchorPath: frame.anchorPath,
                        depth: frame.depth,
                        designator: frame.designator,
                        heading: frame.heading
                    )
                    byPath[frame.anchorPath] = node
                    if idx == 0 {
                        roots.append(node)
                    } else {
                        let parentPath = block.scopeChain[idx - 1].anchorPath
                        byPath[parentPath]?.children.append(node)
                    }
                }
            }
        }

        return roots.map { $0.freeze() }
    }

    private static let romanNumerals: Set<String> = [
        "i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x",
        "xi", "xii", "xiii", "xiv", "xv", "xvi", "xvii", "xviii", "xix", "xx",
    ]

    private static func cfrDepth(for token: String, stack: [ScopeFrame]) -> Int {
        if token.allSatisfy(\.isNumber) {
            if stack.last?.depth == 4 || (stack.contains(where: { $0.depth == 4 }) && stack.last?.depth == 5) {
                return 5
            }
            return 2
        }
        if token.allSatisfy(\.isUppercase) {
            return 4
        }
        if romanNumerals.contains(token) {
            if token.count > 1 {
                return 3
            }
            // Single-char i/v/x can be either a Roman numeral at depth 3 or a top-level letter at depth 1.
            if stack.contains(where: { $0.depth == 2 }) {
                let level1 = stack.first(where: { $0.depth == 1 })?.designator
                let level3 = stack.last(where: { $0.depth == 3 })?.designator
                if token == "i" && level1 == "(h)" && level3 != nil {
                    return 1
                }
                if token == "v" && level1 == "(u)" && level3 != "(iv)" {
                    return 1
                }
                if token == "x" && level1 == "(w)" && level3 != "(ix)" {
                    return 1
                }
                return 3
            }
            return 1
        }
        if token.allSatisfy(\.isLowercase) {
            return 1
        }
        return max(1, stack.last?.depth ?? 1)
    }

    // MARK: - CFR Token Peeling Helpers

    private static func isCFRHeadingElement(_ elem: DocumentNode) -> Bool {
        if elem.key == "I" || elem.key == "i" { return true }
        if elem.key == "E", let t = elem[attribute: "T"], (t == "02" || t == "03" || t == "04") {
            return true
        }
        return false
    }

    private static func trimLeadingWhitespace(in slice: inout ArraySlice<DocumentNode.Content>) {
        while let first = slice.first {
            guard case .text(let s) = first else { break }
            let trimmed = String(s.drop(while: \.isWhitespace))
            if trimmed.isEmpty {
                slice.removeFirst()
            } else {
                if trimmed.count != s.count {
                    slice[slice.startIndex] = .text(trimmed)
                }
                break
            }
        }
    }

    private static func peelLeadingDesignator(
        from slice: ArraySlice<DocumentNode.Content>
    ) -> (display: String, firstToken: String, tokens: [String], remainder: ArraySlice<DocumentNode.Content>)? {
        guard let first = slice.first, case .text(let text) = first, text.first == "(" else {
            return nil
        }

        var cursor = text.startIndex
        var parts: [String] = []

        while cursor < text.endIndex && text[cursor] == "(" {
            let innerStart = text.index(after: cursor)
            guard let closeIdx = text[innerStart...].firstIndex(of: ")") else { break }
            let token = String(text[innerStart..<closeIdx])
            guard !token.isEmpty, token.count <= 5, token.allSatisfy({ $0.isLetter || $0.isNumber }) else {
                break
            }
            parts.append(token)
            cursor = text.index(after: closeIdx)
        }

        guard let primary = parts.first else { return nil }
        let display = parts.map { "(\($0))" }.joined()
        let restText = String(text[cursor...])
        var nextSlice = slice.dropFirst()
        if !restText.isEmpty {
            var rebuilt = [DocumentNode.Content.text(restText)]
            rebuilt.append(contentsOf: nextSlice)
            nextSlice = rebuilt[...]
        }
        return (display, primary, parts, nextSlice)
    }

    private static func startsWithChainedDashAndDesignator(_ slice: ArraySlice<DocumentNode.Content>) -> Bool {
        guard let first = slice.first, case .text(let s) = first else { return false }
        let trimmed = s.drop { $0.isWhitespace || $0 == "." }
        let afterDashes = trimmed.drop { $0 == "—" || $0 == "–" || $0 == "-" || $0.isWhitespace }
        guard afterDashes.count < trimmed.count, afterDashes.first == "(" else { return false }
        let innerStart = afterDashes.index(after: afterDashes.startIndex)
        guard let close = afterDashes[innerStart...].firstIndex(of: ")") else { return false }
        let token = afterDashes[innerStart..<close]
        return !token.isEmpty && token.count <= 5 && token.allSatisfy({ $0.isLetter || $0.isNumber })
    }

    private static func stripLeadingDashesAndSpaces(in slice: inout ArraySlice<DocumentNode.Content>) {
        guard let first = slice.first, case .text(let s) = first else { return }
        let rest = String(s.drop { $0.isWhitespace || $0 == "." || $0 == "—" || $0 == "–" || $0 == "-" })
        if rest.isEmpty {
            slice.removeFirst()
        } else {
            slice[slice.startIndex] = .text(rest)
        }
    }

    private static func stripLeadingPeriodOrDashBeforeProse(
        in slice: inout ArraySlice<DocumentNode.Content>,
        preserveChainedDashDesignator: Bool
    ) {
        if preserveChainedDashDesignator && startsWithChainedDashAndDesignator(slice) {
            return
        }
        guard let first = slice.first, case .text(let s) = first else { return }
        var rest = s[...]
        while let ch = rest.first, ch == "." || ch == "—" || ch == "–" || ch.isWhitespace {
            rest.removeFirst()
        }
        let cleaned = String(rest)
        if cleaned.isEmpty {
            slice.removeFirst()
        } else if cleaned.count != s.count {
            slice[slice.startIndex] = .text(cleaned)
        }
    }

    private static func cleanGutterDesignator(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        var s = trimmed
        while let last = s.last, last == "." || last == "—" || last == "–" || last.isWhitespace {
            s.removeLast()
        }
        return s.isEmpty ? nil : s
    }

    private static func cleanHeadingString(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        var s = trimmed
        while let last = s.last, last == "." || last == "—" || last == "–" || last == "-" || last.isWhitespace {
            s.removeLast()
        }
        return s.isEmpty ? nil : s
    }

    // MARK: - AttributedString Builder (Size-Neutral for Live Zoom)

    private static func buildAttributedFromChildren(
        _ contents: [DocumentNode.Content]
    ) -> (AttributedString, [CitationTarget], String) {
        struct StyledRun {
            var text: String
            var isItalic: Bool
            var isBold: Bool
            var explicitHref: String?
        }

        var rawRuns: [StyledRun] = []
        func collectContent(_ list: [DocumentNode.Content], italic: Bool, bold: Bool, href: String?) {
            for item in list {
                switch item {
                case .text(let s):
                    rawRuns.append(StyledRun(text: s, isItalic: italic, isBold: bold, explicitHref: href))
                case .element(let elem):
                    guard elem.key != "PRTPAGE" && elem.key != "note" else { continue }
                    let nextItalic = italic || elem.key == "i" || elem.key == "I" || (elem.key == "E" && elem[attribute: "T"] != "04")
                    let nextBold = bold || elem.key == "b" || elem.key == "B" || elem.key == "HED"
                    let nextHref = (elem.key == "ref" ? elem[attribute: "href"] : nil) ?? href
                    collectContent(elem.children, italic: nextItalic, bold: nextBold, href: nextHref)
                }
            }
        }
        collectContent(contents, italic: false, bold: false, href: nil)

        var attributed = AttributedString()
        var plainBuffer = ""
        var discoveredTargets: [CitationTarget] = []
        var seenTargets = Set<CitationTarget>()
        var pendingSpace = false
        var hasEmittedContent = false

        func appendSegment(_ str: String, italic: Bool, bold: Bool, target: CitationTarget?) {
            guard !str.isEmpty else { return }
            plainBuffer.append(str)
            var attr = AttributedString(str)
            if italic && bold {
                attr.inlinePresentationIntent = [.emphasized, .stronglyEmphasized]
            } else if italic {
                attr.inlinePresentationIntent = .emphasized
            } else if bold {
                attr.inlinePresentationIntent = .stronglyEmphasized
            }
            if let target {
                if seenTargets.insert(target).inserted {
                    discoveredTargets.append(target)
                }
                if let encoded = target.canonicalString.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                   let url = URL(string: "taxlaw://cite/\(encoded)") {
                    attr.link = url
                }
            }
            attributed.append(attr)
        }

        for run in rawRuns {
            var normalizedRun = ""
            normalizedRun.reserveCapacity(run.text.count)
            for ch in run.text {
                if ch.isWhitespace {
                    if hasEmittedContent {
                        pendingSpace = true
                    }
                } else {
                    if pendingSpace {
                        normalizedRun.append(" ")
                        pendingSpace = false
                    }
                    normalizedRun.append(ch)
                    hasEmittedContent = true
                }
            }
            guard !normalizedRun.isEmpty else { continue }

            if let href = run.explicitHref, let explicitTarget = CitationResolver.parse(href) {
                appendSegment(normalizedRun, italic: run.isItalic, bold: run.isBold, target: explicitTarget)
            } else if mightContainInlineCitation(normalizedRun) {
                for seg in CitationResolver.segmentInlineCitations(in: normalizedRun) {
                    switch seg {
                    case .text(let plain):
                        appendSegment(plain, italic: run.isItalic, bold: run.isBold, target: nil)
                    case .citation(let label, let target):
                        appendSegment(label, italic: run.isItalic, bold: run.isBold, target: target)
                    }
                }
            } else {
                appendSegment(normalizedRun, italic: run.isItalic, bold: run.isBold, target: nil)
            }
        }

        return (attributed, discoveredTargets, plainBuffer)
    }

    private static func mightContainInlineCitation(_ text: String) -> Bool {
        text.contains("§")
            || text.contains("section ")
            || text.contains("Section ")
            || text.contains("U.S.C.")
            || text.contains("I.R.C.")
    }
}
