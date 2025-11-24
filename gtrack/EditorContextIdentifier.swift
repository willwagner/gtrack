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
enum EditorContextIdentifier {
    case new(id: UUID, gameID: NSManagedObjectID, defaults: ShotDefaults?, previousShotID: NSManagedObjectID?)
    case edit(shotID: NSManagedObjectID)
    
    var navigationTitle: String {
        switch self {
        case .new:
            return "New Shot"
        case .edit:
            return "Edit Shot"
        }
    }
}

extension EditorContextIdentifier: Identifiable {
    var id: String {
        switch self {
        case .new(let id, _, _, _):
            return "new-\(id.uuidString)"
        case .edit(let shotID):
            return shotID.uriRepresentation().absoluteString
        }
    }
} 