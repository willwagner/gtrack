import Foundation
import CoreData

class ShotDefaultsManager {
    static let shared = ShotDefaultsManager()

    // MARK: - Last Used Value Memory
    private var lastHole: Int16 = 1
    private var lastClubID: NSManagedObjectID?
    private var lastWindSpeed: Int16?
    private var lastWindDirection: Int16?
    private var lastTargetDistance: Int16?
    private var lastDriverDistance: Int16?
    private var lastOtherClubDistance: Int16?
    private var lastLieType: Int16?
    private var lastChipDistanceToGreen: Int16?
    private var lastChipDistanceGreenToHole: Int16?
    private var lastChipBreak: Int16?
    private var lastChipSlope: Int16?
    private var lastChipElevation: Int16?
    private var lastChipLieType: Int16?
    private var lastChipLieSide: Int16?
    private var lastChipLieSlope: Int16?
    private var lastChipResultUpdown: Int16?
    private var lastChipResultSide: Int16?
    private var lastWedgeTargetDistance: Int16?
    private var lastWedgeLieType: Int16?
    private var lastWedgeLieSide: Int16?
    private var lastWedgeLieSlope: Int16?
    private var lastWedgeWindSpeed: Int16?
    private var lastWedgeWindDirection: Int16?
    private var lastWedgeResultUpdown: Int16?
    private var lastWedgeResultSide: Int16?
    private var lastWedgeID: NSManagedObjectID?
    private var lastChippingClubID: NSManagedObjectID?

    // Add new properties to store complete range shot details
    private var lastRangeShotType: Int16?
    private var lastRangeTargetHeight: Int16?
    private var lastRangeResultUpdown: Int16?
    private var lastRangeStrikeUpdown: Int16?
    private var lastRangeStrikeSide: Int16?
    private var lastRangeResultShape: Int16?
    private var lastRangeResultDistance: Int16?
    private var lastRangeLateralDisplacement: Int16?

    // Add properties for putting green practice
    private var lastPuttingTargetDistance: Int16?
    private var lastPuttingBreak: Int16?
    private var lastPuttingSlope: Int16?
    private var lastPuttingTargetHeight: Int16?
    private var lastPuttingResultUpdown: Int16?
    private var lastPuttingResultSide: Int16?
    private var lastPuttingResultDistance: Int16?

    private init() {}

    /// Sets up the initial state of a new shot based on game type and other context.
    func applyDefaults(for newShot: Shot, in game: Game, with initialDefaults: ShotDefaults?, previousShotID: NSManagedObjectID?, from context: NSManagedObjectContext) {
        newShot.game = game
        newShot.created_on = Date()

        // Set the hole number based on the previous shot's context.
        applyHoleDefaults(for: newShot, in: game, previousShotID: previousShotID, from: context)

        // Check for specific sequential logic first
        if let previousShotID = previousShotID,
           let previousShot = context.object(with: previousShotID) as? Shot {
            
            if applyPostPuttDefaults(for: newShot, from: previousShot, with: initialDefaults) {
                return // Post-putt logic was applied, so we are done.
            }

            if applyDefaultsForNextPutt(for: newShot, from: previousShot, with: initialDefaults) {
                return // Logic for the first putt was applied, so we are done.
            }
            
            if applyPostApproachDefaults(for: newShot, from: previousShot, with: initialDefaults, from: context) {
                // Post-approach logic was applied, so we are done with primary defaults.
                // Now, apply wind logic based on this context.
                applyWindDefaults(for: newShot, from: previousShot, in: game)
                return
            }
        }
        
        // If no special logic was applied, proceed with standard defaults
        switch game.category {
        case GameCategory.puttingGreen:
            applyPuttingGreenDefaults(for: newShot, in: context)
        case GameCategory.chippingPractice:
            applyChippingPracticeDefaults(for: newShot, from: context)
        case GameCategory.wedgeSession:
            applyWedgeSessionDefaults(for: newShot, from: context)
        case GameCategory.rangeSession:
            applyRangeSessionDefaults(for: newShot, from: context)
        default:
            applyStandardGameDefaults(for: newShot, with: initialDefaults, from: context)
        }
        
        // Apply wind defaults, considering the previous shot if available.
        if let previousShotID = previousShotID, let previousShot = context.object(with: previousShotID) as? Shot {
            applyWindDefaults(for: newShot, from: previousShot, in: game)
        } else {
            applyWindDefaults(for: newShot, from: nil, in: game)
        }
    }
    
