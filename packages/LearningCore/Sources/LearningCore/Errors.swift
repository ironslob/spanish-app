import Foundation

/// Invalid session or rating transitions.
public enum SessionTransitionError: Error, Equatable, Sendable, CustomStringConvertible {
    case sessionNotActive
    case noCurrentPresentation
    case unknownPresentation(UUID)
    case answerNotRevealed
    case ratingNotAllowed(rating: Rating, context: ReviewContext)
    case invalidContext(context: ReviewContext, reason: String)
    case missingLearningState(entryID: String)
    case unknownEntry(entryID: String)

    public var description: String {
        switch self {
        case .sessionNotActive: return "The session is not active."
        case .noCurrentPresentation: return "There is no card waiting for an answer."
        case .unknownPresentation(let id): return "Presentation \(id) is not the current card."
        case .answerNotRevealed: return "The answer must be revealed before rating."
        case .ratingNotAllowed(let rating, let context):
            return "Rating \(rating.rawValue) is not allowed in the \(context.rawValue) context."
        case .invalidContext(let context, let reason):
            return "Invalid \(context.rawValue) context: \(reason)"
        case .missingLearningState(let id): return "No learning state exists for \(id)."
        case .unknownEntry(let id): return "Entry \(id) is not in the content."
        }
    }
}

/// Manifest-level content problems. These block the affected content; they never touch stored progress.
public enum ContentError: Error, Equatable, Sendable, CustomStringConvertible {
    case undecodableManifest(String)
    case undecodableEntries(String)
    case unsupportedSchemaVersion(Int)
    case entryCountMismatch(declared: Int, actual: Int)
    case invalidCalibration([String])
    case noUsableEntries

    public var description: String {
        switch self {
        case .undecodableManifest(let detail): return "The vocabulary manifest could not be read: \(detail)"
        case .undecodableEntries(let detail): return "The vocabulary entries could not be read: \(detail)"
        case .unsupportedSchemaVersion(let version):
            return "Vocabulary schema version \(version) is not supported by this app."
        case .entryCountMismatch(let declared, let actual):
            return "The manifest declares \(declared) entries but the file contains \(actual)."
        case .invalidCalibration(let problems):
            return "The calibration list is invalid: \(problems.joined(separator: "; "))"
        case .noUsableEntries: return "No valid vocabulary entries are available."
        }
    }
}
