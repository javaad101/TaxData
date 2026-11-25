import Foundation

public enum BasisSynthesizer {
    private static let names = ["Alice", "Bob", "Clara", "Damian", "Elena", "Tamara", "Marcus"]

    public static func sampleFactPattern(seed: Int) -> (prompt: String, facts: BasisFactPattern) {
        let n1 = names[seed % names.count]
        let n2 = names[(seed + 3) % names.count]
        let ab = Dollars.from(20_000 + (seed % 7) * 10_000)
        switch seed % 5 {
        case 0:
            let fmv = max(Dollars.from(15_000), ab - Dollars.from(15_000))
            let sp = max(Dollars.from(5_000), fmv + Dollars.from((seed % 3 - 1) * 8_000))
            let f = BasisFactPattern(transferor: n1, transferee: n2, donorBasis: ab, fmvAtTransfer: fmv, kind: .pureGift(giftTaxPaid: 0), laterSalePrice: sp)
            return ("\(n1) owns property (AB \(Dollars.format(ab)), FMV \(Dollars.format(fmv))) and gifts it to \(n2), who later sells it for \(Dollars.format(sp)).", f)
        case 1:
            let fmv = ab + Dollars.from(40_000), paid = ab - Dollars.from(10_000), agi = Dollars.from(12_000_000)
            let f = BasisFactPattern(transferor: n1, transferee: "Charity", donorBasis: ab, fmvAtTransfer: fmv, kind: .charitableBargainSale(pricePaid: paid, donorItemizes: true, donorAGI: agi, isCorporateDonor: false))
            return ("In 2026, \(n1) (itemizer, AGI \(Dollars.format(agi))) sells property (AB \(Dollars.format(ab)), FMV \(Dollars.format(fmv))) to a § 501(c)(3) charity for \(Dollars.format(paid)).", f)
        case 2:
            let fmv = ab - Dollars.from(12_000), sp = fmv - Dollars.from(5_000)
            let f = BasisFactPattern(transferor: n1, transferee: n2, donorBasis: ab, fmvAtTransfer: fmv, kind: .spousal1041, laterSalePrice: sp)
            return ("Incident to divorce, \(n1) transfers property (AB \(Dollars.format(ab)), FMV \(Dollars.format(fmv))) to \(n2), who later sells it for \(Dollars.format(sp)).", f)
        case 3:
            let fmv = ab - Dollars.from(10_000), paid = fmv - Dollars.from(10_000), sp = fmv - Dollars.from(4_000)
            let f = BasisFactPattern(transferor: n1, transferee: n2, donorBasis: ab, fmvAtTransfer: fmv, kind: .partGiftPartSale(pricePaid: paid), laterSalePrice: sp)
            return ("\(n1) sells property (AB \(Dollars.format(ab)), FMV \(Dollars.format(fmv))) to sibling \(n2) for \(Dollars.format(paid)). \(n2) later sells it for \(Dollars.format(sp)).", f)
        default:
            let fmv = ab + Dollars.from(30_000), sp = fmv + Dollars.from(10_000)
            let f = BasisFactPattern(transferor: n1, transferee: n2, donorBasis: ab, fmvAtTransfer: fmv, kind: .bequest, laterSalePrice: sp)
            return ("\(n1) (AB \(Dollars.format(ab))) dies when Greenacre is worth \(Dollars.format(fmv)), leaving it to \(n2), who sells it 3 months later for \(Dollars.format(sp)).", f)
        }
    }

    public static func makeTrainingLine(seed: Int) throws -> String {
        let (prompt, facts) = sampleFactPattern(seed: seed)
        let dual = BasisSolver.solveDual(facts)
        let ex = MLXChatExample(messages: [
            .init(role: "system", content: "Offline U.S. federal tax exam solver emitting pre-OBBBA slide rules and enacted Title 26 (Pub. L. 119-21)."),
            .init(role: "user", content: prompt),
            .init(role: "assistant", content: dual.renderExam4Prose())
        ])
        return String(data: try JSONEncoder().encode(ex), encoding: .utf8)!
    }
}
