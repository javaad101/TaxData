//
//  SectionJumpBarView.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

struct SectionJumpBarView: View {
    let summary: SectionSummary
    let siblingSections: [SectionSummary]
    let relatedRegs: [SectionSummary]
    let parentIRC: SectionSummary?
    let outlineRoots: [JumpOutlineNode]
    let activeScopeChain: [ScopeFrame]
    let onNavigateSection: (ProvisionRoute) -> Void
    let onJumpToBlock: (String, String?) -> Void
    let onJumpToTop: () -> Void

    private var breadcrumbParts: [String] {
        summary.breadcrumb
            .components(separatedBy: " › ")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var containerTitle: String {
        breadcrumbParts.last ?? (summary.corpus == .irc ? "Internal Revenue Code" : "Treasury Regulations")
    }

    private struct BreadcrumbSegment: Identifiable {
        let id: String
        let siblings: [JumpOutlineNode]
        let active: JumpOutlineNode
    }

    private var activeSegments: [BreadcrumbSegment] {
        var result: [BreadcrumbSegment] = []
        var options = outlineRoots
        for frame in activeScopeChain {
            guard let matched = options.first(where: { $0.anchorPath == frame.anchorPath }) else {
                break
            }
            result.append(BreadcrumbSegment(id: matched.anchorPath, siblings: options, active: matched))
            options = matched.children
        }
        return result
    }

    var body: some View {
        let segments = activeSegments

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 3) {
                sectionMenu

                ForEach(segments) { segment in
                    chevronSeparator
                    outlineSegmentMenu(siblings: segment.siblings, active: segment.active)
                }

                if segments.isEmpty && !outlineRoots.isEmpty {
                    chevronSeparator
                    childPickerMenu(
                        title: "Subsections (\(outlineRoots.count))",
                        nodes: outlineRoots
                    )
                } else if let trailingChildren = segments.last?.active.children, !trailingChildren.isEmpty {
                    chevronSeparator
                    childPickerMenu(
                        title: compactRangeTitle(for: trailingChildren),
                        nodes: trailingChildren
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
        }
        .frame(height: 28)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var chevronSeparator: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 1)
    }

    private var sectionMenu: some View {
        Menu {
            Button {
                onJumpToTop()
            } label: {
                Label("Top of \(summary.displayTitle)", systemImage: "arrow.up.to.line")
            }

            if let parentIRC {
                Button {
                    onNavigateSection(ProvisionRoute(sectionID: parentIRC.id))
                } label: {
                    Label("Parent Statute: \(parentIRC.displayTitle)", systemImage: "arrow.uturn.up")
                }
            }

            if !relatedRegs.isEmpty {
                Menu("Related Regulations (\(relatedRegs.count))") {
                    ForEach(relatedRegs) { reg in
                        Button {
                            onNavigateSection(ProvisionRoute(sectionID: reg.id))
                        } label: {
                            Text(reg.heading.isEmpty ? reg.displayTitle : "\(reg.displayTitle) — \(reg.heading)")
                        }
                    }
                }
            }

            let sections = windowedSiblingSections()
            if !sections.isEmpty {
                Divider()
                Section(containerTitle) {
                    ForEach(sections) { item in
                        Button {
                            onNavigateSection(ProvisionRoute(sectionID: item.id))
                        } label: {
                            HStack {
                                if item.id == summary.id {
                                    Image(systemName: "checkmark")
                                }
                                Text(item.heading.isEmpty ? item.displayTitle : "\(item.displayTitle) — \(item.heading)")
                            }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "doc.text")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Text(summary.displayTitle)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
        }
        .menuStyle(.borderlessButton)
        .controlSize(.small)
        .fixedSize(horizontal: true, vertical: false)
        .help(summary.heading.isEmpty ? summary.displayTitle : "\(summary.displayTitle) — \(summary.heading)")
    }

    private func outlineSegmentMenu(siblings: [JumpOutlineNode], active: JumpOutlineNode) -> some View {
        Menu {
            ForEach(siblings) { node in
                Button {
                    onJumpToBlock(node.id, node.anchorPath)
                } label: {
                    HStack {
                        if node.anchorPath == active.anchorPath {
                            Image(systemName: "checkmark")
                        }
                        Text(node.displayTitle)
                    }
                }
            }
        } label: {
            Text(active.displayTitle)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 210, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .controlSize(.small)
        .fixedSize(horizontal: true, vertical: false)
        .help(active.displayTitle)
    }

    private func childPickerMenu(title: String, nodes: [JumpOutlineNode]) -> some View {
        Menu {
            ForEach(nodes) { node in
                Button {
                    onJumpToBlock(node.id, node.anchorPath)
                } label: {
                    Text(node.displayTitle)
                }
            }
        } label: {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .menuStyle(.borderlessButton)
        .controlSize(.small)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func compactRangeTitle(for nodes: [JumpOutlineNode]) -> String {
        guard let first = nodes.first?.designator else { return "Subdivisions" }
        if nodes.count == 1 {
            return nodes[0].displayTitle
        }
        if let last = nodes.last?.designator {
            return "\(first)–\(last)"
        }
        return "Subdivisions (\(nodes.count))"
    }

    private func windowedSiblingSections() -> [SectionSummary] {
        guard siblingSections.count > 120,
              let idx = siblingSections.firstIndex(where: { $0.id == summary.id }) else {
            return siblingSections
        }
        let lower = max(0, idx - 50)
        let upper = min(siblingSections.count, idx + 51)
        return Array(siblingSections[lower..<upper])
    }
}
