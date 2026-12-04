import AppIntents
import SwiftUI
import TaxData

@main
struct TaxCodeApp: App {
    @State private var document = TaxWorkflowDocument()
    @State private var corpus = CorpusController()
    @FocusedValue(\.focusedWindowActions) private var windowActions
    @AppStorage("readerFontSize") private var readerFontSize: Double = 16.0
    @AppStorage(ViewVisibilityKey.showTabBar) private var showTabBar: Bool = false
    @AppStorage(ViewVisibilityKey.showSectionToolbar) private var showSectionToolbar: Bool = false
    @AppStorage(ViewVisibilityKey.showRelatedRegs) private var showRelatedRegs: Bool = false
    @AppStorage(ViewVisibilityKey.showSubsectionJumpBar) private var showSubsectionJumpBar: Bool = false
    @AppStorage(ViewVisibilityKey.showSectionGutter) private var showSectionGutter: Bool = false
    @AppStorage(ViewVisibilityKey.showHistoryNotes) private var showHistoryNotes: Bool = false
    @AppStorage(ViewVisibilityKey.showSidebarFooter) private var showSidebarFooter: Bool = false
    @AppStorage(ViewVisibilityKey.showSearchScope) private var showSearchScope: Bool = false
    @AppStorage(ViewVisibilityKey.showNotesInspector) private var showNotesInspector: Bool = false

    init() {
        TaxLawShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup("Tax Code") {
            WorkspaceView(document: $document, corpus: corpus)
        }
        #if os(macOS)
        .defaultSize(width: 1220, height: 820)
        #endif
        .commands {
            CommandGroup(after: .textEditing) {
                Button("Find…") {
                    windowActions?.focusSearch()
                }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(windowActions == nil)
            }

            CommandGroup(after: .toolbar) {
                Divider()
                Toggle("Tab Bar", isOn: $showTabBar)
                Toggle("Section Toolbar", isOn: $showSectionToolbar)
                Toggle("Related Regulations", isOn: $showRelatedRegs)
                Toggle("Subsection Jump Bar", isOn: $showSubsectionJumpBar)
                Toggle("Subsection Gutter", isOn: $showSectionGutter)
                Toggle("History & Statutory Notes", isOn: $showHistoryNotes)
                Toggle("Sidebar Status Bar", isOn: $showSidebarFooter)
                Toggle("Search Scope", isOn: $showSearchScope)
                Toggle("Notes Inspector", isOn: $showNotesInspector)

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
                Button("Show/Hide Notes") {
                    windowActions?.toggleNotes()
                }
                .keyboardShortcut("n", modifiers: [.command, .option])
                .disabled(!(windowActions?.canToggleSectionActions ?? false))

                Button(windowActions?.isCurrentPinned == true ? "Unpin Section" : "Pin Section") {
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
                Button("Search") {
                    windowActions?.focusSearch()
                }
                .keyboardShortcut("k", modifiers: .command)
                .disabled(windowActions == nil)

                Divider()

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
        showSubsectionJumpBar = visible
        showSectionGutter = visible
        showHistoryNotes = visible
        showSidebarFooter = visible
        showSearchScope = visible
        showNotesInspector = visible
    }
}
