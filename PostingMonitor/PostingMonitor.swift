import DeviceActivity

final class PostingMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        PostingGate.reconcile()
    }
    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        PostingGate.reconcile()
    }
    override func intervalDidEnd(for activity: DeviceActivityName) {
        PostingGate.reconcile()
    }
}