    /// Remembers key values from a just-saved shot for the next shot.
    func updateLastUsedValues(from savedShot: Shot) {
        // Always remember the hole that was just played.
        self.lastHole = savedShot.hole
        
        // Remember wind from the last shot
        self.lastWindSpeed = savedShot.target_wind_speed
        self.lastWindDirection = savedShot.target_wind_direction
        
        self.lastTargetDistance = savedShot.target_distance
        
        if let clubUsed = savedShot.club {
            self.lastClubID = clubUsed.objectID
            if clubUsed.name == ClubName.driver {
                self.lastDriverDistance = savedShot.target_distance
            } else if clubUsed.name != ClubName.putter {
                self.lastOtherClubDistance = savedShot.target_distance
            }
            if clubUsed.club_type == ClubType.wedge {
                self.lastWedgeID = clubUsed.objectID
            }
        }
        
        if savedShot.type == ShotType.chip {
            if let clubUsed = savedShot.club {
                self.lastChippingClubID = clubUsed.objectID
            }
            self.lastChipDistanceToGreen = savedShot.chip_distance_to_green
            self.lastChipDistanceGreenToHole = savedShot.chip_distance_green_to_hole
            self.lastChipBreak = savedShot.putt_break
            self.lastChipSlope = savedShot.putt_slope
            self.lastChipElevation = savedShot.target_height
            self.lastChipLieType = savedShot.lie_type
            self.lastChipLieSide = savedShot.lie_side
            self.lastChipLieSlope = savedShot.lie_updown
            self.lastChipResultUpdown = savedShot.result_updown
            self.lastChipResultSide = savedShot.result_side
        }
        
        if savedShot.type == ShotType.wedge {
            self.lastWedgeTargetDistance = savedShot.target_distance
            self.lastWedgeLieType = savedShot.lie_type
            self.lastWedgeLieSide = savedShot.lie_side
            self.lastWedgeLieSlope = savedShot.lie_updown
            self.lastWedgeWindSpeed = savedShot.target_wind_speed
            self.lastWedgeWindDirection = savedShot.target_wind_direction
            self.lastWedgeResultUpdown = savedShot.result_updown
            self.lastWedgeResultSide = savedShot.result_side
        }
        
        if savedShot.game?.category == GameCategory.rangeSession {
            self.lastRangeResultDistance = savedShot.result_distance
            self.lastRangeLateralDisplacement = savedShot.result_side
            self.lastRangeResultUpdown = savedShot.result_updown
            self.lastRangeShotType = savedShot.type
            self.lastRangeTargetHeight = savedShot.target_height
            self.lastRangeStrikeUpdown = savedShot.strike_updown
            self.lastRangeStrikeSide = savedShot.strike_side
            self.lastRangeResultShape = savedShot.result_shape
            self.lastLieType = savedShot.lie_type
            self.lastTargetDistance = savedShot.target_distance
            self.lastWindSpeed = savedShot.target_wind_speed
            self.lastWindDirection = savedShot.target_wind_direction
        }
        
        if savedShot.game?.category == GameCategory.puttingGreen {
            // Preshot values
            self.lastPuttingTargetDistance = savedShot.target_distance
            self.lastPuttingBreak = savedShot.putt_break
            self.lastPuttingSlope = savedShot.putt_slope
            self.lastPuttingTargetHeight = savedShot.target_height
            // Result values
            self.lastPuttingResultUpdown = savedShot.result_updown
            self.lastPuttingResultSide = savedShot.result_side
            self.lastPuttingResultDistance = savedShot.result_distance
        }
    }

