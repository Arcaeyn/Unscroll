import SwiftUI
import FamilyControls

struct PostingSettingsView: View {
    @State private var selection = PostingGate.selection
    @State private var enabled = PostingGate.enabled
    @State private var showPicker = false
    @State private var error: String?
    @AppStorage("posting.minutes") private var minutes = 5
    @AppStorage("posting.cooldown") private var cooldown = 180
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let committed = context.date < PostingGate.ready
            let posting = context.date < PostingGate.end
            Section {
                if AuthorizationCenter.shared.authorizationStatus != .approved {
                    Button("Allow Screen Time access") {
                        Task {
                            do {
                                try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                                enabled = PostingGate.enabled
                            } catch { self.error = error.localizedDescription }
                        }
                    }
                    Text("Screen Time access is required to block the Instagram app.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    Toggle("Protect native Instagram", isOn: Binding(
                        get: { enabled },
                        set: { value in
                            guard Date() >= PostingGate.ready else { return }
                            enabled = value
                            PostingGate.enabled = value
                            if value { PostingGate.reconcile() }
                            else { PostingGate.store.clearAllSettings() }
                        }))
                        .disabled(committed)
                    LabeledContent("Protection", value: !enabled ? "Off" : selection.applicationTokens.isEmpty ? "Choose an app" : posting ? "Posting window open" : "Blocking selected app")
                    ForEach(Array(selection.applicationTokens), id: \.self) { token in
                        Label(token)
                    }
                    Button("Choose Instagram") { showPicker = true }
                        .disabled(committed)
                    Text(selection.applicationTokens.count == 1 ? "1 app selected — choose only Instagram." : "Select just the native Instagram app.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Picker("Posting window", selection: $minutes) {
                        ForEach([1, 3, 5, 10, 15, 20, 30], id: \.self) { Text("\($0) min").tag($0) }
                    }.disabled(committed)
                    Picker("Cooldown after posting", selection: $cooldown) {
                        ForEach([30, 60, 120, 180, 240, 360, 720], id: \.self) { Text("\($0) min").tag($0) }
                    }.disabled(committed)
                    if posting {
                        Text("Posting ends \(PostingGate.end, style: .relative)")
                        Button("Finish posting & lock Instagram") { PostingGate.finish() }
                        Button("Open Instagram") { openInstagram() }
                    } else if committed {
                        Text("Next posting window \(PostingGate.ready, style: .relative)")
                    } else {
                        Button("Unlock Instagram for \(minutes) minutes") {
                            do {
                                try PostingGate.start(minutes: minutes, cooldown: cooldown)
                                if Date() < PostingGate.end { openInstagram() }
                            } catch { self.error = error.localizedDescription }
                        }
                        .disabled(!enabled || selection.applicationTokens.count != 1)
                    }
                }
                if let error { Text(error).foregroundStyle(.red) }
            } header: { Text("Instagram posting") } footer: {
                Text("Use Unscroll for your personal account and Instagram for work. The window runs in real time, even after leaving Instagram. Instagram stays blocked after the cooldown until you start another window. Rules cannot change during a window or cooldown. iOS blocks the entire selected app, not just its feed or one account. You can revoke access in iOS Settings; this is not a tamper-proof lock.")
            }
            .onChange(of: context.date) { _, now in PostingGate.reconcile(now: now) }
        }
        .familyActivityPicker(isPresented: $showPicker, selection: Binding(
            get: { selection },
            set: { value in
                guard Date() >= PostingGate.ready else { return }
                var appsOnly = FamilyActivitySelection()
                appsOnly.applicationTokens = value.applicationTokens
                selection = appsOnly
                PostingGate.selection = appsOnly
                PostingGate.reconcile()
            }))
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { PostingGate.reconcile() }
        }
    }

    private func openInstagram() {
        UIApplication.shared.open(URL(string: "instagram://app")!, options: [:]) { success in
            if !success { error = "Instagram could not open. Install the native Instagram app first." }
        }
    }
}
