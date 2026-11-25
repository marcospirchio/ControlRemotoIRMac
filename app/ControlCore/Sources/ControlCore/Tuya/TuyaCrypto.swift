import CommonCrypto
import Foundation

public enum TuyaCryptoError: Error, LocalizedError {
    case invalidKeyLength(Int)
    case cryptorFailed(Int32)

    public var errorDescription: String? {
        switch self {
        case .invalidKeyLength(let length): "La local key debe tener 16 caracteres (tiene \(length))."
        case .cryptorFailed(let status): "Falló el cifrado AES (código \(status))."
        }
    }
}

/// AES-128-ECB con padding PKCS7, como usa el protocolo Tuya 3.3.
enum TuyaCrypto {
    static func encrypt(_ data: Data, key: Data) throws -> Data {
        try crypt(data, key: key, operation: CCOperation(kCCEncrypt))
    }

    static func decrypt(_ data: Data, key: Data) throws -> Data {
        try crypt(data, key: key, operation: CCOperation(kCCDecrypt))
    }

    private static func crypt(_ data: Data, key: Data, operation: CCOperation) throws -> Data {
        guard key.count == kCCKeySizeAES128 else { throw TuyaCryptoError.invalidKeyLength(key.count) }

        var output = Data(count: data.count + kCCBlockSizeAES128)
        var outputLength = 0
        let outputCapacity = output.count
        let status = output.withUnsafeMutableBytes { outputBytes in
            data.withUnsafeBytes { dataBytes in
                key.withUnsafeBytes { keyBytes in
                    CCCrypt(
                        operation, CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
                        keyBytes.baseAddress, key.count, nil,
                        dataBytes.baseAddress, data.count,
                        outputBytes.baseAddress, outputCapacity, &outputLength
                    )
                }
            }
        }
        guard status == kCCSuccess else { throw TuyaCryptoError.cryptorFailed(status) }
        return output.prefix(outputLength)
    }
}
