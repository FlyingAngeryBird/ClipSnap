import AppKit
import ScreenCaptureKit

@MainActor
final class CaptureService: CaptureServiceProtocol {
    private let permissions: PermissionServiceProtocol

    init(permissions: PermissionServiceProtocol) {
        self.permissions = permissions
    }

    func captureActiveScreen() async throws -> ScreenCaptureSnapshot {
        guard let screen = NSScreen.screenAtMouseLocation(),
              let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        else { throw CaptureError.noActiveDisplay }

        let displayID = screenNumber.uint32Value
        let frame = screen.frame
        do {
            // Call ScreenCaptureKit directly instead of pre-blocking on legacy CGPreflightScreenCaptureAccess,
            // which can report stale false negatives on macOS 15/26 and prevents the native SCK prompt.
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
                throw CaptureError.noActiveDisplay
            }
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let configuration = SCStreamConfiguration()
            let size = filter.contentRect.size
            let scale = CGFloat(filter.pointPixelScale)
            configuration.width = Int((size.width * scale).rounded())
            configuration.height = Int((size.height * scale).rounded())
            configuration.showsCursor = false
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
            return ScreenCaptureSnapshot(
                image: NSImage(cgImage: image, size: frame.size),
                screenFrame: frame,
                scaleFactor: CGFloat(image.width) / frame.width
            )
        } catch let error as CaptureError {
            throw error
        } catch {
            let nsError = error as NSError
            let streamError = error as? SCStreamError
            let isDenied = permissions.screenRecordingStatus() != .granted
                || streamError?.code == .userDeclined
                || streamError?.code == .missingEntitlements
                || (nsError.domain == SCStreamErrorDomain && (nsError.code == -3801 || nsError.code == -3802))
            if isDenied {
                throw CaptureError.permissionDenied
            }
            throw CaptureError.captureFailed(error.localizedDescription)
        }
    }
}
