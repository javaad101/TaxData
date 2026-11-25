import Foundation

public enum BasisSolver {
    public static func solveDual(_ f: BasisFactPattern) -> DualWorldAnswer<BasisOutcome> {
        let slide = solve(f, regime: .slidesPreOBBBA)
        let obbba = solve(f, regime: .enactedOBBBA)
        return DualWorldAnswer(
            topicCode: codeLabel(for: f.kind),
            slideOutcome: slide,
            obbbaOutcome: obbba,
            obbbaNote: obbbaNote(for: f.kind)
        )
    }

    public static func solve(_ f: BasisFactPattern, regime: TaxRegime) -> BasisOutcome {
        switch f.kind {
        case .pureGift(let giftTax):
            return solvePureGift(f, giftTaxPaid: giftTax)
        case .bequest:
            let g = f.laterSalePrice.map { $0 - f.fmvAtTransfer }
            let txt = "\(f.transferor) recognizes $0; under IRC § 1014(a)(1) & § 1223(9), " +
                "\(f.transferee) takes a date-of-death FMV basis of \(Dollars.format(f.fmvAtTransfer)) " +
                "with an automatic long-term holding period" + saleSuffix(f.transferee, g)
            return BasisOutcome(
                transferorGain: 0, gainBasis: f.fmvAtTransfer, lossBasis: f.fmvAtTransfer,
                transfereeGainOrLoss: g, summaryText: txt
            )
        case .spousal1041:
            let g = f.laterSalePrice.map { $0 - f.donorBasis }
            let txt = "Under IRC § 1041(a) & (b)(2), \(f.transferor) recognizes $0 and " +
                "\(f.transferee) takes a pure carryover basis of \(Dollars.format(f.donorBasis)) " +
                "for both gain and loss (overriding § 1015(a))" + saleSuffix(f.transferee, g)
            return BasisOutcome(
                transferorGain: 0, gainBasis: f.donorBasis, lossBasis: f.donorBasis,
                transfereeGainOrLoss: g, summaryText: txt
            )
        case .partGiftPartSale(let paid):
            return solvePartGiftSale(f, pricePaid: paid)
        case .charitableBargainSale(let paid, let itemizes, let agi, let isCorp):
            return solveCharitableBargain(
                f, pricePaid: paid, itemizes: itemizes,
                agi: agi, isCorp: isCorp, regime: regime
            )
        }
    }

    static func dualDisposition(sale: Cents?, gainBasis: Cents, lossBasis: Cents) -> Cents? {
        guard let sp = sale else { return nil }
        if sp > gainBasis { return sp - gainBasis }
        if sp < lossBasis { return sp - lossBasis }
        return 0
    }

    static func saleSuffix(_ name: String, _ gainOrLoss: Cents?) -> String {
        guard let gl = gainOrLoss else { return "." }
        if gl == 0 { return ", recognizing $0 gain or loss on the later sale." }
        let kind = gl > 0 ? "gain" : "loss"
        return ", recognizing \(Dollars.format(gl)) (\(kind)) on the later sale."
    }

    private static func codeLabel(for kind: BasisTransferKind) -> String {
        switch kind {
        case .pureGift: return "IRC § 1015(a), (d)(6)"
        case .bequest: return "IRC §§ 1014(a), 1223(9)"
        case .spousal1041: return "IRC § 1041(a), (b)(2)"
        case .partGiftPartSale: return "Treas. Reg. §§ 1.1001-1(e), 1.1015-4(a)"
        case .charitableBargainSale: return "IRC §§ 1011(b), 170(b)(1)(I), 170(p)"
        }
    }
}
