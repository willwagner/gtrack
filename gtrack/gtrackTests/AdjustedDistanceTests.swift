import XCTest
@testable import gtrack

class AdjustedDistanceTests: XCTestCase {

    func testCalculateAdjustedDistance_PositiveElevation() {
        let distance = 150.0
        let elevation = 10.0
        let expected = 160.0
        let result = calculateAdjustedDistance(distance: distance, elevation: elevation)
        XCTAssertEqual(result, expected, accuracy: 0.1)
    }

    func testCalculateAdjustedDistance_NegativeElevation() {
        let distance = 150.0
        let elevation = -10.0
        let expected = 140.0
        let result = calculateAdjustedDistance(distance: distance, elevation: elevation)
        XCTAssertEqual(result, expected, accuracy: 0.1)
    }

    func testCalculateAdjustedDistance_ZeroElevation() {
        let distance = 200.0
        let elevation = 0.0
        let expected = 200.0
        let result = calculateAdjustedDistance(distance: distance, elevation: elevation)
        XCTAssertEqual(result, expected, accuracy: 0.1)
    }
    
    func testCalculateAdjustedDistance_ZeroDistance() {
        let distance = 0.0
        let elevation = 20.0
        let expected = 20.0
        let result = calculateAdjustedDistance(distance: distance, elevation: elevation)
        XCTAssertEqual(result, expected, accuracy: 0.1)
    }
}
