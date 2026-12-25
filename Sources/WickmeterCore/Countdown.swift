/// What the menu bar shows.
public struct Countdown: Equatable, Sendable {
    public enum Level: Sendable { case normal, warning, over }

    /// "1:19" left, or "+0:10" past the limit.
    public let text: String
    public let level: Level
    /// Share of the budget still left, 1 (untouched) to 0 (burnt out): the height of the candle.
    public let fractionLeft: Double

    public init(usedMinutes used: Double, limitMinutes limit: Int, warningMinutes: Int = 30) {
        let left = Double(limit) - used
        fractionLeft = limit > 0 ? min(max(left / Double(limit), 0), 1) : 0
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
