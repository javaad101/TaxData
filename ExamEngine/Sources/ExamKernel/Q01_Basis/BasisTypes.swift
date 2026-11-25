import Foundation

public enum BasisTransferKind: Equatable, Codable, Sendable {
    case pureGift(giftTaxPaid: Cents)
    case bequest
    case spousal1041
    case partGiftPartSale(pricePaid: Cents)
    case charitableBargainSale(
        pricePaid: Cents,
        donorItemizes: Bool,
        donorAGI: Cents,
        isCorporateDonor: Bool
    )
}

public struct BasisFactPattern: Equatable, Codable, Sendable {
    public let transferor: String
    public let transferee: String
    public let donorBasis: Cents
    public let fmvAtTransfer: Cents
    public let kind: BasisTransferKind
    public let laterSalePrice: Cents?

    public init(
        transferor: String,
        transferee: String,
        donorBasis: Cents,
        fmvAtTransfer: Cents,
        kind: BasisTransferKind,
        laterSalePrice: Cents? = nil
    ) {
        self.transferor = transferor
        self.transferee = transferee
        self.donorBasis = donorBasis
        self.fmvAtTransfer = fmvAtTransfer
        self.kind = kind
        self.laterSalePrice = laterSalePrice
    }
}

public struct BasisOutcome: ExamExplainable {
    public let transferorGain: Cents
    public let gainBasis: Cents
    public let lossBasis: Cents
    public let transfereeGainOrLoss: Cents?
    public let charitableDeductionAllowable: Cents
    public let section1011bApplied: Bool
    public let summaryText: String

    public init(
        transferorGain: Cents,
        gainBasis: Cents,
        lossBasis: Cents,
        transfereeGainOrLoss: Cents?,
        charitableDeductionAllowable: Cents = 0,
        section1011bApplied: Bool = false,
        summaryText: String
    ) {
        self.transferorGain = transferorGain
        self.gainBasis = gainBasis
        self.lossBasis = lossBasis
        self.transfereeGainOrLoss = transfereeGainOrLoss
        self.charitableDeductionAllowable = charitableDeductionAllowable
        self.section1011bApplied = section1011bApplied
        self.summaryText = summaryText
    }
}
