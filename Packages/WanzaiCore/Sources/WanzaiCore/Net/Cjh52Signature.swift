import Foundation
import CryptoKit

/// CJH52 request signing (`X-BD` / `X-XW` / `X-QW`), aligned with the public SPA bundle.
public enum Cjh52Signature: Sendable {
    public struct Headers: Equatable, Sendable {
        public let xBd: String
        public let xXw: String
        public let xQw: String

        public var asDictionary: [String: String] {
            ["X-BD": xBd, "X-XW": xXw, "X-QW": xQw]
        }

        public init(xBd: String, xXw: String, xQw: String) {
            self.xBd = xBd
            self.xXw = xXw
            self.xQw = xQw
        }
    }

    private static let salt = "$4holys**t"
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")
    private static let nonceLength = 16
    private static let nonceSliceFrom = 3
    private static let nonceSliceTo = 11

    public static func sign(
        path: String,
        bodyJSON: String?,
        appCode: String,
        timestampMillis: Int64,
        nonce: String
    ) -> Headers {
        let body = (bodyJSON?.isEmpty == false ? bodyJSON : nil) ?? "{}"
        let bodyMd5 = md5Hex(body)
        let chars = Array(nonce)
        let slice: String
        if chars.count >= nonceSliceTo {
            slice = String(chars[nonceSliceFrom..<nonceSliceTo])
        } else if chars.count > nonceSliceFrom {
            slice = String(chars[nonceSliceFrom...])
        } else {
            slice = ""
        }
        let qw = md5Hex(salt + appCode + bodyMd5 + slice + String(timestampMillis) + path)
        return Headers(xBd: nonce, xXw: String(timestampMillis), xQw: qw)
    }

    public static func randomNonce() -> String {
        String((0..<nonceLength).map { _ in alphabet[Int.random(in: 0..<alphabet.count)] })
    }

    public static func md5Hex(_ input: String) -> String {
        Insecure.MD5.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
