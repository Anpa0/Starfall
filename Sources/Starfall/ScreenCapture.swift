import AppKit
import CoreGraphics
import Foundation
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

enum ScreenCaptureError: Error, LocalizedError {
    case noDisplay
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .noDisplay: return "No display found"
        case .encodingFailed: return "Could not encode screenshot"
        }
    }
}

/// One-shot screenshot of the display that currently holds the main screen.
/// Uses ScreenCaptureKit's SCScreenshotManager (macOS 14+), downscales so the
/// longest edge is at most `maxEdge` pixels, and encodes JPEG.
enum ScreenCapture {
    static func captureMainDisplayJPEG(maxEdge: CGFloat = 1280) async throws -> Data {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)

        // Match the SCDisplay to NSScreen.main when possible; fall back to the first display.
        let mainDisplayID: CGDirectDisplayID? = NSScreen.main
            .flatMap { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value }
        let display = content.displays.first(where: { $0.displayID == mainDisplayID }) ?? content.displays.first

        guard let display else { throw ScreenCaptureError.noDisplay }

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        let pixelW = CGFloat(display.width)
        let pixelH = CGFloat(display.height)
        let scale = min(1.0, maxEdge / max(pixelW, pixelH, 1))
        config.width = max(1, Int(pixelW * scale))
        config.height = max(1, Int(pixelH * scale))
        config.showsCursor = false

        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        return try encodeJPEG(image, quality: 0.78)
    }

    private static func encodeJPEG(_ image: CGImage, quality: Double) throws -> Data {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            data,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            throw ScreenCaptureError.encodingFailed
        }
        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: quality
        ]
        CGImageDestinationAddImage(dest, image, options as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {
            throw ScreenCaptureError.encodingFailed
        }
        return data as Data
    }
}