    // MARK: - Private Helper Methods
    
    private func applyPuttingGreenDefaults(for shot: Shot, in context: NSManagedObjectContext) {
        shot.type = ShotType.putt
        if let putter = findClub(named: ClubName.putter, in: context) {
            shot.club = putter
        }
        
        // Apply all preshot and result values from the last putt to create a duplicate.
        shot.target_distance = self.lastPuttingTargetDistance ?? 120 // Default 10ft
        shot.putt_break = self.lastPuttingBreak ?? 0
        shot.putt_slope = self.lastPuttingSlope ?? 0
        shot.target_height = self.lastPuttingTargetHeight ?? 0
        
        shot.result_updown = self.lastPuttingResultUpdown ?? 0
        shot.result_side = self.lastPuttingResultSide ?? 0
        shot.result_distance = self.lastPuttingResultDistance ?? 0
    }
    
    private func applyChippingPracticeDefaults(for shot: Shot, from context: NSManagedObjectContext) {
        shot.type = ShotType.chip
        if let lastClubID = self.lastClubID, let lastClub = context.object(with: lastClubID) as? Club {
            shot.club = lastClub
        }
        
        shot.chip_distance_to_green = self.lastChipDistanceToGreen ?? 0
        shot.chip_distance_green_to_hole = self.lastChipDistanceGreenToHole ?? 0
        shot.putt_break = self.lastChipBreak ?? 0
        shot.putt_slope = self.lastChipSlope ?? 0
        shot.target_height = self.lastChipElevation ?? 0
        shot.lie_type = self.lastChipLieType ?? LieType.fairway
        shot.lie_side = self.lastChipLieSide ?? 0
        shot.lie_updown = self.lastChipLieSlope ?? 0
        
        // Also apply the result from the previous chip
        shot.result_updown = self.lastChipResultUpdown ?? 0
        shot.result_side = self.lastChipResultSide ?? 0
    }
    
    /// Applies special defaults if the new shot is a putt immediately following a missed putt.
    /// - Returns: `true` if special defaults were applied, `false` otherwise.
    private func applyPostPuttDefaults(for newShot: Shot, from previousShot: Shot, with defaults: ShotDefaults?) -> Bool {
        // Ensure this logic only applies in tournament/casual rounds,
        // the previous shot was a missed putt, and the new shot is a putt.
        guard let gameCategory = previousShot.game?.category,
              [GameCategory.casual, GameCategory.tournament].contains(gameCategory),
              previousShot.type == ShotType.putt,
              previousShot.result_distance != 0,
              defaults?.type == ShotType.putt else {
            return false
        }
        
        // Rule 1: Set distance to the remainder from the last putt.
        newShot.target_distance = previousShot.result_distance
        
        // We still need to set the club and type for the new shot
        newShot.type = ShotType.putt
        if let putter = findClub(named: ClubName.putter, in: newShot.managedObjectContext!) {
            newShot.club = putter
        }
        
        // Rule 2 & 3: Handle break and slope
        if previousShot.result_updown > 0 {
            // Putt went past the hole, so reverse break and slope.
            newShot.putt_break = -previousShot.putt_break
            newShot.putt_slope = -previousShot.putt_slope
        } else {
            // Putt was short, so keep the same break and slope.
            newShot.putt_break = previousShot.putt_break
            newShot.putt_slope = previousShot.putt_slope
        }
        
        return true
    }
    
