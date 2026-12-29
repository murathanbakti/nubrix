import AppKit
import XCTest
@testable import Nubrix

@MainActor
final class VitrinPanelModelTests: XCTestCase {
    private func keyEvent(keyCode: UInt16, chars: String, modifiers: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: chars,
            charactersIgnoringModifiers: chars,
            isARepeat: false,
            keyCode: keyCode
        )!
    }

    func testFocusSearchActivatesAndIncrementsRequestID() {
        let model = VitrinPanelModel()
        XCTAssertFalse(model.searchActive)
        let before = model.focusRequestID

        model.focusSearch()
        XCTAssertTrue(model.searchActive)
        XCTAssertEqual(model.focusRequestID, before + 1)

        model.focusSearch()
        XCTAssertTrue(model.searchActive)
        XCTAssertEqual(model.focusRequestID, before + 2)
    }

    func testFocusedSearchLetsLettersAndSlashPassThroughToTextField() {
        let model = VitrinPanelModel()
        model.isSearchFocused = { true }

        // Typing 'p' while focused must NOT hijack the key to toggle pin.
        XCTAssertFalse(model.handle(keyEvent(keyCode: 35, chars: "p")))
        XCTAssertFalse(model.handle(keyEvent(keyCode: 44, chars: "/")))
        XCTAssertFalse(model.handle(keyEvent(keyCode: 49, chars: " ")))
    }

    func testEscapeClosesAndDownArrowBlursSearch() {
        let model = VitrinPanelModel()
        var closed = false
        var blurred = false
        model.isSearchFocused = { true }
        model.requestClose = { closed = true }
        model.blurSearch = { blurred = true }

        XCTAssertTrue(model.handle(keyEvent(keyCode: 125, chars: "")))
        XCTAssertTrue(blurred)

        XCTAssertTrue(model.handle(keyEvent(keyCode: 53, chars: "\u{1B}")))
        XCTAssertTrue(closed)
    }

    func testLeftRightRespectsQueryAndCmdFRefocusesSearch() {
        let model = VitrinPanelModel()
        var blurred = false
        model.isSearchFocused = { true }
        model.blurSearch = { blurred = true }

        model.query = "swift"
        XCTAssertFalse(model.handle(keyEvent(keyCode: 123, chars: "")))
        XCTAssertFalse(blurred)

        model.query = ""
        XCTAssertTrue(model.handle(keyEvent(keyCode: 124, chars: "")))
        XCTAssertTrue(blurred)

        model.isSearchFocused = { false }
        let before = model.focusRequestID
        XCTAssertTrue(model.handle(keyEvent(keyCode: 3, chars: "f", modifiers: .command)))
        XCTAssertTrue(model.searchActive)
        XCTAssertEqual(model.focusRequestID, before + 1)
    }
}
