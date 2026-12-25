import AppKit
import CoreGraphics
import Foundation
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

enum ScreenCaptureError: Error, LocalizedError {
    case permissionRequired
    case noDisplay
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .permissionRequired:
            return "Screen Recording permission needed — allow Starfall in System Settings, then relaunch"
        case .noDisplay:
            return "No display found"
        case .encodingFailed:
            return "Could not encode screenshot"
        }
    }
}

struct Screenshot {
    let jpeg: Data
    let width: Int
    let height: Int
}

/// One-shot screenshot of the display that currently holds the main screen.
/// Uses ScreenCaptureKit's SCScreenshotManager (macOS 14+), downscales so the
/// longest edge is at most `maxEdge` pixels, excludes Starfall's own HUD windows
/// (so the model never sees our pill/orb), and encodes JPEG.
enum ScreenCapture {
    static func captureMainDisplay(maxEdge: CGFloat = 1280) async throws -> Screenshot {
        // Trigger the macOS Screen Recording prompt on first use if needed.
        if !CGPreflightScreenCaptureAccess() {
            _ = CGRequestScreenCaptureAccess()
            throw ScreenCaptureError.permissionRequired
        }

        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)

        // Match the SCDisplay to NSScreen.main when possible; fall back to the first display.
        let mainDisplayID: CGDirectDisplayID? = NSScreen.main
            .flatMap { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value }
        let display = content.displays.first(where: { $0.displayID == mainDisplayID }) ?? content.displays.first

        guard let display else { throw ScreenCaptureError.noDisplay }

        // Exclude our own windows (pill, orb, launcher) from the screenshot.
        let ownBundleID = Bundle.main.bundleIdentifier
        let ownWindows = content.windows.filter { window in
            guard let app = window.owningApplication else { return false }
            if let ownBundleID, app.bundleIdentifier == ownBundleID { return true }
            return app.applicationName == "Starfall"
        }

        let filter = SCContentFilter(display: display, excludingWindows: ownWindows)
        let config = SCStreamConfiguration()
        let pixelW = CGFloat(display.width)
        let pixelH = CGFloat(display.height)
        let scale = min(1.0, maxEdge / max(pixelW, pixelH, 1))
        config.width = max(1, Int(pixelW * scale))
        config.height = max(1, Int(pixelH * scale))
        config.showsCursor = false

        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        let jpeg = try encodeJPEG(image, quality: 0.78)
        return Screenshot(jpeg: jpeg, width: image.width, height: image.height)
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
