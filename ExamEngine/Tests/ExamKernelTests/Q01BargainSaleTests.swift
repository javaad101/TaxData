import Testing
@testable import ExamKernel

@Suite("Question 1B — Part-Gift/Part-Sale & § 1011(b) OBBBA Divergence")
struct Q01BargainSaleTests {
    @Test("Treas. Reg. § 1.1015-4(a) Part-Gift/Part-Sale Dual-Basis Cap")
    func partGiftPartSaleUnderwater() {
        let f = BasisFactPattern(
            transferor: "Alice", transferee: "Bob",
            donorBasis: Dollars.from(60_000), fmvAtTransfer: Dollars.from(45_000),
            kind: .partGiftPartSale(pricePaid: Dollars.from(30_000)),
            laterSalePrice: Dollars.from(40_000)
        )
        let res = BasisSolver.solve(f, regime: .enactedOBBBA)
        #expect(res.transferorGain == 0)
        #expect(res.gainBasis == Dollars.from(60_000))
        #expect(res.lossBasis == Dollars.from(45_000))
        #expect(res.transfereeGainOrLoss == Dollars.from(-5_000))
    }

    @Test("§ 1011(b) Diverges Under OBBBA 0.5% AGI Floor & § 170(p) Cash-Only Rule")
    func charitableBargainOBBBAFloorAndCashOnly() {
        let highAGI = BasisFactPattern(
            transferor: "Clara", transferee: "Charity",
            donorBasis: Dollars.from(40_000), fmvAtTransfer: Dollars.from(100_000),
            kind: .charitableBargainSale(
                pricePaid: Dollars.from(80_000), donorItemizes: true,
                donorAGI: Dollars.from(5_000_000), isCorporateDonor: false
            )
        )
        let dualFloor = BasisSolver.solveDual(highAGI)
        #expect(dualFloor.diverges == true)
        #expect(dualFloor.slideOutcome.transferorGain == Dollars.from(48_000))
        #expect(dualFloor.obbbaOutcome.transferorGain == Dollars.from(40_000))
        #expect(dualFloor.renderExam4Prose().contains("If it is assumed that the world is as set forth in the slides"))

        let nonItemizer = BasisFactPattern(
            transferor: "Bob", transferee: "Charity",
            donorBasis: Dollars.from(40_000), fmvAtTransfer: Dollars.from(100_000),
            kind: .charitableBargainSale(
                pricePaid: Dollars.from(30_000), donorItemizes: false,
                donorAGI: Dollars.from(90_000), isCorporateDonor: false
            )
        )
        let dualCashOnly = BasisSolver.solveDual(nonItemizer)
        #expect(dualCashOnly.diverges == true)
        #expect(dualCashOnly.slideOutcome.transferorGain == Dollars.from(18_000))
        #expect(dualCashOnly.obbbaOutcome.transferorGain == 0)
    }
}
