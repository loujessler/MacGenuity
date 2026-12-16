import CryptoKit
import Foundation

// Only the previous public key is needed. No access to the signing key or Keychain.
let args = CommandLine.arguments
guard args.count == 7, let bytes = Data(base64Encoded: args[1]),
      let length = Int(args[3]), length > 0,
      let feedSignature = Data(base64Encoded: args[4]),
      let imageSignature = Data(base64Encoded: args[6]) else { exit(2) }

let key = try Curve25519.Signing.PublicKey(rawRepresentation: bytes)
let feed = try Data(contentsOf: URL(fileURLWithPath: args[2]))
let image = try Data(contentsOf: URL(fileURLWithPath: args[5]), options: .mappedIfSafe)
guard length < feed.count, key.isValidSignature(feedSignature, for: feed.prefix(length)),
      key.isValidSignature(imageSignature, for: image) else {
    FileHandle.standardError.write(Data("Update signature rejected by the previous public key.\n".utf8))
    exit(1)
}
