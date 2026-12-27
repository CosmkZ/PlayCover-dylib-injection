//
//  PlayAppView.swift
//  PlayCover
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PlayAppView: View {

    @Binding var selectedBackgroundColor: Color
    @Binding var selectedTextColor: Color
    @Binding var selected: PlayApp?
    @Binding var isList: Bool

    @StateObject var viewModel: PlayAppVM

    var body: some View {
        PlayAppConditionalView(selectedBackgroundColor: $selectedBackgroundColor,
                               selectedTextColor: $selectedTextColor,
                               selected: $selected,
                               showStartingProgress: $viewModel.showStartingProgress,
                               app: viewModel.app,
                               isList: isList)
            .gesture(TapGesture(count: 2).onEnded {
                // Launch the app from a separate thread (allow us to Sayori it if needed)
                Task(priority: .userInitiated) {
                    if !viewModel.app.isStarting {
                        viewModel.showStartingProgress = true
                        await viewModel.app.launch()
                        viewModel.showStartingProgress = false
                    }
                }
            })
            .simultaneousGesture(TapGesture().onEnded {
                selected = viewModel.app
            })
            .contextMenu {
                Button("playapp.settings", systemImage: "gear", action: {
                    viewModel.showSettings.toggle()
                })
                Button("playapp.openCache", systemImage: "folder", action: {
                    viewModel.app.openAppCache()
                })
                Button("playapp.showInFinder", systemImage: "finder", action: {
                    viewModel.app.showInFinder()
                })
                Divider()
                Group {
                    Button("playapp.keymap", systemImage: "keyboard", action: {
                        viewModel.showKeymapSheet.toggle()
                    })
                    Button("playapp.injectLib", systemImage: "puzzlepiece", action: {
                        viewModel.showInjectLibrary.toggle()
                    })
                }
                Divider()
                Group {
                    Button("playapp.clearCache", systemImage: "clear", action: {
                        selected = nil
                        Task { await Uninstaller.clearCachePopup(viewModel.app) }
                    })
                    Button("playapp.clearPreferences", systemImage: "clear", action: {
                        viewModel.showClearPreferencesAlert.toggle()
                    })
                    Button("playapp.clearPlayChain", systemImage: "clear", action: {
                        viewModel.showClearPlayChainAlert.toggle()
                    })
                }
                Divider()
                Button("playapp.delete", systemImage: "trash", action: {
                    selected = nil
                    Task { await Uninstaller.uninstallPopup(viewModel.app) }
                })
            }
            .alert("alert.app.preferences", isPresented: $viewModel.showClearPreferencesAlert) {
                Button("button.Proceed", role: .destructive) {
                    deletePreferences(app: viewModel.app.info.bundleIdentifier)
                    viewModel.showClearPreferencesAlert.toggle()
                }
                Button("button.Cancel", role: .cancel) { }
            }
            .alert("alert.app.clearPlayChain", isPresented: $viewModel.showClearPlayChainAlert) {
                Button("button.Proceed", role: .destructive) {
                    viewModel.app.clearPlayChain()
                    viewModel.showClearPlayChainAlert.toggle()
                }
                Button("button.Cancel", role: .cancel) { }
            }
            .sheet(isPresented: $viewModel.showSettings) {
                AppSettingsView(viewModel: AppSettingsVM(app: viewModel.app),
                                showKeymapSheet: $viewModel.showKeymapSheet)
            }
            .sheet(isPresented: $viewModel.showKeymapSheet) {
                KeymapView(showKeymapSheet: $viewModel.showKeymapSheet, viewModel: KeymapViewVM(app: viewModel.app))
            }
            .sheet(isPresented: $viewModel.showInjectLibrary) {
                InjectLibraryView(app: viewModel.app)
            }
    }

    func deletePreferences(app: String) {
        let plistURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library")
            .appendingPathComponent("Containers")
            .appendingEscapedPathComponent(app)
            .appendingPathComponent("Data")
            .appendingPathComponent("Library")
            .appendingPathComponent("Preferences")
            .appendingEscapedPathComponent(app)
            .appendingPathExtension("plist")

        guard FileManager.default.fileExists(atPath: plistURL.path) else { return }

        do {
            try FileManager.default.removeItem(atPath: plistURL.path)
        } catch {
            Log.shared.log("\(error)", isError: true)
        }
    }
}

