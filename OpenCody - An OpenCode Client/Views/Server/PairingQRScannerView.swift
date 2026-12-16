import AVFoundation
import SwiftUI
import VisionKit

struct PairingQRScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var failed = false
    @State private var cameraReady = false
    let onLink: (String) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if failed || !DataScannerViewController.isSupported {
                    ContentUnavailableView(
                        "Camera Unavailable",
                        systemImage: "camera.fill",
                        description: Text("Allow camera access in Settings or paste a pairing link instead.")
                    )
                } else if cameraReady {
                    Camera(onLink: onLink, onFailure: { failed = true })
                        .overlay(alignment: .bottom) {
                            Text("Point your camera at an OpenCode pairing QR code, then tap it.")
                                .padding(12)
                                .background(.regularMaterial, in: Capsule())
                                .padding()
                                .allowsHitTesting(false)
                        }
                } else {
                    ProgressView()
                }
            }
            .task {
                guard DataScannerViewController.isSupported else { return }
                let granted = if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
                    await AVCaptureDevice.requestAccess(for: .video)
                } else {
                    AVCaptureDevice.authorizationStatus(for: .video) == .authorized
                }
                guard !Task.isCancelled else { return }
                cameraReady = granted && DataScannerViewController.isAvailable
                failed = !cameraReady
            }
            .navigationTitle("Scan Pairing QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private struct Camera: UIViewControllerRepresentable {
        let onLink: (String) -> Void
        let onFailure: () -> Void

        func makeCoordinator() -> Coordinator { Coordinator(onLink: onLink, onFailure: onFailure) }

        func makeUIViewController(context: Context) -> DataScannerViewController {
            let controller = DataScannerViewController(
                recognizedDataTypes: [.barcode(symbologies: [.qr])],
                recognizesMultipleItems: true,
                isHighlightingEnabled: true
            )
            controller.delegate = context.coordinator
            context.coordinator.start(controller)
            return controller
        }

        func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

        static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
            coordinator.startup?.cancel()
            controller.stopScanning()
        }

        final class Coordinator: NSObject, DataScannerViewControllerDelegate {
            let onLink: (String) -> Void
            let onFailure: () -> Void
            var startup: Task<Void, Never>?
            var accepted = false

            init(onLink: @escaping (String) -> Void, onFailure: @escaping () -> Void) {
                self.onLink = onLink
                self.onFailure = onFailure
            }

            func start(_ scanner: DataScannerViewController) {
                startup = Task { @MainActor [weak self, weak scanner] in
                    guard let self, let scanner else { return }
                    guard !Task.isCancelled else { return }
                    do { try scanner.startScanning() } catch { onFailure() }
                }
            }

            func dataScanner(
                _ dataScanner: DataScannerViewController,
                didTapOn item: RecognizedItem
            ) {
                guard !accepted, case .barcode(let barcode) = item,
                      let text = barcode.payloadStringValue,
                      let link = PairingAPI.parse(text),
                      link.server.user == nil, link.server.password == nil else { return }
                accepted = true
                dataScanner.stopScanning()
                onLink(text)
            }

            func dataScanner(
                _ dataScanner: DataScannerViewController,
                becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
            ) {
                if !accepted { onFailure() }
            }
        }
    }
}
