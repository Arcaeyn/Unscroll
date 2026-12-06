import SwiftUI
import FamilyControls

/// A stable navigation destination owns the picker sheet, rather than a timed Form section.
struct PostingSettingsView: View {
    var body: some View {
        Section {
            NavigationLink {
                PostingDashboard()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "camera.aperture")
                        .font(.title2).foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(.indigo.gradient, in: RoundedRectangle(cornerRadius: 15))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Post with purpose").font(.headline)
                        Text("A little time to create. Then back to your day.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }
            }
            .buttonStyle(.automatic)
        }
    }
}

struct PostingDashboard: View {
    @State private var selection = PostingGate.selection
    @State private var draft = FamilyActivitySelection()
    @State private var enabled = PostingGate.enabled
    @State private var authorized = AuthorizationCenter.shared.authorizationStatus == .approved
    @State private var showPicker = false
    @State private var requesting = false
    @State private var error: String?
    @State private var now = Date()
    @AppStorage("posting.minutes") private var minutes = 5
    @AppStorage("posting.cooldown") private var cooldown = 180
    @Environment(\.scenePhase) private var scenePhase
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var committed: Bool { now < PostingGate.ready }
    private var posting: Bool { now < PostingGate.end }
    private var configured: Bool { authorized && enabled && selection.applicationTokens.count == 1 }
    private var accent: Color { posting ? .orange : .indigo }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                hero
                if !authorized || selection.applicationTokens.count != 1 {
                    setup
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text("YOUR RHYTHM").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        durationMenu("Time to post", icon: "camera", value: $minutes,
                                     options: [1, 3, 5, 10, 15, 20, 30])
                        durationMenu("Time away", icon: "leaf", value: $cooldown,
                                     options: [30, 60, 120, 180, 240, 360, 720])
                    }
                    if committed {
                        Label("Your rhythm stays fixed until this cooldown ends.", systemImage: "lock")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }.card()

