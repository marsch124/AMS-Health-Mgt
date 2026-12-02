#if os(iOS)
import SwiftUI
import AVFoundation
import HealthCore

// 1.1 Hud (lane "foto") — the ghost camera, iPhone only. The live picture fills the width (3:4, aspect fill); the mark's latest
// photo lies over it at 35 % (slider 0–80 %). Preview and ghost use the same frame and the same aspect fill, so they line up.
// Photos never go to Apple Photos. Without a camera (the simulator): "Ingen kamera här" and "Välj fil".

@MainActor
final class GhostCameraModel: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    enum State { case checking, ready, noCamera, denied }
    @Published private(set) var state: State = .checking
    @Published private(set) var shooting = false
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "hud.ghostcamera")
    private var configured = false
    var onData: ((Data) -> Void)?

    func start() async {
        guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil else { state = .noCamera; return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined: if !(await AVCaptureDevice.requestAccess(for: .video)) { state = .denied; return }
        default: state = .denied; return
        }
        let session = session, output = output
        let ok = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            queue.async { [self] in
                if !configured {
                    session.beginConfiguration()
                    session.sessionPreset = .photo
                    guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                          let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input), session.canAddOutput(output) else {
                        session.commitConfiguration(); c.resume(returning: false); return
                    }
                    session.addInput(input); session.addOutput(output)
                    session.commitConfiguration()
                    configured = true
                }
                session.startRunning()
                c.resume(returning: true)
            }
        }
        state = ok ? .ready : .noCamera
    }

    func stop() {
        let session = session
        queue.async { if session.isRunning { session.stopRunning() } }
    }

    func shoot() {
        guard state == .ready, !shooting else { return }
        shooting = true
        output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
    }

    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = photo.fileDataRepresentation()
        Task { @MainActor in
            shooting = false
            if let data { onData?(data) }
        }
    }
}

private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    final class Holder: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
    func makeUIView(context: Context) -> Holder {
        let v = Holder()
        v.preview.session = session
        v.preview.videoGravity = .resizeAspectFill     // the same fill as the ghost
        return v
    }
    func updateUIView(_ v: Holder, context: Context) {}
}

struct GhostCamera: View {
    let ghost: SkinPhoto?
    var onPhoto: (Data, Bool) -> Void
    var onFiles: ([URL]) -> Void
    var onCancel: () -> Void

    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @StateObject private var cam = GhostCameraModel()
    @State private var ghostPicture: HudImage?
    @State private var ghostOn = true
    @State private var opacity = 0.35
    @State private var taken: Data?
    @State private var takenPicture: HudImage?
    @State private var pickingFile = false
    private let module = Modules.module("hud")

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button { onCancel() } label: { Text("Avbryt") }.keyboardShortcut(.cancelAction).accessibilityIdentifier("hud-camera-cancel")
                Spacer()
            }
            .padding(.horizontal, 16).padding(.top, 8)
            frame
            controls.padding(.horizontal, 16)
            Spacer(minLength: 0)
        }
        .background(Color.black.opacity(0.0001))
        .background(Color(.systemBackground))
        .task {
            cam.onData = { data in taken = data; takenPicture = HudPix.decode(data, maxPixel: 1200).map(HudPix.make) }
            await cam.start()
        }
        .task(id: ghost?.file) {
            guard let ghost else { return }
            let home = store.home, file = ghost.file
            ghostPicture = await Task.detached { HudPix.load(file: file, home: home, maxPixel: 1200) }.value.map(HudPix.make)
        }
        .onDisappear { cam.stop() }
        .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { onFiles(urls) }
        }
    }

    /// 3:4 frame, full width; preview and ghost fill it the same way.
    private var frame: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = w * 4 / 3
            ZStack {
                if let takenPicture {
                    Image(hud: takenPicture).resizable().scaledToFill().frame(width: w, height: h).clipped()
                } else if cam.state == .ready {
                    CameraPreview(session: cam.session).frame(width: w, height: h)
                    if ghostOn, let ghostPicture {
                        Image(hud: ghostPicture).resizable().scaledToFill().frame(width: w, height: h).clipped()
                            .opacity(opacity).allowsHitTesting(false).accessibilityHidden(true)
                    }
                } else {
                    Color.secondary.opacity(0.15).frame(width: w, height: h)
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "camera.slash").font(.largeTitle).foregroundStyle(.secondary)
                                switch cam.state {
                                case .checking: ProgressView()
                                case .denied: Text("Appen får inte använda kameran. Slå på den i Inställningar, eller välj en fil.").font(.subheadline).multilineTextAlignment(.center)
                                default: Text("Ingen kamera här").font(.headline).accessibilityIdentifier("hud-camera-none")
                                }
                            }.padding()
                        }
                }
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .padding(.horizontal, 16)
    }

    @ViewBuilder private var controls: some View {
        if let taken {
            HStack(spacing: 10) {
                Button { self.taken = nil; takenPicture = nil } label: { Label("Ta om", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity, minHeight: 44) }
                    .buttonStyle(.bordered).accessibilityIdentifier("hud-camera-retake")
                Button { onPhoto(taken, ghostOn && ghostPicture != nil) } label: { Label("Använd foto", systemImage: "checkmark").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle(module: module)).accessibilityIdentifier("hud-camera-use")
            }
        } else {
            VStack(spacing: 8) {
                if ghost != nil, cam.state == .ready {
                    HStack(spacing: 10) {
                        Button { ghostOn.toggle() } label: { Label(ghostOn ? "Spöke på" : "Spöke av", systemImage: ghostOn ? "eye" : "eye.slash").frame(minHeight: 44) }
                            .buttonStyle(.bordered).accessibilityIdentifier("hud-camera-ghost")
                        Slider(value: $opacity, in: 0...0.8).disabled(!ghostOn).accessibilityLabel("Spökets styrka").accessibilityIdentifier("hud-camera-opacity")
                        Text(verbatim: "\(Int((opacity * 100).rounded())) %").font(.footnote).monospacedDigit().frame(width: 44, alignment: .trailing)
                    }
                }
                HStack(spacing: 10) {
                    Button { pickingFile = true } label: { Label("Välj fil", systemImage: "doc.badge.plus").frame(minHeight: 44) }
                        .buttonStyle(.bordered).accessibilityIdentifier("hud-camera-file")
                    Spacer()
                    if cam.state == .ready {
                        Button { cam.shoot() } label: {
                            Circle().strokeBorder(module.fill, lineWidth: 4).background(Circle().fill(module.fill.opacity(0.85)).padding(7)).frame(width: 64, height: 64)
                        }
                        .buttonStyle(.plain).accessibilityLabel("Ta foto").accessibilityIdentifier("hud-camera-shutter")
                    }
                    Spacer()
                    Color.clear.frame(width: 90, height: 1)
                }
                if ghost == nil, cam.state == .ready {
                    Text("Första fotot — inget spöke än. Nästa gång ligger det här fotot över bilden.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            }
        }
    }
}
#endif
