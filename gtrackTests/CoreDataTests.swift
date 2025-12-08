import XCTest
import CoreData
@testable import gtrack

class CoreDataTests: XCTestCase {

    var persistenceController: PersistenceController!
    var viewContext: NSManagedObjectContext!

    override func setUpWithError() throws {
        try super.setUpWithError()
        persistenceController = PersistenceController(inMemory: true)
        viewContext = persistenceController.container.viewContext
    }

    override func tearDownWithError() throws {
        persistenceController = nil
        viewContext = nil
        try super.tearDownWithError()
    }

    // MARK: - Helper Methods

    private func createTestGame() -> Game {
        let game = Game(context: viewContext)
        game.created_on = Date()
        game.course = createTestCourse()
        return game
    }

    private func createTestCourse(name: String = "Test Course") -> Course {
        let course = Course(context: viewContext)
        course.name = name
        course.created_on = Date()
        return course
    }
    
    private func createTestClub(name: String = "Test Club", type: Int16 = ClubType.iron) -> Club {
        let club = Club(context: viewContext)
        club.name = name
        club.club_type = type
        return club
    }

    // MARK: - Shot Tests

    func testAddDriveShot() {
        let game = createTestGame()
        let club = createTestClub(name: "Driver", type: ClubType.driver)

        let shot = Shot(context: viewContext)
        shot.type = ShotType.fullShot // Drives are considered a 'fullShot' type
        shot.game = game
        shot.club = club
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context: \(error)")
        }

