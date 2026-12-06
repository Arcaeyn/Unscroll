import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

/// Shared by the app and Screen Time extension. Instagram stays shielded except during a session.
enum PostingGate {
    static let defaults = UserDefaults(suiteName: "group.com.marshallz.unscroll")!
    static let store = ManagedSettingsStore(named: .init("posting"))
    static let activity = DeviceActivityName("posting-window")
    static var selection: FamilyActivitySelection {
        get { (defaults.data(forKey: "posting.selection").flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) }) ?? FamilyActivitySelection() }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: "posting.selection")
            defaults.synchronize()
        }
    }
    static var enabled: Bool {
        get { defaults.bool(forKey: "posting.enabled") }
        set {
            defaults.set(newValue, forKey: "posting.enabled")
            defaults.synchronize()
        }
    }
    static var end: Date { Date(timeIntervalSince1970: defaults.double(forKey: "posting.end")) }
    static var ready: Date { Date(timeIntervalSince1970: defaults.double(forKey: "posting.ready")) }
    static func reconcile(now: Date = Date()) {
        // This store owns native-app protection only. Explicitly remove website and
        // category policies on every entry point, including extension callbacks,
        // so persisted policies cannot spill into Unscroll's WKWebView.
        store.shield.webDomains = nil
        store.shield.webDomainCategories = nil
        store.shield.applicationCategories = nil
        store.webContent.blockedByFilter = nil
        let shouldBlock = enabled && !PostingWindow(end: end, ready: ready).isOpen(at: now)
        // Block native applications directly instead of using a shield overlay.
        // iOS hides these apps and prevents launch; no website token is supplied.
        store.application.blockedApplications = shouldBlock
            ? Set(selection.applicationTokens.map { Application(token: $0) }) : nil
        // Migrate the previous overlay without resetting the posting/cooldown deadlines.
        store.shield.applications = nil
    }
    static func start(minutes: Int, cooldown: Int, now: Date = Date()) throws {
        guard enabled, now >= ready, !selection.applicationTokens.isEmpty else { return }
        let window = PostingWindow(start: now, minutes: minutes, cooldown: cooldown)
        let end = window.end
        // A schedule must last at least 15 minutes. Its warning marks our shorter wall-clock deadline.
        let monitorEnd = Date(timeIntervalSince1970: ceil(end.timeIntervalSince1970) + 15 * 60)
        let components: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        let schedule = DeviceActivitySchedule(
            intervalStart: Calendar.current.dateComponents(components, from: now),
            intervalEnd: Calendar.current.dateComponents(components, from: monitorEnd),
            repeats: false, warningTime: DateComponents(minute: 15))
        defaults.set(end.timeIntervalSince1970, forKey: "posting.end")
        defaults.set(window.ready.timeIntervalSince1970, forKey: "posting.ready")
        do {
            try DeviceActivityCenter().startMonitoring(activity, during: schedule)
            reconcile(now: now)
        } catch {
            defaults.removeObject(forKey: "posting.end")
            defaults.removeObject(forKey: "posting.ready")
            reconcile(now: now)
            throw error
        }
    }
    static func finish() {
        // Keep the original cooldown deadline, even if posting finishes early.
        defaults.set(0, forKey: "posting.end")
        reconcile()
    }
}
