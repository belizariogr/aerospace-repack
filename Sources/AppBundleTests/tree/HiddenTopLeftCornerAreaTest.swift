@testable import AppBundle
import Common
import Testing

struct HiddenTopLeftCornerAreaTest {
    // Bottom right corner above the Dock (61px)
    private let area = hiddenTopLeftCornerArea(
        Point(x: 1511, y: 920),
        Rect(topLeftX: 0, topLeftY: 0, width: 1512, height: 982),
    )

    @Test func alreadyHiddenWindowsAreNotTouched() {
        #expect(area.containsInclusive(Point(x: 1511, y: 920)))
        #expect(area.containsInclusive(Point(x: 1510.7, y: 919.8))) // Rounding
        #expect(area.containsInclusive(Point(x: 1511, y: 950))) // Behind the Dock
    }

    @Test func otherWindowsAreMoved() {
        #expect(!area.containsInclusive(Point(x: 0, y: 34))) // On the screen
        #expect(!area.containsInclusive(Point(x: 1511, y: 34))) // Slid up
        #expect(!area.containsInclusive(Point(x: 1400, y: 920)))
        #expect(!area.containsInclusive(Point(x: 1511, y: 1000))) // On the monitor below
    }
}
