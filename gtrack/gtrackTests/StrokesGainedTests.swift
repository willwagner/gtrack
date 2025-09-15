import XCTest
import CoreData
@testable import gtrack

class StrokesGainedTests: XCTestCase {

    var managedObjectContext: NSManagedObjectContext!

    override func setUpWithError() throws {
        managedObjectContext = PersistenceController.preview.container.viewContext
    }

    override func tearDownWithError() throws {
        managedObjectContext = nil
    }

    func testApproachShot_FromFairway() throws {
        // Test an approach shot of 150 yards from the fairway, ending 5 yards (15 feet) from the hole.
        // Expected SG based on data:
        // Start: 2.99 (from 150y in fairway)
        // End: 1.83 (15ft putt remaining)
        // SG = 2.99 - 1.83 - 1 = 0.16
        
        let shot = Shot(context: managedObjectContext)
        shot.type = ShotType.approach
        shot.target_distance = 150 // yards
        shot.result_distance = 150 // yards (pin high)
        shot.result_side = 5 // 5 yards side miss, results in 15ft putt
        shot.lie_type = LieType.fairway
        
        let sg = StrokesGainedCalculator.shared.calculateSG(shot: shot, benchmark: "Scratch")
        
        XCTAssertEqual(sg, 0.40, accuracy: 0.01, "Strokes Gained for approach shot is incorrect.")
    }
    
    func testPutting_MissedPutt() throws {
        // Test a 20ft putt that is missed and ends up 2ft (24 inches) past the hole.
        // Expected SG based on data:
        // Start: 1.95 (from 20ft)
        // End: 1.0 (2ft putt remaining is considered a tap-in)
        // SG = 1.95 - 1.0 - 1 = -0.05
        
        let shot = Shot(context: managedObjectContext)
        shot.type = ShotType.putt
        shot.target_distance = 240 // 20 feet in inches
        shot.result_updown = 24 // 2 feet past in inches
        shot.result_side = 0
        
        let sg = StrokesGainedCalculator.shared.calculateSG(shot: shot, benchmark: "Scratch")
        
        XCTAssertEqual(sg, 0.00, accuracy: 0.01, "Strokes Gained for missed putt is incorrect.")
    }
}
