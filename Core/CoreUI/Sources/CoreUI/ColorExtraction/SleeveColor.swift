//
//  SleeveColor.swift
//  CoreUI
//
//  The one colour an album's page takes from its artwork: the most colourful of the four
//  quadrants' averages (one `CIAreaAverage` pass each), darkened until white text reads on it.
//

import CoreImage
import SwiftUI

public enum SleeveColor {
    typealias RGB = (r: Double, g: Double, b: Double)

    /// The brightest a sleeve may be. White reads on it at 7:1, which leaves supporting
    /// text (`Color.onSleeveSecondary`) at 4.5:1 or more.
    nonisolated static let maxLuminance = 0.1

    /// The colour of the artwork at `url`, or nil if it can't be fetched or decoded.
    /// The cover on screen has usually put the image in the URL cache already.
    public nonisolated static func extract(from url: URL) async -> Color? {
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return extract(fromImageData: data)
    }

    nonisolated static func extract(fromImageData data: Data) -> Color? {
        guard let image = CIImage(data: data), image.extent.width > 1, image.extent.height > 1 else { return nil }
        let half = CGSize(width: image.extent.width / 2, height: image.extent.height / 2)
        let context = CIContext(options: [.workingColorSpace: NSNull()])
        let averages = [(0, 0), (1, 0), (0, 1), (1, 1)].compactMap { column, row -> RGB? in
            let quadrant = CGRect(origin: CGPoint(x: image.extent.minX + half.width * CGFloat(column),
                                                  y: image.extent.minY + half.height * CGFloat(row)), size: half)
            let filter = CIFilter(name: "CIAreaAverage", parameters: [kCIInputImageKey: image,
                                                                      kCIInputExtentKey: CIVector(cgRect: quadrant)])
            guard let output = filter?.outputImage else { return nil }
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                           format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            return (Double(pixel[0]) / 255, Double(pixel[1]) / 255, Double(pixel[2]) / 255)
        }
        guard let sleeve = averages.max(by: { chroma($0) < chroma($1) }).map(darkened) else { return nil }
        return Color(.sRGB, red: sleeve.r, green: sleeve.g, blue: sleeve.b)
    }

    /// How far a colour is from grey. Unlike saturation it doesn't mistake near-black for a colour.
    nonisolated static func chroma(_ rgb: RGB) -> Double {
        max(rgb.r, rgb.g, rgb.b) - min(rgb.r, rgb.g, rgb.b)
    }

    /// The same hue, no brighter than `maxLuminance`; a darker colour stays as it is.
    nonisolated static func darkened(_ rgb: RGB) -> RGB {
        let (r, g, b) = (linear(rgb.r), linear(rgb.g), linear(rgb.b))
        let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
        guard luminance > maxLuminance else { return rgb }
        let scale = maxLuminance / luminance
        return (encoded(r * scale), encoded(g * scale), encoded(b * scale))
    }

    private nonisolated static func linear(_ channel: Double) -> Double {
        channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }

    private nonisolated static func encoded(_ channel: Double) -> Double {
        channel <= 0.0031308 ? channel * 12.92 : 1.055 * pow(channel, 1 / 2.4) - 0.055
    }
}