    private func applyHoleDefaults(for newShot: Shot, in game: Game, previousShotID: NSManagedObjectID?, from context: NSManagedObjectContext) {
        // For practice rounds, the hole is always 0.
        if [GameCategory.rangeSession, GameCategory.puttingGreen, GameCategory.chippingPractice, GameCategory.wedgeSession].contains(game.category ?? "") {
            newShot.hole = 0
            return
        }

        guard let previousShotID = previousShotID,
              let previousShot = context.object(with: previousShotID) as? Shot else {
            // No previous shot, so this is the first shot of the round.
            newShot.hole = 1
            return
        }

        // If the previous shot was a holed putt, advance the hole.
        print("--- DEBUG: APPLYING HOLE DEFAULTS ---")
        print("Previous Shot Hole: \(previousShot.hole)")
        print("Previous Shot Type: \(previousShot.type)")
        print("Previous Shot Result Distance: \(previousShot.result_distance)")
        
        if previousShot.type == ShotType.putt && previousShot.result_distance == 0 {
            if previousShot.hole == 18 {
                newShot.hole = 1 // Wrap around
                print("DEBUG: Previous was holed putt on 18. New hole: 1")
            } else {
                newShot.hole = previousShot.hole + 1
                print("DEBUG: Previous was holed putt. New hole: \(newShot.hole)")
            }
        } else {
            // Otherwise, stay on the same hole.
            newShot.hole = previousShot.hole
            print("DEBUG: Previous was NOT a holed putt. New hole: \(newShot.hole)")
        }
        print("------------------------------------")
    }

    /// Applies special defaults if the new shot is a putt following a wedge, chip, or approach shot.
    /// - Returns: `true` if special defaults were applied, `false` otherwise.
    private func applyDefaultsForNextPutt(for newShot: Shot, from previousShot: Shot, with defaults: ShotDefaults?) -> Bool {
        // Ensure previous shot was an approach/chip/wedge and the new shot is a putt.
        let isPreviousShotGreenside = [ShotType.approach, ShotType.chip, ShotType.wedge].contains(previousShot.type)
        let isNewShotPutt = defaults?.type == ShotType.putt
        
        guard isPreviousShotGreenside, isNewShotPutt else {
            return false
        }
        
        let sideMiss = Double(previousShot.result_side)
        let updownMiss = Double(previousShot.result_updown)
        var remainingDistanceFeet: Double = 0.0

        // Handle unit conversion: approach shots are in yards, short game in feet.
        if previousShot.type == ShotType.approach {
            let remainingDistanceYards = sqrt(pow(sideMiss, 2) + pow(updownMiss, 2))
            remainingDistanceFeet = remainingDistanceYards * 3.0
        } else { // Chip or Wedge
            remainingDistanceFeet = sqrt(pow(sideMiss, 2) + pow(updownMiss, 2))
        }
        
        // Set the new putt's distance in inches
        newShot.target_distance = Int16((remainingDistanceFeet * 12).rounded())
        
        // Also set the type and club for the putt
        newShot.type = ShotType.putt
        if let putter = findClub(named: ClubName.putter, in: newShot.managedObjectContext!) {
            newShot.club = putter
        }
        
        return true
    }