struct PlayAppConditionalView: View {
    @Binding var selectedBackgroundColor: Color
    @Binding var selectedTextColor: Color
    @Binding var selected: PlayApp?
    @Binding var showStartingProgress: Bool

    @State var app: PlayApp
    @State var appIcon: NSImage?
    @State var isList: Bool
    @State var hasPlayTools: Bool?

    var body: some View {
        Group {
            if isList {
                HStack(alignment: .center, spacing: 0) {
                    Group {
                        if let image = appIcon {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                        } else {
                            Rectangle()
                                 .fill(.regularMaterial)
                                 .overlay {
                                     ProgressView()
                                         .progressViewStyle(.circular)
                                         .controlSize(.small)
                                 }
                        }
                    }
                    .frame(width: 30, height: 30)
                    .cornerRadius(7.5)
                    .shadow(radius: 1)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 5)

                    Text(app.name)
                        .foregroundColor(selected?.url == app.url ?
                                         selectedTextColor : Color.primary)
                    if !(hasPlayTools ?? true) {
                        Image(systemName: "exclamationmark.triangle")
                            .padding(.leading, 15)
                            .help("settings.noPlayTools")
                    }
                    if showStartingProgress {
                        ProgressView()
                            .scaleEffect(0.5)
                            .frame(width: 30, height: 30)
                    }
                    Spacer()
                    Text(app.settings.info.bundleVersion)
                        .padding(.horizontal, 15)
                        .foregroundColor(.secondary)
                }
                .contentShape(Rectangle())
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(selected?.url == app.url ?
                            selectedBackgroundColor : Color.clear)
                        .brightness(-0.2)
                    )
            } else {
                LazyVStack {
                    Group {
                        if let image = appIcon {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                        } else {
                            Rectangle()
                                 .fill(.regularMaterial)
                                 .overlay {
                                     ProgressView()
                                         .progressViewStyle(.circular)
                                 }
                        }
                    }
                    .cornerRadius(15)
                    .shadow(radius: 1)
                    .frame(width: 60, height: 60)

                    let noPlayToolsWarning = Text(
                        (hasPlayTools ?? true) ? "" : "\(Image(systemName: "exclamationmark.triangle"))  "
                    )
                    HStack {
                        Text("\(noPlayToolsWarning)\(app.name)")
                            .lineLimit(1)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .foregroundColor(selected?.url == app.url ?
                                             selectedTextColor : Color.primary)
                            .background(
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(selected?.url == app.url ?
                                          selectedBackgroundColor : Color.clear)
                                    .brightness(-0.2)
                            )
                            .help(!(hasPlayTools ?? true) ? "settings.noPlayTools" : "")
                            .frame(height: 20)
                        if showStartingProgress {
                            ProgressView()
                                .padding(.leading, 10)
                                .scaleEffect(0.5)
                                .frame(width: 20, height: 20)
                        }
                    }
                }
                .frame(width: 130, height: 130)
            }
        }
        .task(priority: .userInitiated) {
            let appURL = app.url
            let bundleIdentifier = app.info.bundleIdentifier
            let bundleVersion = app.info.bundleVersion
            let primaryIconName = app.info.primaryIconName
            let iconData = await Task.detached(priority: .utility) {
                Cacher.shared.resolveLocalIconData(
                    at: appURL,
                    bundleIdentifier: bundleIdentifier,
                    bundleVersion: bundleVersion,
                    primaryIconName: primaryIconName
                )
            }.value
            appIcon = iconData.flatMap(NSImage.init(data:))
        }
        .task(priority: .background) {
            hasPlayTools = app.hasPlayTools()
            showStartingProgress = app.isStarting
        }
    }
}

struct InjectLibraryView: View {
    @Environment(\.dismiss) private var dismiss
    let app: PlayApp

