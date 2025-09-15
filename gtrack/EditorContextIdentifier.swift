import Foundation
import CoreData

/// An enum to describe the outcome of the ShotEditorView.
enum ShotSaveResult {
    case saved(savedShotID: NSManagedObjectID)
    case savedAndContinuePutt(savedShotID: NSManagedObjectID)
    case cancelled
}

/**
 A simple struct to hold default values when creating a new shot.
 */
struct ShotDefaults {
    let type: Int16
    let defaultClubName: String?
    let defaultLie: Int16?
    let defaultDistance: Int16?
}

/**
 An enum to identify the context in which the ShotEditorView is presented.
 It can be for creating a new shot (with an associated game) or editing an existing one.
 */
enum EditorContextIdentifier: Identifiable {
    case new(gameID: NSManagedObjectID, defaults: ShotDefaults?, previousShotID: NSManagedObjectID? = nil)
    case edit(shotID: NSManagedObjectID)

    /// A stable identifier for the context, conforming to the `Identifiable` protocol.
    var id: String {
        switch self {
        case .new(let gameID, _, _):
            // The ID for a new shot is based on the game's ID plus a "new" suffix.
            return gameID.uriRepresentation().absoluteString + "-new"
        case .edit(let shotID):
            // The ID for an existing shot is based on its own object ID.
            return "edit-\(shotID.uriRepresentation().absoluteString)"
        }
    }
} 