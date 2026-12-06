import Foundation

struct PostingWindow {
    let end: Date
    let ready: Date

    init(start: Date, minutes: Int, cooldown: Int) {
        end = start.addingTimeInterval(Double(minutes * 60))
        ready = end.addingTimeInterval(Double(cooldown * 60))
    }
    init(end: Date, ready: Date) {
        self.end = end
        self.ready = ready
    }
    func isOpen(at now: Date) -> Bool { now < end }
    func canStart(at now: Date) -> Bool { now >= ready }
}
