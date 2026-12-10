//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Foundation
import ImageIO
import Model

/// What a photo's own metadata says: when and where it was taken (EXIF and GPS).
public enum PhotoMetadata {
    public static func read(from url: URL) -> PhotoFields? {
        CGImageSourceCreateWithURL(url as CFURL, nil).flatMap(read(from:))
    }

    public static func read(from data: Data) -> PhotoFields? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap(read(from:))
    }

    static func read(from source: CGImageSource) -> PhotoFields? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return nil }
        return fields(from: properties)
    }

    static func fields(from properties: [CFString: Any]) -> PhotoFields? {
        var fields = PhotoFields()
        if let gps = properties[kCGImagePropertyGPSDictionary] as? [CFString: Any],
           let latitude = gps[kCGImagePropertyGPSLatitude] as? Double,
           let longitude = gps[kCGImagePropertyGPSLongitude] as? Double {
            let south = (gps[kCGImagePropertyGPSLatitudeRef] as? String)?.uppercased() == "S"
            let west = (gps[kCGImagePropertyGPSLongitudeRef] as? String)?.uppercased() == "W"
            let lat = south ? -latitude : latitude
            let lon = west ? -longitude : longitude
            // 0,0 is what some apps write when they have no location.
            if (-90...90).contains(lat), (-180...180).contains(lon), lat != 0 || lon != 0 {
                fields.latitude = lat
                fields.longitude = lon
            }
        }
        fields.takenAt = takenAt(in: properties)
        return fields == PhotoFields() ? nil : fields
    }

    /// When the picture was taken, by the camera's own clock: the original time, else
    /// when it was digitized (scans), else the file's TIFF time (some editors keep only that).
    static func takenAt(in properties: [CFString: Any]) -> Date? {
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        let candidates: [(String?, String?)] = [
            (exif[kCGImagePropertyExifDateTimeOriginal] as? String, exif[kCGImagePropertyExifOffsetTimeOriginal] as? String),
            (exif[kCGImagePropertyExifDateTimeDigitized] as? String, exif[kCGImagePropertyExifOffsetTimeDigitized] as? String),
            (tiff[kCGImagePropertyTIFFDateTime] as? String, exif[kCGImagePropertyExifOffsetTime] as? String),
        ]
        for case let (text?, offset) in candidates {
            if let date = date(text, offset: offset) { return date }
        }
        return nil
    }

    /// EXIF dates read "2026:10:03 18:42:07", in the camera's local time; the offset
    /// ("+09:00") says which, when the camera wrote it.
    static func date(_ text: String, offset: String?) -> Date? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        // Cameras without a clock write zeros.
        guard !text.hasPrefix("0000") else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        if let offset, !offset.isEmpty {
            formatter.dateFormat = "yyyy:MM:dd HH:mm:ssxxx"
            return formatter.date(from: text + offset)
        }
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        formatter.timeZone = .current
        return formatter.date(from: text)
    }
}

#if canImport(PDFKit)
import PDFKit

/// A PDF's own details: its document info and its XMP packet (`PDFDetails`).
public enum PDFMetadata {
    public static func read(from url: URL) -> ArticleFields? {
        details(from: url).article
    }

    public static func read(from data: Data) -> ArticleFields? {
        details(from: data).article
    }

    public static func details(from url: URL) -> PDFDetails {
        PDFDocument(url: url).map(details(from:)) ?? PDFDetails()
    }

    public static func details(from data: Data) -> PDFDetails {
        PDFDocument(data: data).map(details(from:)) ?? PDFDetails()
    }

    static func details(from document: PDFDocument) -> PDFDetails {
        let attributes = document.documentAttributes ?? [:]
        func text(_ key: PDFDocumentAttribute) -> String? {
            (attributes[key] as? String).flatMap(PDFDetails.cleaned)
        }
        var info = PDFDetails.Info(
            title: text(.titleAttribute), author: text(.authorAttribute), subject: text(.subjectAttribute),
            creationDate: attributes[PDFDocumentAttribute.creationDateAttribute] as? Date
        )
        if let keywords = attributes[PDFDocumentAttribute.keywordsAttribute] as? [String] {
            info.keywords = keywords
        } else if let keywords = attributes[PDFDocumentAttribute.keywordsAttribute] as? String {
            info.keywords = [keywords]
        }
        return PDFDetails.combining(info: info, xmp: xmpData(of: document).flatMap(PDFXMP.fields(fromXML:)))
    }

    /// The catalog's `/Metadata` stream, decoded, when it's of a size a packet is.
    static func xmpData(of document: PDFDocument) -> Data? {
        guard let catalog = document.documentRef?.catalog else { return nil }
        var stream: CGPDFStreamRef?
        guard CGPDFDictionaryGetStream(catalog, "Metadata", &stream), let stream else { return nil }
        var length: CGPDFInteger = 0
        if let dictionary = CGPDFStreamGetDictionary(stream), CGPDFDictionaryGetInteger(dictionary, "Length", &length),
           length > PDFXMP.maxBytes {
            return nil
        }
        var format = CGPDFDataFormat.raw
        guard let data = CGPDFStreamCopyData(stream, &format) as Data?, format == .raw, data.count <= PDFXMP.maxBytes else {
            return nil
        }
        return data
    }
}
#endif

/// Names a place from coordinates ("Shibuya, Tokyo").
public protocol PlaceNaming: Sendable {
    func name(latitude: Double, longitude: Double) async -> String?
}

#if canImport(MapKit)
import MapKit

/// Apple Maps reverse geocoding. Only coordinates are sent, only for photos that
/// carry them, and only once per photo.
public struct MapKitPlaceNamer: PlaceNaming {
    static let timeLimit: TimeInterval = 10

    public init() {}

    public func name(latitude: Double, longitude: Double) async -> String? {
        try? await withTimeLimit(Self.timeLimit) {
            let location = CLLocation(latitude: latitude, longitude: longitude)
            guard let request = MKReverseGeocodingRequest(location: location),
                  let item = try await request.mapItems.first
            else { return nil }
            return item.address?.shortAddress ?? item.name
        }
    }
}
#endif
