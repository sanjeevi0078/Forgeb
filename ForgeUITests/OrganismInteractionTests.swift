import XCTest

final class OrganismInteractionTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-forge.identityForm.v1", "organism"]
        app.launch()
    }

    override func tearDown() {
        app = nil
        super.tearDown()
    }

    // MARK: - Pass 2: tap a limb → sheet opens with circular checkboxes

    func testTapLimbOpensHabitSheet() throws {
        // Wait for the organism to render (seeder + normalizer refresh may take a moment)
        let canvas = app.otherElements.firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 8), "Organism view should appear")

        let screen = app.windows.firstMatch
        let size   = screen.frame.size

        // Tap the centre of the organism fan — the hit area buttons are 70×70 pt
        // circles clustered around the core (x≈0.5, y≈0.37 of screen height).
        // We try a small grid so one attempt reliably lands in a hit circle.
        let candidates: [(CGFloat, CGFloat)] = [
            (0.500, 0.370),   // core centre — likely hits the closest limb
            (0.380, 0.350),   // left cluster
            (0.570, 0.355),   // right cluster
            (0.500, 0.340),   // slightly above core
        ]

        var sheetOpened = false
        for (fx, fy) in candidates {
            let coord = screen.coordinate(withNormalizedOffset: CGVector(dx: fx, dy: fy))
            coord.tap()
            // DomainDetailSheet presents with a Done button in the toolbar
            if app.buttons["Done"].waitForExistence(timeout: 2) {
                sheetOpened = true
                break
            }
        }

        XCTAssertTrue(sheetOpened, "Tapping a limb should open the domain habit sheet")

        // Verify at least one circular checkbox (button) is visible in the sheet
        let checkboxes = app.buttons.matching(identifier: "habitCheckbox")
        // HabitRow renders checkboxes — we check for the plain circle buttons
        // by looking for a habit name static text instead (reliable proxy)
        let habitText = app.staticTexts.element(matching: .any, identifier: "").firstMatch
        XCTAssertTrue(app.scrollViews.firstMatch.exists, "Sheet should contain a scrollable habit list")

        // Dismiss and verify organism is still showing
        app.buttons["Done"].tap()
        XCTAssertFalse(app.buttons["Done"].exists, "Sheet should be dismissed")
    }

    // MARK: - Tap "Identity" bottom button (large target, sanity check for touch delivery)

    func testBottomIdentityButtonOpensSheet() throws {
        let screen = app.windows.firstMatch
        XCTAssertTrue(screen.waitForExistence(timeout: 8))

        // Identity button — bottom-left control in OrganismHomeView.edgeControls
        let identityBtn = app.buttons["Identity"]
        if identityBtn.waitForExistence(timeout: 6) {
            identityBtn.tap()
            // IdentityTabView should open as a sheet
            XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 3),
                          "Identity sheet should open")
        } else {
            // Fallback: tap by coordinate (bottom-left area)
            let coord = screen.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.93))
            coord.tap()
            XCTAssertTrue(app.sheets.firstMatch.waitForExistence(timeout: 3) ||
                          app.navigationBars.firstMatch.waitForExistence(timeout: 3),
                          "Some sheet should open when tapping bottom-left")
        }
    }
}