    @AppStorage("playapp.injectLibWarningShown") private var hasShownWarning = false
    @State private var libraries: [URL] = []
    @State private var hasPlayTools = true
    @State private var showWarning = false
    @State private var pendingRemoval: URL?
    @State private var isBusy = false
    @State private var resultMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("playapp.injectLib.title")
                    .font(.title2)
                    .bold()
                Text("\(app.name) · \(app.info.bundleIdentifier)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            if !hasPlayTools {
                Label("playapp.injectLib.noPlayTools", systemImage: "exclamationmark.triangle.fill")
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            if libraries.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "puzzlepiece")
                        .font(.system(size: 28))
                        .foregroundColor(.secondary)
                    Text("playapp.injectLib.empty")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(libraries, id: \.self) { library in
                        HStack(spacing: 10) {
                            Image(systemName: "puzzlepiece")
                                .foregroundColor(.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(library.lastPathComponent)
                                    .lineLimit(1)
                                Text("Frameworks/UserPlugins")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                pendingRemoval = library
                            } label: {
                                Label("playapp.injectLib.remove", systemImage: "minus.circle")
                            }
                            .disabled(isBusy)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .frame(minHeight: 180)
            }

            if let resultMessage {
                Text(resultMessage)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("playapp.injectLib.note")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            HStack {
                if isBusy {
                    ProgressView()
                        .controlSize(.small)
                }
                Spacer()
                Button("button.OK") {
                    dismiss()
                }
                Button {
                    if hasShownWarning {
                        selectAndInjectDylibs()
                    } else {
                        showWarning = true
                    }
                } label: {
                    Label("playapp.injectLib.add", systemImage: "plus")
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isBusy || !hasPlayTools)
            }
        }
        .padding(20)
        .frame(minWidth: 540, minHeight: 360)
        .onAppear {
            refresh()
        }
        .alert("playapp.injectLib.warningTitle", isPresented: $showWarning) {
            Button("button.Cancel", role: .cancel) {}
            Button("playapp.injectLib.warningConfirm", role: .destructive) {
                hasShownWarning = true
                selectAndInjectDylibs()
            }
        } message: {
            Text("playapp.injectLib.warningMessage")
        }
        .alert("playapp.injectLib.removeConfirm", isPresented: Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        )) {
            Button("button.Cancel", role: .cancel) {
                pendingRemoval = nil
            }
            Button("playapp.injectLib.remove", role: .destructive) {
                if let library = pendingRemoval {
                    removeDylib(library)
                }
            }
        } message: {
            Text(pendingRemoval?.lastPathComponent ?? "")
        }
    }

    private func refresh() {
        libraries = PlayTools.userDylibs(bundleIdentifier: app.info.bundleIdentifier)
        hasPlayTools = app.hasPlayTools()
    }

    private func selectAndInjectDylibs() {
        let panel = NSOpenPanel()
        panel.title = NSLocalizedString("playapp.injectLib.selectTitle", comment: "")
        panel.message = NSLocalizedString("playapp.injectLib.selectMessage", comment: "")
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [UTType(filenameExtension: "dylib") ?? .unixExecutable]
        panel.begin { response in
            guard response == .OK, !panel.urls.isEmpty else { return }
            let selectedURLs = panel.urls
            isBusy = true
            resultMessage = nil
            Task(priority: .userInitiated) {
                var succeeded = 0
                var failed = 0
                for url in selectedURLs {
                    do {
                        try PlayTools.addUserDylib(at: url,
                                                   bundleIdentifier: app.info.bundleIdentifier,
                                                   appExecutable: app.executable)
                        succeeded += 1
                    } catch {
                        failed += 1
                        Log.shared.error(error)
                    }
                }
                let message = String(format: NSLocalizedString("playapp.injectLib.result", comment: ""),
                                     succeeded, failed)
                Task { @MainActor in
                    refresh()
                    resultMessage = message
                    isBusy = false
                }
            }
        }
    }

    private func removeDylib(_ library: URL) {
        isBusy = true
        resultMessage = nil
        Task(priority: .userInitiated) {
            do {
                try PlayTools.removeUserDylib(named: library.lastPathComponent,
                                              bundleIdentifier: app.info.bundleIdentifier,
                                              appExecutable: app.executable)
            } catch {
                Log.shared.error(error)
            }
            Task { @MainActor in
                pendingRemoval = nil
                refresh()
                isBusy = false
            }
        }
    }
}
