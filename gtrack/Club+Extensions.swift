import Foundation
import CoreData

extension Club {
    /**
     Calculates the average distance a user hits with this club based on past shots.

     - Parameter context: The `NSManagedObjectContext` to perform the fetch request in.
     - Returns: The average distance as an `Int16`, or `nil` if there is no recorded data.
     */
    func getAverageDistance(context: NSManagedObjectContext) -> Int16? {
        let request: NSFetchRequest<Shot> = Shot.fetchRequest()
        // Filter for shots with this club and where a result distance is recorded.
        request.predicate = NSPredicate(format: "club == %@ AND result_distance > 0", self)
        
        do {
            let shots = try context.fetch(request)
            if shots.isEmpty {
                return nil
            }
            
            // Calculate the average distance.
            let totalDistance = shots.reduce(0) { $0 + $1.result_distance }
            let averageDistance = Double(totalDistance) / Double(shots.count)
            
            return Int16(averageDistance.rounded())
        } catch {
            print("Error fetching shots for average distance calculation: \(error)")
            return nil
        }
    }
    
    /**
     Finds the most recent shot taken with this club.
     - Parameter context: The `NSManagedObjectContext` to perform the fetch request in.
     - Returns: The `result_distance` of the most recent shot as an `Int16`, or `nil` if none is found.
     */
    func getMostRecentDistance(context: NSManagedObjectContext) -> Int16? {
        let request: NSFetchRequest<Shot> = Shot.fetchRequest()
        request.predicate = NSPredicate(format: "club == %@", self)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Shot.created_on, ascending: false)]
        request.fetchLimit = 1
        
        do {
            let lastShot = try context.fetch(request).first
            return lastShot?.result_distance
        } catch {
            print("Error fetching most recent shot for club: \(error)")
            return nil
        }
    }
} 