import Foundation
import ImageIO
import CoreImage

/// Reads a single user-provided image. Only the validated pairing object may
/// leave this function, never image bytes, paths, metadata or arbitrary URLs.
enum PairingImage {
    enum Failure: Error, Equatable {
        case unreadable, missing, multiple, invalid

        var message: String {
            switch self {
            case .unreadable: return tr("无法读取图片，请重新选取截图。")
            case .missing: return tr("未识别到二维码，请选择清晰的截图。")
            case .multiple: return tr("图片有多个二维码，请只保留 Mac 的配对码。")
            case .invalid: return tr("不是有效的配对码，请从自己的 Mac 重新获取。")
            }
        }
    }

    static func read(_ file: URL) -> Result<Pairing, Failure> {
        guard file.isFileURL, let source = CGImageSourceCreateWithURL(file as CFURL, nil) else {
            return .failure(.unreadable)
        }
        return read(source)
    }

    static func read(_ source: CGImageSource) -> Result<Pairing, Failure> {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3600
        ]
        guard CGImageSourceGetCount(source) == 1,
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return .failure(.unreadable) }
        let context = CIContext(options: [.useSoftwareRenderer: true])
        guard let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: context,
                                        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        else { return .failure(.unreadable) }
        let features = detector.features(in: CIImage(cgImage: image))
        return parse(features.map { ($0 as? CIQRCodeFeature)?.messageString })
    }

    static func parse(_ codes: [String?]) -> Result<Pairing, Failure> {
        guard !codes.isEmpty else { return .failure(.missing) }
        guard codes.count == 1 else { return .failure(.multiple) }
        guard let code = codes[0], let pair = Pairing(code), let token = pair.secret,
              pair.origin.hasPrefix("https://"), pair.name.utf8.count <= 253,
              pair.name.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0)
                  || (97...122).contains($0) || $0 == 45 || $0 == 46 }),
              pair.name.split(separator: ".", omittingEmptySubsequences: false).allSatisfy({
                  !$0.isEmpty && $0.count <= 63 && $0.first != "-" && $0.last != "-"
              }), pair.origin == "https://\(pair.name):\(pair.request.url?.port ?? 0)"
        else { return .failure(.invalid) }
        let suffix = pair.pin.map { "." + $0.sha256 } ?? ""
        guard code == pair.origin + "/#" + token + suffix else { return .failure(.invalid) }
        return .success(pair)
    }
}
