import Foundation
import XCTest
@testable import HomeScreenCore

final class WorkspaceLibraryTests: XCTestCase {
    func testReopeningWorkspacePreservesPaneOrderContainerAndDividerSizes() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let workspace = LCWorkspace(name: "Study", panes: [
            .init(bundle: "Reader.app", container: "school"), .init(bundle: "Notes.app", container: "personal"),
            .init(bundle: "Reader.app", container: "reference")
        ], mode: 3, fraction: 0.62, secondary: 0.41)
        try LCWorkspaceLibrary(workspaces: [workspace], last: workspace).save(to: url)
        let reopened = LCWorkspaceLibrary.load(from: url)
        XCTAssertEqual(reopened.workspaces, [workspace])
        XCTAssertEqual(reopened.last, workspace)
    }

    func testInvalidSavedPaneCannotBeRestored() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let unsafe = LCWorkspace(name: "Invalid", panes: [.init(bundle: "../App.app"), .init(bundle: "Notes.app")], mode: 1)
        let duplicate = LCWorkspace(name: "Duplicate", panes: [.init(bundle: "Reader.app"), .init(bundle: "Reader.app", container: "reference")], mode: 1)
        try LCWorkspaceLibrary(workspaces: [unsafe, duplicate], last: unsafe).save(to: url)
        let reopened = LCWorkspaceLibrary.load(from: url)
        XCTAssertTrue(reopened.workspaces.isEmpty)
        XCTAssertNil(reopened.last)
    }
}
