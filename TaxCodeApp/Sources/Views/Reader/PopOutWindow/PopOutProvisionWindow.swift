//
//  PopOutProvisionWindow.swift
//  TaxCode
//
//  Created by Javaad Ali.
//  Copyright © 2026 Javaad Ali. All rights reserved.
//

import SwiftUI
import TaxData

public struct PopOutProvisionWindow: View {
    public let initialRoute: ProvisionRoute?
    public let corpus: CorpusController
    @State private var currentRoute: ProvisionRoute?
    @State private var backStack: [ProvisionRoute] = []
    @State private var forwardStack: [ProvisionRoute] = []
    @State private var showInspector: Bool = false

    public init(initialRoute: ProvisionRoute?, corpus: CorpusController) {
        self.initialRoute = initialRoute
        self.corpus = corpus
        self._currentRoute = State(initialValue: initialRoute)
    }

    public var body: some View {
        VStack(spacing: 0) {
            if let route = currentRoute {
                HStack(spacing: 8) {
                    BackForwardGlassPillView(
                        canGoBack: !backStack.isEmpty,
                        canGoForward: !forwardStack.isEmpty,
                        onGoBack: {
                            if let prev = backStack.popLast() {
                                forwardStack.append(route)
                                currentRoute = prev
                            }
                        },
                        onGoForward: {
                            if let next = forwardStack.popLast() {
                                backStack.append(route)
                                currentRoute = next
                            }
                        }
                    )

                    Text(corpus.title(forSectionID: route.sectionID))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Button {
                        showInspector.toggle()
                    } label: {
                        Label("Notes Inspector", systemImage: "sidebar.right")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Show/Hide Notes Inspector")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.bar)

                Divider()

                ProvisionReaderView(
                    route: route,
                    document: nil,
                    corpus: corpus,
                    isSplitSecondary: false,
                    isPopOutWindow: true,
                    onNavigate: { next in
                        if next != route {
                            backStack.append(route)
                            forwardStack.removeAll()
                            currentRoute = next
                        }
                    },
                    onToggleNotes: {
                        showInspector.toggle()
                    }
                )
            } else {
                ContentUnavailableView("Select a Provision", systemImage: "doc.text")
            }
        }
        .inspector(isPresented: $showInspector) {
            NotesInspectorView(
                sectionID: currentRoute?.sectionID,
                corpus: corpus,
                document: nil,
                onStudyDataChanged: {},
                onClose: {
                    showInspector = false
                }
            )
            .inspectorColumnWidth(min: 250, ideal: 300, max: 420)
        }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 520)
        #endif
    }
}
