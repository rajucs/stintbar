/// What the menu bar shows.
public struct Countdown: Equatable, Sendable {
    public enum Level: Sendable { case normal, warning, over }

    /// "1:19" left, or "+0:10" past the limit.
    public let text: String
    public let level: Level

    public init(usedMinutes used: Double, limitMinutes limit: Int, warningMinutes: Int = 30) {
        let left = Double(limit) - used
        let total = Int(abs(left).rounded(.toNearestOrEven))
        let minutes = total % 60
        let clock = "\(total / 60):\(minutes < 10 ? "0" : "")\(minutes)"
        text = left < 0 && total > 0 ? "+\(clock)" : clock
        if left <= 0 {
            level = .over
        } else if left <= Double(warningMinutes) {
            level = .warning
        } else {
            level = .normal
        }
    }
}
