import XCTest
@testable import LocaWay

@MainActor
final class AirplaneShortcutTests: XCTestCase {
    private var shortcut: AirplaneShortcut!
    private var opened: [URL] = []
    private var needsConnection = true

    override func setUp() async throws {
        UserDefaults.standard.removeObject(forKey: "airplaneShortcutReady")
        shortcut = AirplaneShortcut()
        shortcut.needsConnection = { self.needsConnection }
        shortcut.open = { url, done in self.opened.append(url); done(true) }
    }

    override func tearDown() async throws { UserDefaults.standard.removeObject(forKey: "airplaneShortcutReady") }

    private func check(stuck: Bool = true, cellular: Bool = true, active: Bool = true) {
        shortcut.runIfNeeded(isStuck: stuck, isCellularOnly: cellular, isAppActive: active)
    }

    private func makeReady() async {
        needsConnection = false
        shortcut.run()
        await shortcut.waitUntilConnected()
        shortcut.handle(URL(string: "locaway://shortcut-done")!)
        opened = []
        needsConnection = true
    }

    func testNeverRunsBeforeSuccessfulTest() {
        check()
        XCTAssertTrue(opened.isEmpty)
    }

    func testRunsOncePerLostConnection() async {
        await makeReady()
        check(); check()
        XCTAssertEqual(opened.count, 1, "Không nhảy qua lại app Phím tắt mãi")
        needsConnection = false
        check(stuck: false)
        needsConnection = true
        check()
        XCTAssertEqual(opened.count, 2)
    }

    func testWaitsUntilAppIsOpenAndOnlyCellular() async {
        await makeReady()
        check(active: false); check(cellular: false); check(stuck: false)
        XCTAssertTrue(opened.isEmpty)
        check()
        XCTAssertEqual(opened.count, 1)
    }

    func testReportsShortcutWithoutWaitStep() {
        shortcut.run()
        shortcut.handle(URL(string: "locaway://shortcut-done")!)
        XCTAssertEqual(shortcut.problem, .missingWait)
        XCTAssertFalse(shortcut.isReady)
    }

    func testCancelKeepsShortcutButFailureTurnsItOff() async {
        await makeReady()
        shortcut.handle(URL(string: "locaway://shortcut-cancelled")!)
        XCTAssertTrue(shortcut.isReady)
        shortcut.handle(URL(string: "locaway://shortcut-failed")!)
        XCTAssertFalse(shortcut.isReady)
    }
}
