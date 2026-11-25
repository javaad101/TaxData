import Foundation

extension BasisSolver {
    static func solveCharitableBargain(
        _ f: BasisFactPattern, pricePaid: Cents, itemizes: Bool,
        agi: Cents, isCorp: Bool, regime: TaxRegime
    ) -> BasisOutcome {
        let giftPart = max(0, f.fmvAtTransfer - pricePaid)
        let allowable: Cents
        if regime == .slidesPreOBBBA {
            // Lawsky's part_donation() assumes § 1011(b) applies unconditionally whenever FMV > Price.
            allowable = giftPart
        } else if !itemizes && !isCorp {
            allowable = 0 // Enacted § 170(p) ($1k/$2k) is strictly cash-only!
        } else {
            let floorBps: Int64 = isCorp ? 100 : 50 // 1.0% corp vs 0.5% indiv AGI floor
            let floor = (agi * floorBps) / 10_000
            allowable = max(0, giftPart - floor)
        }
        let uses1011b = allowable > 0 && f.fmvAtTransfer > 0
        let allocBasis = uses1011b
            ? Int64((Double(f.donorBasis) * Double(pricePaid) / Double(f.fmvAtTransfer)).rounded())
            : f.donorBasis
        let sellerGain = uses1011b ? (pricePaid - allocBasis) : max(0, pricePaid - f.donorBasis)
        let rule = uses1011b
            ? "IRC § 1011(b) allocates basis pro-rata (\(Dollars.format(allocBasis))) because " +
              "\(Dollars.format(allowable)) is allowable under § 170"
            : "IRC § 1011(b) does NOT apply (Treas. Reg. § 1.1011-2(a)(1)) because $0 is " +
              "allowable under § 170, so \(f.transferor) recovers basis first"
        return BasisOutcome(
            transferorGain: sellerGain, gainBasis: pricePaid, lossBasis: pricePaid,
            transfereeGainOrLoss: nil, charitableDeductionAllowable: allowable,
            section1011bApplied: uses1011b,
            summaryText: "\(rule), yielding \(Dollars.format(sellerGain)) recognized gain."
        )
    }

    static func obbbaNote(for kind: BasisTransferKind) -> String {
        switch kind {
        case .charitableBargainSale:
            return "Pub. L. 119-21 §§ 70424-70425 (2026+) restricts § 170(p) ($1k/$2k non-itemizer " +
                "deduction) strictly to cash (never property) and imposes a 0.5%-of-AGI floor " +
                "(§ 170(b)(1)(I); 1% corporate floor under § 170(b)(2)(A)) on itemized gifts—" +
                "turning off IRC § 1011(b) whenever the allowable § 170 deduction is $0."
        case .pureGift:
            return "IRC § 1015(a) & (d)(6) are unchanged (Pub. L. 119-21 § 70106 raised the " +
                "§ 2010(c) gift/estate exclusion to $15,000,000 for 2026+)."
        default:
            return "Unchanged by Pub. L. 119-21."
        }
    }
}