    /// Applies special defaults if the new shot is a wedge or chip following a drive or approach shot.
    /// - Returns: `true` if special defaults were applied, `false` otherwise.
    private func applyPostApproachDefaults(for newShot: Shot, from previousShot: Shot, with defaults: ShotDefaults?, from context: NSManagedObjectContext) -> Bool {
        // Ensure previous shot was a drive or approach, and new shot is a wedge or chip.
        let isPreviousShotApproach = previousShot.type == ShotType.approach || (previousShot.type == ShotType.fullShot && previousShot.club?.club_type == ClubType.driver)
        let isNewShotShortGame = defaults?.type == ShotType.wedge || defaults?.type == ShotType.chip
        
        guard isPreviousShotApproach, isNewShotShortGame, let newShotType = defaults?.type else {
            return false
        }
        
        // Calculate remaining distance using Pythagorean theorem (all units in yards)
        let lateralMissYards = Double(previousShot.result_side)
        let longShortMissYards = Double(previousShot.result_updown)
        let remainingDistanceYards = sqrt(pow(lateralMissYards, 2) + pow(longShortMissYards, 2))
        
        newShot.type = newShotType
        newShot.target_distance = Int16(remainingDistanceYards.rounded())

        // Set club and lie for the new short game shot
        if newShotType == ShotType.wedge {
            newShot.lie_type = LieType.rough
            if let wedgeID = self.lastWedgeID, let lastWedge = context.object(with: wedgeID) as? Club {
                newShot.club = lastWedge
            } else if let firstWedge = findFirstWedge(in: context) {
                newShot.club = firstWedge
            }
        } else if newShotType == ShotType.chip {
            // Default to rough for chips following an approach shot as well
            newShot.lie_type = LieType.rough
            if let chipClubID = self.lastChippingClubID, let lastChipClub = context.object(with: chipClubID) as? Club {
                newShot.club = lastChipClub
            } else if let wedgeID = self.lastWedgeID, let lastWedge = context.object(with: wedgeID) as? Club {
                newShot.club = lastWedge // Fallback to last used wedge
            }
        }
        
        // Handle the specific distance-splitting logic for chip shots
        if newShotType == ShotType.chip {
            let remainingDistanceFeet = remainingDistanceYards * 3.0
            
            if remainingDistanceYards <= 12.0 {
                // If 12 yards or less, split the distance 50/50
                let halfDistanceFeet = (remainingDistanceFeet / 2.0).rounded()
                newShot.chip_distance_to_green = Int16(halfDistanceFeet)
                newShot.chip_distance_green_to_hole = Int16(halfDistanceFeet)
            } else {
                // Otherwise, green-to-hole is 30ft, and the rest is distance-to-green
                let greenToHoleFeet = 30.0
                let toGreenFeet = remainingDistanceFeet - greenToHoleFeet
                newShot.chip_distance_to_green = Int16(toGreenFeet.rounded())
                newShot.chip_distance_green_to_hole = Int16(greenToHoleFeet)
            }
        }
        
        return true
    }

    private func applyWedgeSessionDefaults(for shot: Shot, from context: NSManagedObjectContext) {
        shot.type = ShotType.wedge
        if let lastClubID = self.lastClubID, let lastClub = context.object(with: lastClubID) as? Club {
            shot.club = lastClub
        }
        
        shot.target_distance = self.lastWedgeTargetDistance ?? 50
        shot.lie_type = self.lastWedgeLieType ?? LieType.fairway
        shot.lie_side = self.lastWedgeLieSide ?? 0
        shot.lie_updown = self.lastWedgeLieSlope ?? 0
        shot.target_wind_speed = self.lastWedgeWindSpeed ?? 0
        shot.target_wind_direction = self.lastWedgeWindDirection ?? 1
        
        // Also apply the result from the previous wedge shot
        shot.result_updown = self.lastWedgeResultUpdown ?? 0
        shot.result_side = self.lastWedgeResultSide ?? 0
    }
    
    private func applyRangeSessionDefaults(for shot: Shot, from context: NSManagedObjectContext) {
        if let lastClubID = self.lastClubID, let lastClub = context.object(with: lastClubID) as? Club {
            shot.club = lastClub
        }
        
        shot.type = self.lastRangeShotType ?? ShotType.approach
        shot.target_distance = self.lastTargetDistance ?? 100
        shot.lie_type = self.lastLieType ?? LieType.tee
        shot.target_wind_speed = self.lastWindSpeed ?? 0
        shot.target_wind_direction = self.lastWindDirection ?? 1
        shot.target_height = self.lastRangeTargetHeight ?? 0
        
        // Also copy the result and strike from the previous shot as a starting point
        shot.result_distance = self.lastRangeResultDistance ?? shot.target_distance
        shot.result_side = self.lastRangeLateralDisplacement ?? 0
        shot.result_updown = self.lastRangeResultUpdown ?? 0
        shot.strike_updown = self.lastRangeStrikeUpdown ?? 0
        shot.strike_side = self.lastRangeStrikeSide ?? 0
        shot.result_shape = self.lastRangeResultShape ?? 1 // Default to Straight
    }
    
