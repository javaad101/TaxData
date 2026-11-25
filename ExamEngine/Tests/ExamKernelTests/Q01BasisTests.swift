import Testing
@testable import ExamKernel

@Suite("Question 1A — Gift, Bequest & Spousal Basis (§§ 1014, 1015, 1041)")
struct Q01GiftAndSpousalTests {
    @Test("§ 1015(a) Underwater Gift: Loss, Gain, and No-Man's-Land")
    func underwaterGiftBranches() {
        let base = { (sp: Cents) in
            BasisFactPattern(
                transferor: "Alice", transferee: "Bob",
                donorBasis: Dollars.from(50_000), fmvAtTransfer: Dollars.from(30_000),
                kind: .pureGift(giftTaxPaid: 0), laterSalePrice: sp
            )
        }
        #expect(BasisSolver.solve(base(Dollars.from(20_000)), regime: .enactedOBBBA).transfereeGainOrLoss == Dollars.from(-10_000))
        #expect(BasisSolver.solve(base(Dollars.from(40_000)), regime: .enactedOBBBA).transfereeGainOrLoss == 0)
        #expect(BasisSolver.solve(base(Dollars.from(65_000)), regime: .enactedOBBBA).transfereeGainOrLoss == Dollars.from(15_000))
    }

    @Test("§ 1015(d)(6) Gift Tax Add-On Limited to Net Appreciation")
    func giftTaxAddOn() {
        let f = BasisFactPattern(
            transferor: "Tamara", transferee: "Damian",
            donorBasis: Dollars.from(40_000), fmvAtTransfer: Dollars.from(100_000),
            kind: .pureGift(giftTaxPaid: Dollars.from(20_000)),
            laterSalePrice: Dollars.from(110_000)
        )
        let res = BasisSolver.solve(f, regime: .enactedOBBBA)
        #expect(res.gainBasis == Dollars.from(52_000))
        #expect(res.transfereeGainOrLoss == Dollars.from(58_000))
    }

    @Test("§ 1041(b)(2) Spousal Built-In Loss Overrides § 1015(a)")
    func spousalOverridesDualBasis() {
        let f = BasisFactPattern(
            transferor: "Alice", transferee: "Bob",
            donorBasis: Dollars.from(80_000), fmvAtTransfer: Dollars.from(50_000),
            kind: .spousal1041, laterSalePrice: Dollars.from(45_000)
        )
        #expect(BasisSolver.solve(f, regime: .enactedOBBBA).transfereeGainOrLoss == Dollars.from(-35_000))
    }
}
