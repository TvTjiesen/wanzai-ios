import SwiftUI
import WanzaiCore
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(UIKit)
import UIKit
#endif

/// Native QR scanner sheet for TronClass rollcall codes.
/// Gracefully falls back to manual paste on simulators or when camera permission is denied.
/// Security boundary: ONLY decodes and validates via `QrPayloadParser`; NEVER auto-submits rollcall.
struct QrScannerSheetView: View {
    @Environment(\.dismiss) private var dismiss

    let onDecoded: (String) -> Void

    @State private var authorizationStatus: CameraAccess = .checking
    @State private var manualPaste = ""
    @State private var validationMessage: String?

    enum CameraAccess: Equatable {
        case checking
        case authorized
        case denied
        case unavailable
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                cameraSection
                manualFallbackSection
            }
            .padding(16)
            .navigationTitle("扫描签到二维码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .task {
                await resolveCameraAccess()
            }
        }
    }

    @ViewBuilder
    private var cameraSection: some View {
        switch authorizationStatus {
        case .authorized:
            ZStack(alignment: .bottom) {
                QrCapturePreview { rawValue in
                    acceptPayload(rawValue)
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .frame(maxWidth: .infinity, minHeight: 280, maxHeight: 360)

                Text("将签到二维码置于取景框内（仅解析，不会自动提交）")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.55), in: Capsule())
                    .padding(.bottom, 14)
            }
        case .denied:
            ContentUnavailableView(
                "未获得相机权限",
                systemImage: "camera.fill",
                description: Text("请在系统设置中允许访问相机，或使用下方手动粘贴二维码内容。")
            )
            .frame(minHeight: 200)
        case .unavailable:
            ContentUnavailableView(
                "当前设备无可用相机",
                systemImage: "qrcode.viewfinder",
                description: Text("模拟器或无摄像头环境下可使用下方手动粘贴框验证解析流程。")
            )
            .frame(minHeight: 200)
        case .checking:
            ProgressView("正在检查相机权限…")
                .frame(minHeight: 200)
        }
    }

    private var manualFallbackSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("手动粘贴解析")
                .font(.headline)
            TextField("粘贴二维码原文或包含 scan_code 的 JSON…", text: $manualPaste, axis: .vertical)
                .lineLimit(2...4)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if let validationMessage {
                Text(validationMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button {
                acceptPayload(manualPaste)
            } label: {
                Label("解析签到码", systemImage: "qrcode")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(WanzaiBrand.qingdaiTeal)
            .disabled(manualPaste.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func acceptPayload(_ raw: String) {
        guard QrPayloadParser.looksLikeRollcallCode(raw),
              let decoded = QrPayloadParser.extract(raw) else {
            validationMessage = "未识别到有效的签到码，请确认内容非空或包含 scan_code.scan_result。"
            return
        }
        WanzaiHaptics.success()
        onDecoded(decoded)
        dismiss()
    }

    private func resolveCameraAccess() async {
        #if canImport(AVFoundation) && !targetEnvironment(simulator)
        guard AVCaptureDevice.default(for: .video) != nil else {
            authorizationStatus = .unavailable
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            authorizationStatus = .authorized
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            authorizationStatus = granted ? .authorized : .denied
        default:
            authorizationStatus = .denied
        }
        #else
        authorizationStatus = .unavailable
        #endif
    }
}

#if canImport(AVFoundation) && canImport(UIKit) && !targetEnvironment(simulator)
private struct QrCapturePreview: UIViewControllerRepresentable {
    let onDetect: (String) -> Void

    func makeUIViewController(context: Context) -> QrCaptureViewController {
        let controller = QrCaptureViewController()
        controller.onDetect = onDetect
        return controller
    }

    func updateUIViewController(_ uiViewController: QrCaptureViewController, context: Context) {}
}

private final class CaptureSessionBox: @unchecked Sendable {
    let session = AVCaptureSession()
}

@MainActor
private final class QrCaptureViewController: UIViewController {
    var onDetect: ((String) -> Void)?

    private let sessionBox = CaptureSessionBox()
    private let sessionQueue = DispatchQueue(label: "io.github.tvtjiesen.wanzai.qr-session")
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let delegateProxy = MetadataDelegateProxy()
    private var didEmit = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        delegateProxy.onCode = { [weak self] value in
            Task { @MainActor [weak self] in
                guard let self, !self.didEmit else { return }
                self.didEmit = true
                self.stopCapture()
                self.onDetect?(value)
            }
        }

        let layer = AVCaptureVideoPreviewLayer(session: sessionBox.session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer

        configureSession()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopCapture()
    }

    private func configureSession() {
        let box = sessionBox
        let proxy = delegateProxy
        sessionQueue.async {
            let captureSession = box.session
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device),
                  captureSession.canAddInput(input) else { return }
            captureSession.beginConfiguration()
            captureSession.addInput(input)
            let output = AVCaptureMetadataOutput()
            if captureSession.canAddOutput(output) {
                captureSession.addOutput(output)
                output.setMetadataObjectsDelegate(proxy, queue: .main)
                output.metadataObjectTypes = [.qr]
            }
            captureSession.commitConfiguration()
            captureSession.startRunning()
        }
    }

    private func stopCapture() {
        let box = sessionBox
        sessionQueue.async {
            let captureSession = box.session
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }
}

private final class MetadataDelegateProxy: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
    var onCode: (@Sendable (String) -> Void)?

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              object.type == .qr,
              let value = object.stringValue else { return }
        onCode?(value)
    }
}
#else
private struct QrCapturePreview: View {
    let onDetect: (String) -> Void

    var body: some View {
        ContentUnavailableView("模拟器不支持摄像头扫码", systemImage: "qrcode.viewfinder")
    }
}
#endif
