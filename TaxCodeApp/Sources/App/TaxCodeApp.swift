//
//  TaxCodeApp.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import AppIntents
import AppKit
import SwiftUI
import TaxData

@main
struct TaxCodeApp: App {
    @State private var document = TaxWorkflowDocument()
    @State private var corpus = CorpusController()
    @FocusedValue(\.focusedWindowActions) private var windowActions
    @FocusedValue(\.focusedReaderActions) private var readerActions
    @AppStorage("readerFontSize") private var readerFontSize: Double = 16.0
    @AppStorage(ViewVisibilityKey.showTabBar) private var showTabBar: Bool = false
    @AppStorage(ViewVisibilityKey.showSectionToolbar) private var showSectionToolbar: Bool = false
    @AppStorage(ViewVisibilityKey.showRelatedRegs) private var showRelatedRegs: Bool = false
    @AppStorage(ViewVisibilityKey.showJumpBar) private var showJumpBar: Bool = true
    @AppStorage(ViewVisibilityKey.showNestingHighlights) private var showNestingHighlights: Bool = true
    @AppStorage(ViewVisibilityKey.showSectionGutter) private var showSectionGutter: Bool = false
    @AppStorage(ViewVisibilityKey.showHistoryNotes) private var showHistoryNotes: Bool = false

    init() {
        TaxLawShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup("Tax Code") {
            WorkspaceView(document: $document, corpus: corpus)
        }
        #if os(macOS)
        .defaultSize(width: 1320, height: 840)
        #endif
        .commands {
            CommandGroup(after: .textEditing) {
                Button("Find…") {
                    if let item = NSApp.keyWindow?.toolbar?.items.compactMap({ $0 as? NSSearchToolbarItem }).first {
                        if item.searchField.window != nil {
                            NSApp.keyWindow?.makeFirstResponder(item.searchField)
                        } else {
                            item.beginSearchInteraction()
                        }
                    }
                }
                .keyboardShortcut("f", modifiers: .command)

                Button("Find in Section…") {
                    readerActions?.openFindInSection()
                }
                .keyboardShortcut("f", modifiers: .control)
                .disabled(readerActions == nil)

                Button("Find Next in Section") {
                    readerActions?.findNext()
                }
                .keyboardShortcut("g", modifiers: .control)
                .disabled(!(readerActions?.canStepMatches ?? false))

                Button("Find Previous in Section") {
                    readerActions?.findPrevious()
                }
                .keyboardShortcut("g", modifiers: [.control, .shift])
                .disabled(!(readerActions?.canStepMatches ?? false))
            }

            CommandGroup(after: .newItem) {
                Button("New Folder…") {
                    windowActions?.newFolder()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(windowActions == nil)
            }

            CommandGroup(after: .toolbar) {
                Divider()
                Toggle("Tab Bar", isOn: $showTabBar)
                Toggle("Section Toolbar", isOn: $showSectionToolbar)
                Toggle("Related Regulations", isOn: $showRelatedRegs)
                Toggle("Jump Bar", isOn: $showJumpBar)
                Toggle("Nesting Highlights", isOn: $showNestingHighlights)
                Toggle("Subsection Gutter", isOn: $showSectionGutter)
                Toggle("History & Statutory Notes", isOn: $showHistoryNotes)

                Divider()
                Button("Show All Panels") {
                    setAllPanelsVisible(true)
                }
                Button("Hide All Panels") {
                    setAllPanelsVisible(false)
                }

                Divider()
                Button("Bigger Text") {
                    readerFontSize = min(30, readerFontSize + 1.5)
                }
                .keyboardShortcut("+", modifiers: .command)

                Button("Smaller Text") {
                    readerFontSize = max(12, readerFontSize - 1.5)
                }
                .keyboardShortcut("-", modifiers: .command)

                Button("Actual Size") {
                    readerFontSize = 16.0
                }
                .keyboardShortcut("0", modifiers: .command)
            }

            CommandMenu("Section") {
                Button(windowActions?.isCurrentPinned == true ? "Unflag Section" : "Flag Section") {
                    windowActions?.togglePin()
                }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(!(windowActions?.canToggleSectionActions ?? false))

                Divider()

                Button("Previous Section") {
                    windowActions?.previousSection()
                }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(!(windowActions?.canGoPreviousSection ?? false))

                Button("Next Section") {
                    windowActions?.nextSection()
                }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(!(windowActions?.canGoNextSection ?? false))

                Divider()

                Button("Open in New Window") {
                    windowActions?.openInNewWindow()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .disabled(!(windowActions?.canToggleSectionActions ?? false))
            }

            CommandMenu("Navigate") {
                Button("New Tab") {
                    windowActions?.newTab()
                }
                .keyboardShortcut("t", modifiers: .command)
                .disabled(!(windowActions?.canNewTab ?? false))

                Button("Split View") {
                    windowActions?.toggleSplitPane()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(!(windowActions?.canNewTab ?? false))

                Divider()

                Button("Back") {
                    windowActions?.goBack()
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!(windowActions?.canGoBack ?? false))

                Button("Forward") {
                    windowActions?.goForward()
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!(windowActions?.canGoForward ?? false))

                Divider()

                Button("Volumes & XML…") {
                    corpus.isShowingVolumeManager = true
                }
                .keyboardShortcut("i", modifiers: [.command, .shift])
            }
        }

        WindowGroup("Provision Viewer", for: ProvisionRoute.self) { $route in
            PopOutProvisionWindow(initialRoute: route, corpus: corpus)
        }
        #if os(macOS)
        .defaultSize(width: 680, height: 720)
        #endif
    }

    private func setAllPanelsVisible(_ visible: Bool) {
        showTabBar = visible
        showSectionToolbar = visible
        showRelatedRegs = visible
        showJumpBar = visible
        showNestingHighlights = visible
        showSectionGutter = visible
        showHistoryNotes = visible
    }
}