        let fetchRequest: NSFetchRequest<Shot> = Shot.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "type == %d", ShotType.fullShot)

        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            XCTAssertEqual(results.first?.club?.name, "Driver")
        } catch {
            XCTFail("Failed to fetch shots: \(error)")
        }
    }

    func testAddApproachShot() {
        let game = createTestGame()
        let club = createTestClub(name: "7 Iron", type: ClubType.iron)

        let shot = Shot(context: viewContext)
        shot.type = ShotType.approach
        shot.game = game
        shot.club = club
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context: \(error)")
        }

        let fetchRequest: NSFetchRequest<Shot> = Shot.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "type == %d", ShotType.approach)

        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            XCTAssertEqual(results.first?.club?.name, "7 Iron")
        } catch {
            XCTFail("Failed to fetch shots: \(error)")
        }
    }

    func testAddChipShot() {
        let game = createTestGame()
        let club = createTestClub(name: "Sand Wedge", type: ClubType.wedge)

        let shot = Shot(context: viewContext)
        shot.type = ShotType.chip
        shot.game = game
        shot.club = club
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context: \(error)")
        }

        let fetchRequest: NSFetchRequest<Shot> = Shot.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "type == %d", ShotType.chip)

        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            XCTAssertEqual(results.first?.club?.name, "Sand Wedge")
        } catch {
            XCTFail("Failed to fetch shots: \(error)")
        }
    }

    func testAddPuttShot() {
        let game = createTestGame()
        let club = createTestClub(name: "Putter", type: ClubType.putter)

        let shot = Shot(context: viewContext)
        shot.type = ShotType.putt
        shot.game = game
        shot.club = club
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context: \(error)")
        }

        let fetchRequest: NSFetchRequest<Shot> = Shot.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "type == %d", ShotType.putt)

        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            XCTAssertEqual(results.first?.club?.name, "Putter")
        } catch {
            XCTFail("Failed to fetch shots: \(error)")
        }
    }
    
    func testAddWedgeShot() {
        let game = createTestGame()
        let club = createTestClub(name: "Lob Wedge", type: ClubType.wedge)

        let shot = Shot(context: viewContext)
        shot.type = ShotType.wedge
        shot.game = game
        shot.club = club
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context: \(error)")
        }

        let fetchRequest: NSFetchRequest<Shot> = Shot.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "type == %d", ShotType.wedge)

        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            XCTAssertEqual(results.first?.club?.name, "Lob Wedge")
        } catch {
            XCTFail("Failed to fetch shots: \(error)")
        }
    }


    // MARK: - Course Management Tests

    func testAddCourse() {
        _ = createTestCourse(name: "Pebble Beach")
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context: \(error)")
        }

        let fetchRequest: NSFetchRequest<Course> = Course.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "name == %@", "Pebble Beach")

        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            XCTAssertEqual(results.first?.name, "Pebble Beach")
        } catch {
            XCTFail("Failed to fetch courses: \(error)")
        }
    }

    func testDeleteCourse() {
        let course = createTestCourse(name: "Augusta National")
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context: \(error)")
        }
        
        viewContext.delete(course)
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context after deletion: \(error)")
        }

        let fetchRequest: NSFetchRequest<Course> = Course.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "name == %@", "Augusta National")

        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 0)
        } catch {
            XCTFail("Failed to fetch courses: \(error)")
        }
    }

    // MARK: - Club Management Tests
    
    func testLoadDefaultClubs() {
        persistenceController.loadDefaultClubs(context: viewContext)
        let fetchRequest: NSFetchRequest<Club> = Club.fetchRequest()
        do {
            let count = try viewContext.count(for: fetchRequest)
            XCTAssertEqual(count, PersistenceController.defaultClubs.count)
        } catch {
            XCTFail("Failed to fetch default clubs: \(error)")
        }
    }

    func testAddCustomClub() {
        _ = createTestClub(name: "My Custom Hybrid", type: ClubType.wood)
        
        do {
            try viewContext.save()
        } catch {
            XCTFail("Failed to save context: \(error)")
        }

        let fetchRequest: NSFetchRequest<Club> = Club.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "name == %@", "My Custom Hybrid")

        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            XCTAssertEqual(results.first?.club_type, ClubType.wood)
        } catch {
            XCTFail("Failed to fetch custom club: \(error)")
        }
    }
    
    func testToggleClubOwnership() {
        persistenceController.loadDefaultClubs(context: viewContext)
        
        let fetchRequest: NSFetchRequest<Club> = Club.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "name == %@", "Driver")
        
        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            let driver = results.first!
            
            // Default is true, so toggle to false
            let initialOwnership = driver.is_owned
            driver.is_owned.toggle()
            
            try viewContext.save()
            
            let afterToggleResults = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(afterToggleResults.count, 1)
            let toggledDriver = afterToggleResults.first!
            XCTAssertNotEqual(toggledDriver.is_owned, initialOwnership)
            
        } catch {
            XCTFail("Failed to fetch or save club for ownership toggle test: \(error)")
        }
    }

    // MARK: - Chart Saving Tests
    
    func testSaveChart() {
        let chartDataManager = ChartDataManager(context: viewContext)
        
        let filters = [
            ChartBuilderItem(field: .builtIn(.club), value: .string(String(ClubType.iron)))
        ]
        
        let series = [
            ChartSeriesItem(field: .builtIn(.club), values: .strings(["7 Iron", "8 Iron"]), chartType: .fullShot)
        ]
        
        do {
            try chartDataManager.saveChart(name: "My Iron Shots", filters: filters, series: series, filterLogic: .and, chartType: .fullShot)
        } catch {
            XCTFail("Failed to save chart: \(error)")
        }
        
        let fetchRequest: NSFetchRequest<SavedChart> = SavedChart.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "name == %@", "My Iron Shots")
        
        do {
            let results = try viewContext.fetch(fetchRequest)
            XCTAssertEqual(results.count, 1)
            let savedChart = results.first!
            XCTAssertEqual(savedChart.name, "My Iron Shots")
            XCTAssertEqual(savedChart.filters?.count, 1)
            XCTAssertEqual(savedChart.series?.count, 1)
            
            let savedFilter = savedChart.filters?.anyObject() as! SavedChartFilter
            XCTAssertEqual(savedFilter.fieldName, BuiltInField.club.rawValue)
            
        } catch {
            XCTFail("Failed to fetch saved chart: \(error)")
        }
    }
}
