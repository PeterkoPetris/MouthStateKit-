#if os(iOS) && canImport(ARKit)
import ARKit

public extension MouthStateDetector {
    /// Uses the first tracked face in this frame and this frame's native camera.
    /// Returns nil when tracking is limited/unavailable, no face is tracked,
    /// or required coefficients/context are missing. Configure one tracked face
    /// for a single-user control. Call from ARSessionDelegate.didUpdate.
    func predict(in frame: ARFrame) -> MouthPrediction? {
        guard case .normal = frame.camera.trackingState,
              let face = frame.anchors.compactMap({ $0 as? ARFaceAnchor }).first(where: { $0.isTracked })
        else { return nil }
        func flat(_ matrix: simd_float4x4) -> [Double] {
            (0..<4).flatMap { column in (0..<4).map { row in Double(matrix[column][row]) } }
        }
        guard let context = FaceCameraContext(
            faceTransform: flat(face.transform), cameraTransform: flat(frame.camera.transform)
        ) else { return nil }
        let coefficients = Dictionary(uniqueKeysWithValues: face.blendShapes.map {
            ($0.key.rawValue, $0.value.doubleValue)
        })
        return predict(blendShapes: coefficients, cameraContext: context)
    }
}
#endif
