import Foundation

/// Native camera-relative ARKit pose. Angles are degrees; distance is metres.
/// These are model inputs, not screen-mirrored or UI guidance angles.
public struct FaceCameraContext: Sendable, Equatable {
    public let yawDegrees: Double
    public let pitchDegrees: Double
    public let distanceMeters: Double
    public let rollDegrees: Double
    public let rayX: Double
    public let rayY: Double

    /// Returns nil for nonfinite values or a nonpositive distance.
    public init?(
        yawDegrees: Double, pitchDegrees: Double, distanceMeters: Double,
        rollDegrees: Double, rayX: Double, rayY: Double
    ) {
        let values = [yawDegrees, pitchDegrees, distanceMeters, rollDegrees, rayX, rayY]
        guard values.allSatisfy(\.isFinite), distanceMeters > 0 else { return nil }
        self.yawDegrees = yawDegrees
        self.pitchDegrees = pitchDegrees
        self.distanceMeters = distanceMeters
        self.rollDegrees = rollDegrees
        self.rayX = rayX
        self.rayY = rayY
    }

    /// Both rigid transforms must be 16 finite Doubles in column-major order.
    /// Use the face anchor and camera from the same ARFrame.
    public init?(faceTransform face: [Double], cameraTransform camera: [Double]) {
        guard face.count == 16, camera.count == 16,
              (face + camera).allSatisfy(\.isFinite) else { return nil }
        func rotation(_ row: Int, _ column: Int) -> Double {
            (0..<3).reduce(0) { $0 + camera[row * 4 + $1] * face[column * 4 + $1] }
        }
        let translation = (0..<3).map { i in
            (0..<3).reduce(0.0) {
                $0 + camera[i * 4 + $1] * (face[12 + $1] - camera[12 + $1])
            }
        }
        let distance = sqrt(translation.reduce(0) { $0 + $1 * $1 })
        self.init(
            yawDegrees: atan2(rotation(0, 2), max(abs(rotation(2, 2)), 1e-5)) * 180 / .pi,
            pitchDegrees: atan2(rotation(1, 2), max(abs(rotation(2, 2)), 1e-5)) * 180 / .pi,
            distanceMeters: distance,
            rollDegrees: atan2(rotation(1, 0), rotation(0, 0)) * 180 / .pi,
            rayX: translation[0] / distance,
            rayY: translation[1] / distance
        )
    }

    var values: [Double] {
        [yawDegrees, pitchDegrees, distanceMeters, rollDegrees, rayX, rayY]
    }
}
