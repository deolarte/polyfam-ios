import Compression
import Foundation

public enum ZipExtractorError: Error, LocalizedError {
    case invalidArchive
    case unsupportedCompressionMethod(UInt16)
    case decompressionFailed
    case unsafePath(String)

    public var errorDescription: String? {
        switch self {
        case .invalidArchive: return "Invalid or corrupted ZIP archive."
        case .unsupportedCompressionMethod(let method): return "Unsupported ZIP compression method: \(method)."
        case .decompressionFailed: return "Failed to decompress ZIP entry."
        case .unsafePath(let path): return "Unsafe path in ZIP archive: \(path)."
        }
    }
}

/// Lightweight, dependency-free ZIP extractor supporting STORED (0) and DEFLATE (8) entries.
public enum ZipExtractor {
    private static let localFileHeaderSignature: UInt32 = 0x04034B50
    private static let centralDirectorySignature: UInt32 = 0x02014B50
    private static let endOfCentralDirectorySignature: UInt32 = 0x06054B50

    public static func unzip(data: Data, to destinationDirectory: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        guard let eocdOffset = findEndOfCentralDirectory(in: data) else {
            throw ZipExtractorError.invalidArchive
        }

        let centralDirCount = Int(readUInt16(data, offset: eocdOffset + 10))
        var cdOffset = Int(readUInt32(data, offset: eocdOffset + 16))

        for _ in 0..<centralDirCount {
            guard cdOffset + 46 <= data.count,
                  readUInt32(data, offset: cdOffset) == centralDirectorySignature else {
                throw ZipExtractorError.invalidArchive
            }

            let compressionMethod = readUInt16(data, offset: cdOffset + 10)
            let compressedSize = Int(readUInt32(data, offset: cdOffset + 20))
            let uncompressedSize = Int(readUInt32(data, offset: cdOffset + 24))
            let fileNameLength = Int(readUInt16(data, offset: cdOffset + 28))
            let extraLength = Int(readUInt16(data, offset: cdOffset + 30))
            let commentLength = Int(readUInt16(data, offset: cdOffset + 32))
            let localHeaderOffset = Int(readUInt32(data, offset: cdOffset + 42))

            let nameStart = cdOffset + 46
            let nameEnd = nameStart + fileNameLength
            guard nameEnd <= data.count,
                  let relativePath = String(data: data[nameStart..<nameEnd], encoding: .utf8) else {
                throw ZipExtractorError.invalidArchive
            }

            cdOffset = nameEnd + extraLength + commentLength

            if relativePath.contains("..") || relativePath.hasPrefix("/") {
                throw ZipExtractorError.unsafePath(relativePath)
            }

            let targetURL = destinationDirectory.appendingPathComponent(relativePath)
            if relativePath.hasSuffix("/") {
                try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
                continue
            }

            guard localHeaderOffset + 30 <= data.count,
                  readUInt32(data, offset: localHeaderOffset) == localFileHeaderSignature else {
                throw ZipExtractorError.invalidArchive
            }

            let localNameLen = Int(readUInt16(data, offset: localHeaderOffset + 26))
            let localExtraLen = Int(readUInt16(data, offset: localHeaderOffset + 28))
            let payloadStart = localHeaderOffset + 30 + localNameLen + localExtraLen
            let payloadEnd = payloadStart + compressedSize
            guard payloadEnd <= data.count else {
                throw ZipExtractorError.invalidArchive
            }

            let compressedSlice = data[payloadStart..<payloadEnd]
            let outputData: Data
            switch compressionMethod {
            case 0:
                outputData = Data(compressedSlice)
            case 8:
                outputData = try inflateRawDeflate(Data(compressedSlice), expectedSize: uncompressedSize)
            default:
                throw ZipExtractorError.unsupportedCompressionMethod(compressionMethod)
            }

            try fm.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try outputData.write(to: targetURL, options: .atomic)
        }
    }

    private static func findEndOfCentralDirectory(in data: Data) -> Int? {
        guard data.count >= 22 else { return nil }
        let minOffset = max(0, data.count - 65_557)
        var index = data.count - 22
        while index >= minOffset {
            if readUInt32(data, offset: index) == endOfCentralDirectorySignature {
                return index
            }
            index -= 1
        }
        return nil
    }

    private static func inflateRawDeflate(_ compressed: Data, expectedSize: Int) throws -> Data {
        if expectedSize == 0 { return Data() }
        let destinationCapacity = max(expectedSize, 1024)
        var output = Data(count: destinationCapacity)
        let decodedCount: Int = output.withUnsafeMutableBytes { dstBuffer in
            compressed.withUnsafeBytes { srcBuffer in
                guard let dstPtr = dstBuffer.bindMemory(to: UInt8.self).baseAddress,
                      let srcPtr = srcBuffer.bindMemory(to: UInt8.self).baseAddress else {
                    return 0
                }
                return compression_decode_buffer(
                    dstPtr,
                    destinationCapacity,
                    srcPtr,
                    compressed.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }
        guard decodedCount > 0 else {
            throw ZipExtractorError.decompressionFailed
        }
        output.count = decodedCount
        return output
    }

    private static func readUInt16(_ data: Data, offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readUInt32(_ data: Data, offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}
