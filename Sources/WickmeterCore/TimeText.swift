public enum TimeText {
    /// "2h 13m". The sign is dropped.
    public static func duration(minutes: Double) -> String {
        // Half-to-even, the same as Python's round() in the prototype.
        let total = Int(abs(minutes).rounded(.toNearestOrEven))
        let remainder = total % 60
        return "\(total / 60)h \(remainder < 10 ? "0" : "")\(remainder)m"
    }

    public static func summary(usedMinutes used: Double, limitMinutes limit: Int) -> String {
        let left = Double(limit) - used
        let head = "Today \(duration(minutes: used)) of \(duration(minutes: Double(limit)))."
        if left >= 0 {
            return "\(head) \(duration(minutes: left)) left."
        }
        return "\(head) Over by \(duration(minutes: left))."
    }
}
