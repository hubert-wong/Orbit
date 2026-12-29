import SwiftUI
import HarborBridge

/// The workspace browser is reached only after SSH host verification and login.
struct SSHWorkspacesView: View {
    let session: Session
    let board: Workspaces
    @State private var newKind: WorkspaceKind?
    @State private var nativeAgent = false
    @State private var showSetup = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var forget: Workspace?
    @State private var selectedRoute: Route?
    private var status: WorkspaceInventory? { board.inventory }
    private var running: [Workspace] { board.records.filter(board.isRunning) }
    private var ended: [Workspace] { board.records.filter { !board.isRunning($0) } }

    private var unavailableLabel: some View {
        Text("Unavailable")
            .font(Font.subheadline.bold())
            .foregroundStyle(Color.muted)
            .padding(.top, CGFloat(6))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 23) {
                    JobList(computer: session.mac.id)
                    if let message = board.message {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.circle")
                            Text(message).font(.callout)
                            Spacer(minLength: 0)
                            Button { board.message = nil } label: { Image(systemName: "xmark") }
                                .accessibilityLabel("Dismiss message")
                        }.foregroundStyle(Color.ink).padding(16)
                            .background(.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 18))
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            Text("SSH workspaces").font(.title2.bold())
                            Spacer()
                            if board.busy != nil {
                                ProgressView().controlSize(.small).padding(.trailing, 10)
                            } else {
                                Button { board.refresh() } label: {
                                    Image(systemName: "arrow.clockwise").frame(width: 38, height: 38)
                                }.accessibilityLabel("Refresh workspaces")
                            }
                        }.frame(minHeight: 38)
                        if status?.hasTmux == true {
                            HStack(spacing: 12) {
                                newButton(.shell, "New shell")
                                newButton(.agent, "Oh My Pi")
                            }
                            if running.isEmpty {
                                Text("Workspaces stay open on this host when you disconnect.")
                                    .font(.subheadline).foregroundStyle(Color.muted).lineSpacing(3).padding(.vertical, 4)
                            } else {
                                ForEach(running) { row($0, live: true) }
                            }
                            if !ended.isEmpty {
                                unavailableLabel
                                ForEach(ended) { row($0, live: false) }
                            }
                        } else if status != nil {
                            VStack(alignment: .leading, spacing: 12) {
                                Label("Set up tmux", systemImage: "terminal").font(.headline)
                                Text("Persistent shells need tmux. You can still use SSH and Screen Sharing.")
                                    .font(.subheadline).foregroundStyle(Color.muted)
                                Button("View setup", action: { showSetup = true }).font(.subheadline.bold())
                                if status?.canOpenDesktop == true && status?.hasOMP == true {
                                    Button("Start Oh My Pi in Tern on Mac") { nativeAgent = true; newKind = .agent }
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
                                .orbitPanel(23)
                        } else if board.busy != nil {
                            Text("Checking the host…").foregroundStyle(Color.muted)
                        } else {
                            Button("Check again") { board.refresh() }.buttonStyle(ActionStyle())
                        }
                    }
                    if let status {
                        if !status.isLinux {
                            Button {
                                if status.hasTern { board.openOnMac() }
                                else { showSetup = true }
                            } label: {
                                HStack(spacing: 12) {
                                    ConnectionIcon(service: .tern)
                                    Text(status.hasTern ? "Open Tern on Mac" : "Set up Tern").font(.headline)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                }.padding(16).orbitPanel(20)
                            }.buttonStyle(OrbitPress()).disabled(board.busy != nil).accessibilityIdentifier("openTern")
                        }
                        Button { showSetup = true } label: {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Text("Host setup").font(.headline)
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Color.muted)
                                }
                                HStack(spacing: 16) {
                                    requirement("Tern", status.hasTern)
                                    requirement("tmux", status.hasTmux)
                                    requirement("OMP", status.hasOMP)
                                }
                            }.padding(18)
                                .orbitPanel(23)
                        }.buttonStyle(OrbitPress()).accessibilityIdentifier("ternSetup")
                    }
                    HStack(spacing: 12) {
                        Button { session.switchTo(.desktop) } label: { Label("Screen", systemImage: "display") }
                        Button { session.switchTo(.terminal) } label: { Label("SSH", systemImage: "terminal") }
                    }.buttonStyle(ActionStyle(primary: false, compact: true)).orbitCluster()
                }
                .frame(maxWidth: 630).frame(maxWidth: .infinity).padding(.horizontal, 20)
                .padding(.top, 12).padding(.bottom, 28)
            }
            .foregroundStyle(Color.ink).background { OrbitBackdrop(quiet: true) }
            .animation(reduced ? nil : .smooth(duration: 0.31), value: running.map(\.id))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !session.embedded {
                        Button(action: session.disconnect) { Image(systemName: "xmark") }.accessibilityLabel("Disconnect")
                    }
                }
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text(session.mac.name).font(.headline).lineLimit(1)
                        HStack(spacing: 5) {
                            Circle().fill(.mint).frame(width: 7, height: 7)
                            Text("SSH · \(session.route?.rawValue ?? "")").font(.caption).foregroundStyle(Color.muted)
                        }
                    }.accessibilityElement(children: .combine)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Minimize session", systemImage: "rectangle.on.rectangle") { session.minimize() }
                        ForEach(session.embedded ? [] : session.mac.routes()) { route in
                            Button("Reconnect via \(route.rawValue)", systemImage: route.symbol) { selectedRoute = route }
                        }
                        Button("Browse Files", systemImage: "folder") { session.switchTo(.files) }
                        Button("Host setup", systemImage: "book") { showSetup = true }
                    } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Workspace options")
                }
            }
            .onChange(of: session.readyForOMP, initial: true) { _, ready in
                guard ready, session.consumeOMPRequest() else { return }
                if let existing = running.first(where: { $0.kind == .agent }) {
                    board.open(existing)
                } else if status?.hasOMP == true && status?.hasTmux == true {
                    nativeAgent = status?.canOpenDesktop == true
                    newKind = .agent
                } else {
                    showSetup = true
                }
            }
            .onChange(of: session.readyForWorkspace, initial: true) { _, ready in
                guard ready, session.consumeWorkspaceRequest() else { return }
                if let existing = running.first { board.open(existing) }
                else if status?.hasTmux != true || status?.hasTern != true { showSetup = true }
            }
            .sheet(item: $newKind) { kind in
                NewWorkspaceView(board: board, kind: kind, allowNative: nativeAgent).privateWhileInactive()
            }
            .sheet(isPresented: $showSetup) {
                NavigationStack { WorkspaceSetup(board: board, host: session.mac.name).toolbar { CloseButton() } }
                    .privateWhileInactive()
            }
            .confirmationDialog("Remove the local shortcut? Nothing on your Mac will be changed.", isPresented: .init(
                get: { forget != nil }, set: { if !$0 { forget = nil } }
            ), titleVisibility: .visible, presenting: forget) { item in
                Button("Forget workspace", role: .destructive) { board.forget(item) }
            }
            .confirmationDialog("Reconnect using this address?", isPresented: .init(
                get: { selectedRoute != nil }, set: { if !$0 { selectedRoute = nil } }
            ), presenting: selectedRoute) { route in
                Button("Use \(route.rawValue)") { session.start(only: route) }
            }
        }.tint(.action)
    }

    private func requirement(_ title: String, _ found: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: found ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(found ? Color.teal : .orange)
            Text(title).lineLimit(1).minimumScaleFactor(0.8)
        }.font(.subheadline.weight(.medium))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(title) \(found ? "installed" : "missing")")
    }

    private func newButton(_ kind: WorkspaceKind, _ title: String) -> some View {
        Button {
            if kind == .agent && status?.hasOMP != true { showSetup = true }
            else { nativeAgent = false; newKind = kind }
        } label: {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    ConnectionIcon(service: .terminal, omp: kind == .agent, size: 36)
                    Spacer()
                    Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(Color.muted)
                }
                Text(title).font(.headline)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }.padding(17).contentShape(RoundedRectangle(cornerRadius: 24))
                .orbitGlass(RoundedRectangle(cornerRadius: 24), interactive: true)
        }.buttonStyle(OrbitPress()).disabled(board.busy != nil).accessibilityIdentifier("new.\(kind.rawValue)")
    }

    private func row(_ workspace: Workspace, live: Bool) -> some View {
        HStack(spacing: 4) {
            Button {
                board.open(workspace)
            } label: {
                HStack(spacing: 12) {
                    ConnectionIcon(service: .terminal, omp: workspace.kind == .agent, size: 38)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(workspace.name).lineLimit(1).font(.headline)
                        Text(workspace.directory).font(.system(.caption, design: .monospaced))
                            .lineLimit(1).truncationMode(.middle).foregroundStyle(Color.muted)
                    }
                    Spacer(minLength: 2)
                    Circle().fill(live ? Color.mint : Color.gray).frame(width: 8, height: 8)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(!live).accessibilityIdentifier("workspace.\(workspace.name)")
            if live {
                Menu {
                    Button("Attach here", systemImage: "terminal") { board.open(workspace) }
                    if status?.canOpenDesktop == true {
                        Button("Show in Tern on Mac", systemImage: "display") { board.openOnMac(workspace) }
                    }
                } label: { Image(systemName: "ellipsis").frame(width: 42, height: 44) }
                    .accessibilityLabel("Workspace actions")
            } else {
                Button { forget = workspace } label: { Image(systemName: "minus.circle").frame(width: 42, height: 44) }
                    .accessibilityLabel("Forget workspace")
            }
        }.padding(.leading, 14).padding(.trailing, 5).padding(.vertical, 12)
            .orbitPanel(20)
            .disabled(board.busy != nil)
    }
}
