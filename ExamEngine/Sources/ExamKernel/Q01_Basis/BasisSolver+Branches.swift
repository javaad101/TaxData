import Foundation

extension BasisSolver {
    static func solvePureGift(_ f: BasisFactPattern, giftTaxPaid: Cents) -> BasisOutcome {
        let netApprec = max(0, f.fmvAtTransfer - f.donorBasis)
        let taxAddOn: Cents
        if netApprec > 0 && giftTaxPaid > 0 && f.fmvAtTransfer > 0 {
            let raw = Int64((Double(giftTaxPaid) * Double(netApprec) / Double(f.fmvAtTransfer)).rounded())
            taxAddOn = min(raw, f.fmvAtTransfer - f.donorBasis)
        } else {
            taxAddOn = 0
        }
        let gainB = f.donorBasis + taxAddOn
        let lossB = f.donorBasis > f.fmvAtTransfer ? f.fmvAtTransfer : gainB
        let gl = dualDisposition(sale: f.laterSalePrice, gainBasis: gainB, lossBasis: lossB)
        let txt = "\(f.transferor) recognizes $0 on the gift; under IRC § 1015(a)" +
            (taxAddOn > 0 ? " & (d)(6) (+\(Dollars.format(taxAddOn)) gift-tax add-on)" : "") +
            ", \(f.transferee)'s gain basis is \(Dollars.format(gainB)) and loss basis is " +
            "\(Dollars.format(lossB))" + saleSuffix(f.transferee, gl)
        return BasisOutcome(
            transferorGain: 0, gainBasis: gainB, lossBasis: lossB,
            transfereeGainOrLoss: gl, summaryText: txt
        )
    }

    static func solvePartGiftSale(_ f: BasisFactPattern, pricePaid: Cents) -> BasisOutcome {
        let sellerGain = max(0, pricePaid - f.donorBasis)
        let gainB = max(pricePaid, f.donorBasis)
        let lossB = min(gainB, f.fmvAtTransfer)
        let gl = dualDisposition(sale: f.laterSalePrice, gainBasis: gainB, lossBasis: lossB)
        let txt = "Under Treas. Reg. §§ 1.1001-1(e) & 1.1015-4(a), \(f.transferor) recovers " +
            "100% of basis first and recognizes \(Dollars.format(sellerGain)) ($0 loss allowed); " +
            "\(f.transferee) takes \(Dollars.format(gainB)) gain basis and " +
            "\(Dollars.format(lossB)) loss basis" + saleSuffix(f.transferee, gl)
        return BasisOutcome(
            transferorGain: sellerGain, gainBasis: gainB, lossBasis: lossB,
            transfereeGainOrLoss: gl, summaryText: txt
        )
    }
}
