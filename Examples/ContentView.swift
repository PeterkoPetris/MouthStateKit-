// Add this file to a new iOS SwiftUI app that imports the MouthStateKit package.
// Set Privacy - Camera Usage Description in the app target's Info settings.
import ARKit
import SwiftUI
import MouthStateKit

@MainActor
private final class MouthDemoState: ObservableObject {
    @Published var prediction: MouthPrediction?
    let detector: MouthStateDetector?
    let loadError: String?

    init() {
        do {
            detector = try MouthStateDetector()
            loadError = nil
        } catch {
            detector = nil
            loadError = error.localizedDescription
        }
    }
}

@MainActor
struct ContentView: View {
    @StateObject private var model = MouthDemoState()

    var body: some View {
        ZStack {
            if ARFaceTrackingConfiguration.isSupported, let detector = model.detector {
                FaceCameraPreview(detector: detector) { prediction in
                    Task { @MainActor in model.prediction = prediction }
                }
                .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
            }
            VStack(spacing: 16) {
                Spacer()
                Circle()
                    .fill(indicatorColor)
                    .frame(width: 100, height: 100)
                    .overlay(Circle().stroke(.white, lineWidth: 3))
                Text(model.prediction.map { $0.isOpen ? "OPEN" : "CLOSED" } ?? "BEZ SIGNÁLU")
                    .font(.largeTitle.bold())
                if let score = model.prediction?.openScore {
                    Text(String(format: "Skóre: %.3f", score))
                }
                if let error = model.loadError {
                    Text(error)
                } else if !ARFaceTrackingConfiguration.isSupported {
                    Text("Toto zariadenie nepodporuje ARKit face tracking.")
                }
            }
            .foregroundStyle(.white)
            .padding(32)
        }
    }

    private var indicatorColor: Color {
        guard let prediction = model.prediction else { return .gray }
        return prediction.isOpen ? .green : .blue
    }
}

@MainActor
private struct FaceCameraPreview: UIViewRepresentable {
    let detector: MouthStateDetector
    let onPrediction: @Sendable (MouthPrediction?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(detector: detector, onPrediction: onPrediction)
    }

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.session.delegate = context.coordinator
        let configuration = ARFaceTrackingConfiguration()
        configuration.maximumNumberOfTrackedFaces = 1
        view.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    static func dismantleUIView(_ uiView: ARSCNView, coordinator: Coordinator) {
        uiView.session.delegate = nil
        uiView.session.pause()
        coordinator.onPrediction(nil)
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        let detector: MouthStateDetector
        let onPrediction: @Sendable (MouthPrediction?) -> Void

        init(detector: MouthStateDetector, onPrediction: @escaping @Sendable (MouthPrediction?) -> Void) {
            self.detector = detector
            self.onPrediction = onPrediction
        }

        nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
            onPrediction(detector.predict(in: frame))
        }
        nonisolated func sessionWasInterrupted(_ session: ARSession) {
            onPrediction(nil)
        }
        nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
            onPrediction(nil)
        }
        nonisolated func sessionInterruptionEnded(_ session: ARSession) {
            let configuration = ARFaceTrackingConfiguration()
            configuration.maximumNumberOfTrackedFaces = 1
            session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        }
    }
}
