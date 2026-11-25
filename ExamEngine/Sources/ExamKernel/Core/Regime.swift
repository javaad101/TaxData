import Foundation

public typealias Cents = Int64

public enum Dollars {
    public static func from(_ wholeDollars: Int) -> Cents {
        Int64(wholeDollars) * 100
    }

    public static func format(_ cents: Cents) -> String {
        let sign = cents < 0 ? "-" : ""
        let absCents = Swift.abs(cents)
        let whole = absCents / 100
        let rem = absCents % 100
        let num = NumberFormatter.localizedString(
            from: NSNumber(value: whole),
            number: .decimal
        )
        if rem == 0 {
            return "\(sign)$\(num)"
        }
        return String(format: "%@$%@.%02lld", sign, num, rem)
    }
}

public enum TaxRegime: String, Codable, Sendable {
    case slidesPreOBBBA = "slides_pre_obbba"
    case enactedOBBBA = "enacted_obbba_pl_119_21"
}

public protocol ExamExplainable: Equatable, Codable, Sendable {
    var summaryText: String { get }
}

public struct DualWorldAnswer<Outcome: ExamExplainable>: Codable, Sendable {
    public let topicCode: String
    public let slideOutcome: Outcome
    public let obbbaOutcome: Outcome
    public let obbbaNote: String

    public var diverges: Bool { slideOutcome != obbbaOutcome }

    public init(
        topicCode: String,
        slideOutcome: Outcome,
        obbbaOutcome: Outcome,
        obbbaNote: String
    ) {
        self.topicCode = topicCode
        self.slideOutcome = slideOutcome
        self.obbbaOutcome = obbbaOutcome
        self.obbbaNote = obbbaNote
    }

    public func renderExam4Prose() -> String {
        if !diverges {
            return "\(obbbaOutcome.summaryText)\n\n" +
                "[OBBBA Check (\(topicCode)): \(obbbaNote)]"
        }
        return "If it is assumed that the world is as set forth in the slides " +
            "and the question and that we are to disregard recent changes in " +
            "the law, then the analysis is as follows: \(slideOutcome.summaryText)\n\n" +
            "Under current enacted Title 26 following the One Big Beautiful " +
            "Bill Act (Pub. L. 119-21, July 4, 2025), however, \(obbbaNote) " +
            "Accordingly: \(obbbaOutcome.summaryText)"
    }
}