                if authorized && selection.applicationTokens.count == 1 {
                    VStack(spacing: 16) {
                        ForEach(Array(selection.applicationTokens), id: \.self) { Label($0) }
                        Toggle("Protect between posting windows", isOn: Binding(
                            get: { enabled }, set: { value in
                                guard !committed else { return }
                                enabled = value
                                PostingGate.enabled = value
                                if value { PostingGate.reconcile() }
                                else { PostingGate.store.clearAllSettings() }
                            }))
                            .disabled(committed)
                        Button("Change selected app") { presentPicker() }
                            .disabled(committed)
                    }.card()
                }
                if let error {
                    Label(error, systemImage: "exclamationmark.circle")
                        .font(.callout).foregroundStyle(.red).card()
                }
                VStack(alignment: .leading, spacing: 10) {
                    Label("Personal here. Professional there.", systemImage: "person.crop.circle")
                        .font(.subheadline.weight(.semibold))
                    Text("Keep your personal account in Unscroll and your work account in Instagram. Posting time keeps counting when you leave the app. After your break, start a new window whenever you're ready.")
                    Text("Instagram disappears from your Home Screen during the cooldown and returns for your posting window. This protects the whole Instagram app. It cannot limit you to posting or one account. Screen Time access can be revoked in iPhone Settings.")
                }
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            }
            .padding(20)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Posting windows")
        .navigationBarTitleDisplayMode(.inline)
        .tint(.indigo)
        .sheet(isPresented: $showPicker) {
            NavigationStack {
                FamilyActivityPicker(selection: $draft)
                    .navigationTitle("Choose Instagram")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showPicker = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { saveSelection() }
                                .fontWeight(.semibold)
                                .disabled(draft.applicationTokens.count != 1 || !draft.categoryTokens.isEmpty || !draft.webDomainTokens.isEmpty)
                        }
                    }
                Text("Expand a category and select only the Instagram app.")
                    .font(.footnote).foregroundStyle(.secondary).padding()
            }
        }
        .onReceive(ticker) { date in
            now = date
            PostingGate.reconcile(now: date)
        }
        .onAppear { refresh() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { refresh() } }
    }

    private var hero: some View {
        VStack(spacing: 18) {
            Image(systemName: posting ? "camera.fill" : committed ? "leaf.fill" : "lock.shield.fill")
                .font(.system(size: 30)).foregroundStyle(accent)
                .frame(width: 76, height: 76)
                .background(accent.opacity(0.1), in: Circle())
            VStack(spacing: 8) {
                Text(posting ? "Make something good." : committed ? "You're done for now." : configured ? "Ready when you are." : "Less scrolling. More creating.")
                    .font(.title2.weight(.bold)).multilineTextAlignment(.center)
                Text(posting ? "Your posting window closes in" : committed ? "Your next posting window is available in" : configured ? "Instagram is hidden until you open a posting window." : "Give Instagram a purpose and a time limit.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            if posting || committed {
                Text(Clock.short(max(0, (posting ? PostingGate.end : PostingGate.ready).timeIntervalSince(now))))
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit().contentTransition(.numericText())
            }
            if posting {
                primaryButton("Open Instagram", icon: "arrow.up.right") { openInstagram() }
                Button("I'm done — lock Instagram") { PostingGate.finish(); refresh() }
                    .font(.subheadline.weight(.semibold))
            } else if committed {
                Label("Take a break. Your next window will be here.", systemImage: "checkmark.seal")
                    .font(.footnote).foregroundStyle(.secondary)
            } else if configured {
                primaryButton("Unlock for \(duration(minutes))", icon: "lock.open") {
                    do {
                        try PostingGate.start(minutes: minutes, cooldown: cooldown)
                        refresh()
                        if posting { openInstagram() }
                    } catch { self.error = error.localizedDescription }
                }
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12).card()
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("A quick setup").font(.headline)
            Label("Allow Screen Time access", systemImage: authorized ? "checkmark.circle.fill" : "1.circle")
                .foregroundStyle(authorized ? Color.indigo : .primary)
            if !authorized {
                primaryButton(requesting ? "Requesting access…" : "Allow Screen Time", icon: "hand.raised") {
                    requesting = true
                    Task {
                        defer { requesting = false }
                        do {
                            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                            refresh()
                        } catch { self.error = error.localizedDescription }
                    }
                }.disabled(requesting)
            }
            Label("Select the Instagram app", systemImage: "2.circle")
            Button { presentPicker() } label: {
                HStack { Text("Choose Instagram"); Spacer(); Image(systemName: "chevron.right") }
                    .font(.body.weight(.semibold)).padding(16)
                    .background(Color.indigo.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain).foregroundStyle(.indigo).disabled(requesting)
            Text("Select Instagram itself, rather than an entire category. Protection turns on when you save.")
                .font(.footnote).foregroundStyle(.secondary)
        }.card()
    }

    private func durationMenu(_ title: String, icon: String, value: Binding<Int>, options: [Int]) -> some View {
        Menu {
            Picker(title, selection: value) {
                ForEach(options, id: \.self) { Text(duration($0)).tag($0) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Label(title, systemImage: icon).font(.caption).foregroundStyle(.secondary)
                HStack {
                    Text(duration(value.wrappedValue)).font(.title3.weight(.bold))
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                }
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
        .foregroundStyle(.primary).disabled(committed)
    }

    private func primaryButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.body.weight(.semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 16)
                .foregroundStyle(.white).background(accent.gradient, in: RoundedRectangle(cornerRadius: 16))
        }.buttonStyle(.plain)
    }

    private func duration(_ minutes: Int) -> String {
        minutes >= 60 && minutes % 60 == 0 ? "\(minutes / 60) hr" : "\(minutes) min"
    }
    private func presentPicker() {
        error = nil
        Task {
            do {
                if AuthorizationCenter.shared.authorizationStatus != .approved {
                    requesting = true
                    defer { requesting = false }
                    try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                }
                refresh()
                draft = selection
                showPicker = true
            } catch { self.error = error.localizedDescription }
        }
    }
    private func saveSelection() {
        guard draft.applicationTokens.count == 1 else { return }
        guard Date() >= PostingGate.ready || PostingGate.selection.applicationTokens.isEmpty else {
            error = "You can change apps after the cooldown ends."
            showPicker = false
            return
        }
        var apps = FamilyActivitySelection()
        apps.applicationTokens = draft.applicationTokens
        selection = apps
        PostingGate.selection = apps
        enabled = true
        PostingGate.enabled = true
        PostingGate.reconcile()
        showPicker = false
        refresh()
    }
    private func refresh() {
        now = Date()
        authorized = AuthorizationCenter.shared.authorizationStatus == .approved
        selection = PostingGate.selection
        enabled = PostingGate.enabled
        PostingGate.reconcile()
    }
    private func openInstagram() {
        UIApplication.shared.open(URL(string: "instagram://app")!, options: [:]) { success in
            if !success { error = "Install Instagram to open your posting window." }
        }
    }
}

private extension View {
    func card() -> some View {
        self.padding(20)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
    }
}
