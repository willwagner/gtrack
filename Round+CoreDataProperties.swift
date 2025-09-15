//
//  Round+CoreDataProperties.swift
//  gtrack
//
//  Created by Will Wagner on 7/9/25.
//
//

import Foundation
import CoreData


extension Round {

    @nonobjc public class func fetchRequest() -> NSFetchRequest<Round> {
        return NSFetchRequest<Round>(entityName: "Round")
    }

    @NSManaged public var created_on: Date?
    @NSManaged public var shots: NSSet?

}

// MARK: Generated accessors for shots
extension Round {

    @objc(addShotsObject:)
    @NSManaged public func addToShots(_ value: Shot)

    @objc(removeShotsObject:)
    @NSManaged public func removeFromShots(_ value: Shot)

    @objc(addShots:)
    @NSManaged public func addToShots(_ values: NSSet)

    @objc(removeShots:)
    @NSManaged public func removeFromShots(_ values: NSSet)

}

extension Round : Identifiable {

}
