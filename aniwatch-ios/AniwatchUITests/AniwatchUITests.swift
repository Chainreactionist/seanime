import Foundation
import XCTest

final class AniwatchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testNativeSwiftUIAppAndEmbeddedServer() throws {
        let app = XCUIApplication()
        app.launch()

        // Wait for native Apple TabBar to appear once embedded Go server is ready
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(
            tabBar.waitForExistence(timeout: 45),
            "Expected native SwiftUI TabBar to appear once the embedded Go server is ready."
        )
        XCTAssertFalse(
            app.otherElements["aniwatch.error"].exists,
            "Expected no server startup error screen."
        )

        // Verify the embedded Go server responds on 127.0.0.1:43212
        let statusResult = try fetchLocal(path: "/api/v1/status")
        XCTAssertEqual(statusResult.statusCode, 200, "Expected /api/v1/status to return HTTP 200.")

        // Pause briefly on Home so hero & carousels render cleanly in the demo video
        sleep(3)

        // Tap through all 5 native Apple tabs with smooth pacing for the Simulator video
        for tabName in ["Discover", "Search", "Extensions", "Settings", "Home"] {
            let tabButton = tabBar.buttons[tabName]
            XCTAssertTrue(tabButton.waitForExistence(timeout: 5), "Expected native '\(tabName)' tab.")
            tabButton.tap()
            sleep(2)
        }

        // Verify native Settings toggles exist
        tabBar.buttons["Settings"].tap()
        XCTAssertTrue(
            app.switches["Prefer English Dub"].waitForExistence(timeout: 5)
                || app.staticTexts["Prefer English Dub"].waitForExistence(timeout: 5),
            "Expected native 'Prefer English Dub' toggle in Settings."
        )
        sleep(2)

        // Return to Home and capture launch screenshot
        tabBar.buttons["Home"].tap()
        sleep(1)
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "Aniwatch-Pure-SwiftUI-Home"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func fetchLocal(path: String) throws -> (statusCode: Int, body: String) {
        let url = URL(string: "http://127.0.0.1:43212\(path)")!
        let expectation = XCTestExpectation(description: "Fetch \(path)")
        var capturedCode = 0
        var capturedBody = ""
        var capturedError: Error?

        let task = URLSession.shared.dataTask(with: url) { data, response, error in
            if let error {
                capturedError = error
            } else {
                capturedCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                capturedBody = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            }
            expectation.fulfill()
        }
        task.resume()

        let result = XCTWaiter.wait(for: [expectation], timeout: 20)
        XCTAssertEqual(result, .completed, "Timed out fetching \(url.absoluteString)")
        if let capturedError {
            throw capturedError
        }
        return (capturedCode, capturedBody)
    }
}
