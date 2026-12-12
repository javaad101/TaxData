//
//  InSectionFindBarView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import AppKit
import SwiftUI

struct InSectionSearchMatch: Identifiable, Hashable, Sendable {
    enum Location: Hashable, Sendable {
        case heading(occurrence: Int)
        case body(occurrence: Int)
        case table
    }

    let id: Int
    let blockID: String
    let blockIndex: Int
    let location: Location
}

enum InSectionSearchEngine {
    static func findMatches(
        query: String,
        in blocks: [RenderedProvisionBlock],
        showGutter: Bool
    ) -> [InSectionSearchMatch] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var matches: [InSectionSearchMatch] = []
        var nextID = 0
        let loweredQuery = trimmed.lowercased()

        for (blockIndex, block) in blocks.enumerated() {
            let inlineLabel = (!showGutter ? block.gutterLabel : nil)

            if let heading = block.heading {
                let displayedHeading = inlineLabel.map { "\($0) \(heading)" } ?? heading
                let count = matchRanges(of: trimmed, in: displayedHeading).count
                for occ in 0..<count {
                    matches.append(InSectionSearchMatch(
                        id: nextID,
                        blockID: block.id,
                        blockIndex: blockIndex,
                        location: .heading(occurrence: occ)
                    ))
                    nextID += 1
                }
            }

            switch block.content {
            case .none:
                break

            case .textBlock:
                let displayedBody: String
                if block.heading == nil, let inlineLabel {
                    displayedBody = "\(inlineLabel) \(block.plainBody)"
                } else {
                    displayedBody = block.plainBody
                }
                let count = matchRanges(of: trimmed, in: displayedBody).count
                for occ in 0..<count {
                    matches.append(InSectionSearchMatch(
                        id: nextID,
                        blockID: block.id,
                        blockIndex: blockIndex,
                        location: .body(occurrence: occ)
                    ))
                    nextID += 1
                }

            case .table:
                if block.plainTextLowercased.contains(loweredQuery) {
                    matches.append(InSectionSearchMatch(
                        id: nextID,
                        blockID: block.id,
                        blockIndex: blockIndex,
                        location: .table
                    ))
                    nextID += 1
                }
            }
        }

        return matches
    }

    static func matchRanges(of query: String, in text: String) -> [NSRange] {
        guard !query.isEmpty, !text.isEmpty else { return [] }
        let nsString = text as NSString
        var ranges: [NSRange] = []
        var searchStart = 0
        let length = nsString.length
        while searchStart < length {
            let searchRange = NSRange(location: searchStart, length: length - searchStart)
            let found = nsString.range(
                of: query,
                options: [.caseInsensitive, .diacriticInsensitive],
                range: searchRange
            )
            if found.location == NSNotFound || found.length == 0 {
                break
            }
            ranges.append(found)
            searchStart = found.location + found.length
        }
        return ranges
    }
}

struct InSectionFindBarView: View {
    @Binding var query: String
    let sectionTitle: String
    let matchCount: Int
    let activeMatchIndex: Int
    var isFindFieldFocused: FocusState<Bool>.Binding
    let onNext: () -> Void
    let onPrevious: () -> Void
    let onClose: () -> Void

    private var statusText: String {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if matchCount == 0 {
            return "No matches"
        }
        let clamped = min(max(0, activeMatchIndex), matchCount - 1)
        return "\(clamped + 1) of \(matchCount)"
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)

                TextField("Find in \(sectionTitle)…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .focused(isFindFieldFocused)
                    .onSubmit {
                        if NSEvent.modifierFlags.contains(.shift) {
                            onPrevious()
                        } else {
                            onNext()
                        }
                    }

                if !query.isEmpty {
                    Button {
                        query = ""
                        isFindFieldFocused.wrappedValue = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear Search")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.background, in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.primary.opacity(0.14), lineWidth: 1)
            )
            .frame(maxWidth: 320)

            if !statusText.isEmpty {
                Text(statusText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(matchCount == 0 ? .red : .secondary)
                    .fixedSize()
            }

            HStack(spacing: 2) {
                Button(action: onPrevious) {
                    Image(systemName: "chevron.up")
                }
                .disabled(matchCount == 0)
                .help("Previous Match (⌃⇧G)")

                Button(action: onNext) {
                    Image(systemName: "chevron.down")
                }
                .disabled(matchCount == 0)
                .help("Next Match (⌃G)")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Spacer()

            Button("Done", action: onClose)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut(.escape, modifiers: [])
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }
}
