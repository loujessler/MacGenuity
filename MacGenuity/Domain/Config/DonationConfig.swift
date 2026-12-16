import Foundation

struct DonationConfig: Decodable {
    let usdt_trc20: String
    let usdt_polygon: String
    let btc: String

    /// Inert placeholder shown when `donations.json` is missing or
    /// malformed. The About pane handles empty strings gracefully —
    /// crashing the app over a side-feature is never the right call.
    static let empty = DonationConfig(usdt_trc20: "", usdt_polygon: "", btc: "")
}

enum DonationNetwork {
    case polygon, tron, bitcoin

    func explorer(for address: String) -> URL? {
        let base: String
        let pattern: String
        switch self {
        case .polygon:
            base = "https://polygonscan.com/address/"
            pattern = #"^0x[0-9A-Fa-f]{40}\z"#
        case .tron:
            base = "https://tronscan.org/#/address/"
            pattern = #"^T[1-9A-HJ-NP-Za-km-z]{33}\z"#
        case .bitcoin:
            base = "https://www.blockchain.com/btc/address/"
            pattern = #"^(bc1|[13])[a-zA-Z0-9]{20,87}\z"#
        }
        guard address.range(of: pattern, options: .regularExpression) != nil else { return nil }
        return URL(string: base + address)
    }
}
