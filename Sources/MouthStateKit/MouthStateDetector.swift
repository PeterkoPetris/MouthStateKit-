import CryptoKit
import Foundation

public enum MouthState: String, Sendable, Codable {
    case closed
    case open
}

/// A valid per-frame classification. A missing prediction is not CLOSED.
public struct MouthPrediction: Sendable, Equatable {
    public let state: MouthState
    /// Protocol OPEN score in [0, 1]; not millimetres or a calibrated probability.
    public let openScore: Double
    public var isOpen: Bool { state == .open }

    init(score: Double) {
        openScore = score
        state = score > MouthStateDetector.scoreThreshold ? .open : .closed
    }
}

public enum MouthStateKitError: Error, LocalizedError, Sendable {
    case bundledModelMissing
    case modelChecksumMismatch
    case invalidModel

    public var errorDescription: String? {
        switch self {
        case .bundledModelMissing: return "The MouthStateKit model resource is missing."
        case .modelChecksumMismatch: return "The MouthStateKit model checksum does not match the frozen release."
        case .invalidModel: return "The MouthStateKit model structure is invalid."
        }
    }
}

/// Immutable, reusable classifier. Initialize once, then call for each ARFrame.
/// The bundled frozen model is loaded through Bundle.module and verified by SHA256.
public struct MouthStateDetector: Sendable {
    public static let packageVersion = "1.0.1"
    public static let modelID = "development_hist_blend_7_20261201_v1"
    public static let modelSHA256 = "7ad3715be54f747f41aafb9bf780c08103edbe887153d47d4555b6d209d6a3ff"
    public static let scoreThreshold = 0.5

    private let model: FrozenModel

    /// The required coefficient names, in the frozen training feature order.
    public var blendShapeNames: [String] { model.blendshape_names }
    public var featureCount: Int { model.featureCount }
    public var treeCount: Int { model.trees.count }

    public init() throws {
        guard let url = Bundle.module.url(forResource: "classifier_hist_20261201", withExtension: "json") else {
            throw MouthStateKitError.bundledModelMissing
        }
        let data = try Data(contentsOf: url)
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard hash == Self.modelSHA256 else { throw MouthStateKitError.modelChecksumMismatch }
        model = try JSONDecoder().decode(FrozenModel.self, from: data)
        guard model.isValid else { throw MouthStateKitError.invalidModel }
    }

    /// Advanced API for recorded/native features. Supply all 52 coefficients using
    /// ARBlendShapeLocation.rawValue names, plus the same-frame camera context.
    /// Missing/nonfinite inputs return nil; values are never zero-filled or clamped.
    public func predict(
        blendShapes: [String: Double], cameraContext: FaceCameraContext
    ) -> MouthPrediction? {
        var features: [Double] = []
        features.reserveCapacity(model.featureCount)
        for name in model.blendshape_names {
            guard let value = blendShapes[name], value.isFinite else { return nil }
            features.append(value)
        }
        features += cameraContext.values
        guard let score = model.score(features: features) else { return nil }
        return MouthPrediction(score: score)
    }
}

// Exact scalar inference for the frozen sklearn HistGradientBoosting export.
// Leaf values include the learning rate. No smoothing, rescaling or calibration.
struct FrozenModel: Decodable, Sendable {
    struct Node: Decodable, Sendable {
        let value: Double
        let feature_idx: Int
        let num_threshold: Double
        let left: Int
        let right: Int
        let is_leaf: Int
        let is_categorical: Int
    }
    let model_id: String
    let type: String
    let feature_set: String
    let blendshape_names: [String]
    let baseline_logit: Double
    let trees: [[Node]]
    var featureCount: Int { blendshape_names.count + 6 }

    var isValid: Bool {
        guard model_id == "hist_blend_7", type == "hist", feature_set == "blend",
              blendshape_names.count == 52, Set(blendshape_names).count == 52,
              baseline_logit.isFinite, trees.count == 180 else { return false }
        for tree in trees {
            guard !tree.isEmpty else { return false }
            var pending = [0], seen = Set<Int>()
            while let index = pending.popLast() {
                guard tree.indices.contains(index), seen.insert(index).inserted else { return false }
                let node = tree[index]
                guard node.value.isFinite, node.num_threshold.isFinite,
                      node.is_categorical == 0 else { return false }
                switch node.is_leaf {
                case 0:
                    guard (0..<featureCount).contains(node.feature_idx) else { return false }
                    pending += [node.left, node.right]
                case 1: break
                default: return false
                }
            }
            guard seen.count == tree.count else { return false }
        }
        return true
    }

    func score(features: [Double]) -> Double? {
        guard features.count == featureCount, features.allSatisfy(\.isFinite) else { return nil }
        var logit = baseline_logit
        for tree in trees {
            var index = 0, visited = 0
            while true {
                guard tree.indices.contains(index), visited < tree.count else { return nil }
                let node = tree[index]
                visited += 1
                if node.is_leaf == 1 { logit += node.value; break }
                guard node.is_leaf == 0, features.indices.contains(node.feature_idx),
                      node.is_categorical == 0 else { return nil }
                index = features[node.feature_idx] <= node.num_threshold ? node.left : node.right
            }
        }
        guard logit.isFinite else { return nil }
        if logit >= 0 { return 1 / (1 + exp(-logit)) }
        let exponential = exp(logit)
        return exponential / (1 + exponential)
    }
}
