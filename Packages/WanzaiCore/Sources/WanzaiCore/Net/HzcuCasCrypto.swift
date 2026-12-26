import Foundation
import CommonCrypto

public enum CasCryptoError: Error, Equatable, Sendable {
    case emptyPassword
    case encryptionFailed(Int32)
}

/// Campus CAS AES-128-ECB with PKCS#7 padding and Base64 output.
public enum HzcuCasCrypto: Sendable {
    private static let key = Array("c6dda3852e2d4be2".utf8)
    public static let knownAnswerPlain = "Passw0rd!"
    public static let knownAnswerCipher = "NDujZ9CcEZlFoAr42lwuAA=="
    public static func encryptPassword(_ plainPassword: String) throws -> String {
        guard !plainPassword.isEmpty else { throw CasCryptoError.emptyPassword }
        let input = Array(plainPassword.utf8)
        let capacity = input.count + kCCBlockSizeAES128
        var output = [UInt8](repeating: 0, count: capacity)
        var length = 0
        let status = input.withUnsafeBytes { inputBuffer in
            key.withUnsafeBytes { keyBuffer in
                output.withUnsafeMutableBytes { outputBuffer in
                    CCCrypt(
                        CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
                        keyBuffer.baseAddress, kCCKeySizeAES128, nil,
                        inputBuffer.baseAddress, input.count,
                        outputBuffer.baseAddress, capacity, &length
                    )
                }
            }
        }
        guard status == kCCSuccess else { throw CasCryptoError.encryptionFailed(status) }
        return Data(output.prefix(length)).base64EncodedString()
    }
    public static func utf8Length(_ plainPassword: String) -> Int { plainPassword.utf8.count }
}
public typealias HzcuCasCryptoError = CasCryptoError
