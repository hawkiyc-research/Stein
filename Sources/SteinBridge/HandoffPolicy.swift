import CryptoKit
import Foundation
import Security
import SteinCore

/// The peer's component version is independent of the wire format. Check the
/// current format in both signed bundles before launching or quitting a peer.
enum HandoffPolicy {
    static let version = 1

    static func accepts(pin: String, fingerprint: String, metadata: [String:Any]) -> Bool {
        guard pin.utf8.count == 64, pin == fingerprint, metadata["SteinSignerSHA256"] as? String == pin,
              let protocols = metadata["SteinHandoffProtocols"] as? [NSNumber],
              protocols.allSatisfy({ CFNumberGetTypeID() == CFGetTypeID($0) && $0.intValue > 0 &&
                  $0.doubleValue == Double($0.intValue) }) else { return false }
        return protocols.contains(NSNumber(value:version))
    }

    static func accepts(_ app: ClosedApp, pin: String) -> Bool {
        var code: SecStaticCode?
        var info: CFDictionary?
        let url = URL(fileURLWithPath:app.path)
        // Bind the signing certificate and sealed Info.plist to the exact
        // CodeDirectory that passed strict validation and receipt checks.
        guard SecStaticCodeCreateWithPath(url as CFURL,[],&code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code,SecCSFlags(rawValue:kSecCSSigningInformation),&info) == errSecSuccess,
              let values = info as? [String:Any], values[kSecCodeInfoUnique as String] as? Data == app.hash,
              let metadata = values[kSecCodeInfoPList as String] as? [String:Any],
              let certificates = values[kSecCodeInfoCertificates as String] as? [SecCertificate],
              let leaf = certificates.first else { return false }
        let digest = SHA256.hash(data:SecCertificateCopyData(leaf) as Data)
        return accepts(pin:pin,fingerprint:digest.map { String(format:"%02x",$0) }.joined(),metadata:metadata)
    }
}
