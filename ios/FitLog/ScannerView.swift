import SwiftUI
import UIKit
import AVFoundation
import Vision
import VisionKit

/// Barcode scannen met de camera (VisionKit, iPhone XS en nieuwer) of handmatig intypen.
struct ScannerView: View {
    @EnvironmentObject var store: Store
    var onRoute: (FoodRoute) -> Void
    @State private var status = "Richt de camera op de barcode"
    @State private var manual = ""
    @State private var busy = false
    @State private var cameraAllowed: Bool? = nil

    private var scannerSupported: Bool {
        DataScannerViewController.isSupported
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Group {
                    if cameraAllowed == true && scannerSupported {
                        ZStack(alignment: .bottom) {
                            BarcodeScanner { code in
                                Task { await handle(code) }
                            }
                            Text(status)
                                .font(.footnote.weight(.medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.6), in: Capsule())
                                .padding(.bottom, 12)
                        }
                    } else if cameraAllowed == nil {
                        ProgressView()
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "camera.fill").font(.largeTitle).foregroundStyle(Theme.text2)
                            Text(scannerSupported ? "Geen toegang tot de camera" : "Scannen wordt niet ondersteund op dit toestel")
                                .font(.headline)
                            Text(scannerSupported ? "Zet cameratoegang aan via Instellingen › FitLog. Je kunt de barcode ook hieronder intypen." : "Typ de barcode hieronder in.")
                                .font(.footnote)
                                .foregroundStyle(Theme.text2)
                                .multilineTextAlignment(.center)
                        }
                        .padding()
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 340)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                HStack(spacing: 10) {
                    TextField("Of typ de barcode", text: $manual)
                        .keyboardType(.numberPad)
                        .padding(12)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Button("Zoek") {
                        hideKeyboard()
                        Task { await handle(manual) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.red)
                    .disabled(busy)
                }

                if cameraAllowed != true || !scannerSupported {
                    Text(status).font(.footnote).foregroundStyle(Theme.text2)
                }
            }
            .padding(16)
        }
        .background(Theme.bg)
        .navigationTitle("Scan barcode")
        .navigationBarTitleDisplayMode(.inline)
        .task { await checkCamera() }
    }

    private func checkCamera() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAllowed = true
        case .notDetermined:
            cameraAllowed = await AVCaptureDevice.requestAccess(for: .video)
        default:
            cameraAllowed = false
        }
    }

    @MainActor
    private func handle(_ raw: String) async {
        let code = raw.filter { $0.isNumber }
        guard !busy else { return }
        guard code.count >= 8 else {
            status = "Een barcode heeft 8 tot 14 cijfers"
            return
        }
        busy = true
        status = "Barcode \(code) opzoeken…"
        defer { busy = false }

        if let local = store.data.foods.values.first(where: { $0.barcode == code }) {
            onRoute(.amount(local))
            return
        }
        do {
            let result = try await OpenFoodFacts.lookup(barcode: code)
            if let food = result?.food {
                onRoute(.amount(food))
            } else {
                onRoute(.custom(barcode: code, name: result?.name ?? ""))
            }
        } catch {
            status = "Opzoeken mislukt. Controleer je internetverbinding en probeer opnieuw."
        }
    }
}

/// Camera-scanner van Apple (VisionKit) als SwiftUI-view.
struct BarcodeScanner: UIViewControllerRepresentable {
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce, .code128])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        controller.delegate = context.coordinator
        try? controller.startScanning()
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        if !controller.isScanning && !context.coordinator.handled {
            try? controller.startScanning()
        }
    }

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onCode: onCode)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        var handled = false

        init(onCode: @escaping (String) -> Void) {
            self.onCode = onCode
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !handled else { return }
            for item in addedItems {
                guard case .barcode(let barcode) = item, let value = barcode.payloadStringValue else { continue }
                let digits = value.filter { $0.isNumber }
                guard digits.count >= 8, digits.count == value.count else { continue }
                handled = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                dataScanner.stopScanning()
                onCode(digits)
                return
            }
        }
    }
}
