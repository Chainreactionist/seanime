import Foundation
import XCTest

final class AniwatchUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testEmbeddedServerStartsAndWebUILoads() throws {
        let app = XCUIApplication()
        app.launch()

        let webView = app.webViews["aniwatch.webview"]
        XCTAssertTrue(
            webView.waitForExistence(timeout: 45),
            "Expected Aniwatch WebView to appear once the embedded Go server is ready."
        )
        XCTAssertFalse(
            app.otherElements["aniwatch.error"].exists,
            "Expected no server or WebView startup error screen."
        )

        // Verify the embedded Go server responds on 127.0.0.1:43212 from the simulator localhost
        let statusResult = try fetchLocal(path: "/api/v1/status")
        XCTAssertEqual(statusResult.statusCode, 200, "Expected /api/v1/status to return HTTP 200.")
        XCTAssertTrue(
            statusResult.body.contains("\"version\"") || statusResult.body.contains("\"serverReady\""),
            "Expected /api/v1/status payload to contain server status JSON, got: \(statusResult.body.prefix(300))"
        )

        // Verify the embedded Aniwatch web bundle is served
        let rootResult = try fetchLocal(path: "/")
        XCTAssertEqual(rootResult.statusCode, 200, "Expected / to return HTTP 200.")
        XCTAssertTrue(
            rootResult.body.contains("<title>Aniwatch</title>"),
            "Expected embedded Aniwatch HTML title, got: \(rootResult.body.prefix(300))"
        )

        // Wait briefly for React hydration inside WKWebView and verify interactive content exists
        let hydrated = webView.staticTexts.firstMatch.waitForExistence(timeout: 20)
            || webView.buttons.firstMatch.waitForExistence(timeout: 5)
        XCTAssertTrue(hydrated, "Expected Aniwatch React web UI to render content inside WKWebView.")

        // Verify native iOS bottom tab bar exists and switches routes cleanly
        let discoverTab = app.buttons["aniwatch.tab.discover"]
        XCTAssertTrue(discoverTab.waitForExistence(timeout: 10), "Expected native Discover tab button.")
        discoverTab.tap()

        let settingsTab = app.buttons["aniwatch.tab.settings"]
        XCTAssertTrue(settingsTab.exists, "Expected native Settings tab button.")
        settingsTab.tap()

        let homeTab = app.buttons["aniwatch.tab.home"]
        XCTAssertTrue(homeTab.exists, "Expected native Home tab button.")
        homeTab.tap()

        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "Aniwatch-iOS-Simulator-Launch"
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

        let result = XCTWaiter.wait(for: [expectation], timeout: 10)
        XCTAssertEqual(result, .completed, "Timed out fetching \(url.absoluteString)")
        if let capturedError {
            throw capturedError
        }
        return (capturedCode, capturedBody)
    }
}
