import Foundation

final class DonationService: Sendable {
    static let shared = DonationService()

    let config: DonationConfig

    private init() {
        guard let url = Bundle.main.url(forResource: "donations", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else {
            FileLogger.shared.warning(.app, "donations.json not found in bundle — using empty donation config")
            self.config = .empty
            return
        }
        do {
            self.config = try JSONDecoder().decode(DonationConfig.self, from: data)
        } catch {
            FileLogger.shared.warning(.app,
                "donations.json failed to decode (\(error.localizedDescription)) — using empty donation config")
            self.config = .empty
        }
    }
}
