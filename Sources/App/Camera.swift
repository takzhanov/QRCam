import AVFoundation
import CoreImage
import QRCore
import Vision

/// Кадр в том виде, в каком он показывается, вместе с найденными на нём кодами.
struct Frame {
    let image: CGImage
    let codes: [ScannedCode]
}

final class Camera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published var devices: [AVCaptureDevice] = []
    @Published var deviceID = "" { didSet { if oldValue != deviceID { use(deviceID) } } }
    @Published var problem: String?
    var onFrame: ((Frame) -> Void)?

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "qrcam.camera")
    private let output = AVCaptureVideoDataOutput()
    private let context = CIContext()

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                guard granted else {
                    self.problem = "Нет доступа к камере. Системные настройки -> Конфиденциальность -> Камера."
                    return
                }
                self.devices = AVCaptureDevice.DiscoverySession(
                    deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
                    mediaType: .video, position: .unspecified).devices
                // по умолчанию встроенная, а не iPhone
                let preferred = self.devices.first { $0.deviceType == .builtInWideAngleCamera } ?? self.devices.first
                if let preferred { self.deviceID = preferred.uniqueID } else { self.problem = "Камера не найдена." }
            }
        }
    }

    private func use(_ id: String) {
        guard let device = devices.first(where: { $0.uniqueID == id }) else { return }
        queue.async {
            self.session.beginConfiguration()
            self.session.inputs.forEach(self.session.removeInput)
            if let input = try? AVCaptureDeviceInput(device: device), self.session.canAddInput(input) {
                self.session.addInput(input)
            }
            if self.session.outputs.isEmpty, self.session.canAddOutput(self.output) {
                self.output.alwaysDiscardsLateVideoFrames = true
                self.output.setSampleBufferDelegate(self, queue: self.queue)
                self.session.addOutput(self.output)
            }
            self.session.commitConfiguration()
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() { queue.async { self.session.stopRunning() } }

    /// Показываем тот самый кадр, который разобрали, поэтому рамки не отстают от картинки.
    /// Не успеваем - лишние кадры камеры отбрасываются.
    func captureOutput(_: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from _: AVCaptureConnection) {
        guard let pixels = CMSampleBufferGetImageBuffer(buffer) else { return }
        let codes = decodeCodes(VNImageRequestHandler(cvPixelBuffer: pixels))
        // зеркально - так проще наводить
        let mirrored = CIImage(cvPixelBuffer: pixels).oriented(.upMirrored)
        guard let image = context.createCGImage(mirrored, from: mirrored.extent) else { return }
        let frame = Frame(image: image, codes: codes.map { $0.mirrored() })
        DispatchQueue.main.async { self.onFrame?(frame) }
    }
}
