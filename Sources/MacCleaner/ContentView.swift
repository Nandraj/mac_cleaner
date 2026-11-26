import SwiftUI

struct ContentView: View {
    @StateObject private var vm = CleanerViewModel()

    var body: some View {
        NavigationSplitView {
            SidebarView(vm: vm)
                .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 400)
        } detail: {
            ResultsView(vm: vm)
        }
        .frame(minWidth: 960, minHeight: 620)
        .confirmationDialog("Move selected items to the Trash?", isPresented: $vm.showConfirm, titleVisibility: .visible) {
            Button(vm.dryRun ? "Run dry run" : "Move \(vm.selected.count) items to Trash", role: vm.dryRun ? nil : .destructive) {
                vm.trashSelected()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("\(vm.selected.count) items, \(Fmt.bytes(vm.selectedBytes)). They go to the Trash, so you can put them back. Nothing is permanently deleted.")
        }
        .alert("Result", isPresented: Binding(get: { vm.reportText != nil }, set: { if !$0 { vm.reportText = nil } })) {
            Button("OK") { vm.reportText = nil }
        } message: { Text(vm.reportText ?? "") }
    }
}

struct SidebarView: View {
    @ObservedObject var vm: CleanerViewModel

    var body: some View {
        List {
            ForEach(CategoryGroup.allCases, id: \.self) { group in
                Section(group.rawValue) {
                    ForEach(vm.categories.filter { $0.group == group }) { cat in
                        Toggle(isOn: vm.enabledBinding(cat.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(cat.title)
                                Text(cat.detail).font(.caption).foregroundStyle(.secondary)
                                if let c = cat.caution { Text(c).font(.caption2).foregroundStyle(.orange) }
                            }
                        }
                        .toggleStyle(.checkbox)
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                Button { vm.scan() } label: {
                    Label("Scan (read-only)", systemImage: "magnifyingglass").frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .disabled(vm.phase != .idle || vm.enabledIDs.isEmpty)
                Text("Scanning never changes any file.").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(12)
            .background(.bar)
        }
    }
}

struct ResultsView: View {
    @ObservedObject var vm: CleanerViewModel

    var body: some View {
        Group {
            if vm.phase == .scanning || vm.phase == .trashing {
                VStack(spacing: 12) { ProgressView(); Text(vm.scanStatus).foregroundStyle(.secondary) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !vm.hasScanned {
                placeholder("Choose categories, then press Scan.",
                            "You will review every item before anything is moved to the Trash.")
            } else if vm.candidates.isEmpty {
                placeholder("Nothing to clean in the chosen categories.", "")
            } else {
                list
            }
        }
        .safeAreaInset(edge: .bottom) { footer }
    }

    private func placeholder(_ title: String, _ sub: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "sparkles").font(.largeTitle).foregroundStyle(.secondary)
            Text(title).font(.headline)
            if !sub.isEmpty { Text(sub).foregroundStyle(.secondary) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var list: some View {
        List {
            ForEach(vm.groups, id: \.category.id) { group in
                Section {
                    ForEach(group.items) { item in
                        Toggle(isOn: vm.selectedBinding(item.id)) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(item.name)
                                        if item.isRecent {
                                            Text("modified <1h ago").font(.caption2).foregroundStyle(.orange)
                                        }
                                    }
                                    Text(Fmt.shortPath(item.url)).font(.caption).foregroundStyle(.secondary)
                                        .lineLimit(1).truncationMode(.middle)
                                }
                                Spacer()
                                Text(Fmt.bytes(item.size)).monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }
                } header: {
                    HStack {
                        Text(group.category.title).font(.headline)
                        Text(Fmt.bytes(group.items.reduce(0) { $0 + $1.size })).foregroundStyle(.secondary)
                        Spacer()
                        Button("Select all") { vm.setAll(true, in: group.category) }
                        Button("Select none") { vm.setAll(false, in: group.category) }
                    }.buttonStyle(.link)
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            if vm.hasScanned && !vm.candidates.isEmpty {
                Text("\(vm.selected.count) of \(vm.candidates.count) selected · \(Fmt.bytes(vm.selectedBytes)) of \(Fmt.bytes(vm.totalBytes))")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Dry run", isOn: $vm.dryRun).toggleStyle(.checkbox)
            Button("Review & Move to Trash…") { vm.showConfirm = true }
                .buttonStyle(.borderedProminent)
                .disabled(vm.selected.isEmpty || vm.phase != .idle)
        }
        .padding(12)
        .background(.bar)
    }
}