    private func applyStandardGameDefaults(for shot: Shot, with defaults: ShotDefaults?, from context: NSManagedObjectContext) {
        if let defaults = defaults {
            shot.type = defaults.type

            if defaults.type == ShotType.wedge {
                shot.lie_type = LieType.rough
                if let wedgeID = self.lastWedgeID, let lastWedge = context.object(with: wedgeID) as? Club {
                    shot.club = lastWedge
                } else if let firstWedge = findFirstWedge(in: context) {
                    shot.club = firstWedge
                }
            } else if defaults.type == ShotType.chip {
                if let chipClubID = self.lastChippingClubID, let lastChipClub = context.object(with: chipClubID) as? Club {
                    shot.club = lastChipClub
                } else if let wedgeID = self.lastWedgeID, let lastWedge = context.object(with: wedgeID) as? Club {
                    shot.club = lastWedge // Fallback to last used wedge
                }
            } else {
                shot.lie_type = defaults.defaultLie ?? LieType.fairway
                
                if let clubName = defaults.defaultClubName, let club = findClub(named: clubName, in: context) {
                    shot.club = club
                }
            }
            
            if let distance = defaults.defaultDistance {
                shot.target_distance = distance
            }
        } else {
            // Fallback for practice flow or if no defaults are provided
            shot.type = ShotType.approach
            shot.lie_type = self.lastLieType ?? LieType.fairway
            
            if let lastClubID = self.lastClubID, let lastClub = context.object(with: lastClubID) as? Club {
                shot.club = lastClub
            }
            if let lastDistance = self.lastTargetDistance {
                shot.target_distance = lastDistance
            }
        }
    }
    
    private func findClub(named name: String, in context: NSManagedObjectContext) -> Club? {
        let request: NSFetchRequest<Club> = Club.fetchRequest()
        request.predicate = NSPredicate(format: "name == %@", name)
        request.fetchLimit = 1
        do {
            return try context.fetch(request).first
        } catch {
            print("Error fetching club '\(name)': \(error)")
            return nil
        }
    }
    
    private func findFirstWedge(in context: NSManagedObjectContext) -> Club? {
        let request: NSFetchRequest<Club> = Club.fetchRequest()
        request.predicate = NSPredicate(format: "club_type == %d AND is_owned == true", ClubType.wedge)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Club.order, ascending: true)]
        request.fetchLimit = 1
        do {
            return try context.fetch(request).first
        } catch {
            print("Error fetching first wedge: \(error)")
            return nil
        }
    }
    
    private func applyWindDefaults(for newShot: Shot, from previousShot: Shot?, in game: Game) {
        guard let previous = previousShot else {
            // This is the first shot of the round, so use the game's settings.
            newShot.target_wind_speed = game.wind_speed
            // Game object doesn't have a wind direction, so we'll default it. A better
            // implementation might be to add this to the Game entity.
            newShot.target_wind_direction = 1 // Headwind default
            return
        }

        let previousIsDriver = (previous.type == ShotType.fullShot && previous.club?.club_type == ClubType.driver)
        let newIsApproachOrWedge = (newShot.type == ShotType.approach || newShot.type == ShotType.wedge)
        if previousIsDriver && newIsApproachOrWedge {
            newShot.target_wind_speed = previous.target_wind_speed
            newShot.target_wind_direction = previous.target_wind_direction
            return
        }

        let previousIsApproach = previous.type == ShotType.approach
        let newIsWedge = newShot.type == ShotType.wedge
        let previousWasLong = previous.result_updown > 0
        if previousIsApproach && newIsWedge && previousWasLong {
            newShot.target_wind_speed = previous.target_wind_speed
            newShot.target_wind_direction = reverseWind(previous.target_wind_direction)
            return
        }
        
        // For all other cases, use the wind from the most recent shot.
        newShot.target_wind_speed = self.lastWindSpeed ?? game.wind_speed
        newShot.target_wind_direction = self.lastWindDirection ?? 1
    }

    private func reverseWind(_ direction: Int16) -> Int16 {
        switch direction {
        case 0: return 1 // Downwind -> Headwind
        case 1: return 0 // Headwind -> Downwind
        case 2: return 3 // Left -> Right
        case 3: return 2 // Right -> Left
        default: return direction
        }
    }
}
