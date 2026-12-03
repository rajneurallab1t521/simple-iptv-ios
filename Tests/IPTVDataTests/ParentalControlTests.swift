import XCTest
@testable import IPTVData

final class ParentalControlTests: XCTestCase {
    func testLockedCategories_Roundtrip() async {
        let suiteName = "com.simpleiptv.parental.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = ParentalControlService(
            service: "com.simpleiptv.tests.\(UUID().uuidString)",
            defaults: defaults
        )

        var locked = await service.lockedCategories()
        XCTAssertTrue(locked.isEmpty)

        await service.setCategoryLocked("Adult", locked: true)
        await service.setCategoryLocked("Late Night", locked: true)
        locked = await service.lockedCategories()
        XCTAssertEqual(locked, ["Adult", "Late Night"])

        await service.setCategoryLocked("Adult", locked: false)
        locked = await service.lockedCategories()
        XCTAssertEqual(locked, ["Late Night"])
    }

    func testSetPin_RejectsShortPin() async {
        let suiteName = "com.simpleiptv.parental.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = ParentalControlService(
            service: "com.simpleiptv.tests.\(UUID().uuidString)",
            defaults: defaults
        )

        let accepted = await service.setPin("12")
        XCTAssertFalse(accepted)
    }
}
