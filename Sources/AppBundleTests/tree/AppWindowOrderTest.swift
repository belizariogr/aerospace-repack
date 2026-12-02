@testable import AppBundle
import Common
import Testing

@MainActor
@Suite(.serializedGlobally)
struct AppWindowOrderTest {
    init() { setUpWorkspacesForTests() }

    @Test func testIndexAndCountOnlyCountExistingAppWindows() {
        let workspaceA = Workspace.get(byName: "a")
        let workspaceB = Workspace.get(byName: "b")
        let second = TestWindow.new(id: 3, parent: workspaceA.rootTilingContainer)
        let first = TestWindow.new(id: 1, parent: workspaceB.floatingWindowsContainer) // Other workspace is counted
        let otherApp = TestWindow.new(id: 2, parent: workspaceA.rootTilingContainer, app: .other)
        let popup = TestWindow.new(id: 4, parent: macosPopupWindowsContainer)
        let minimized = TestWindow.new(id: 5, parent: macosMinimizedWindowsContainer)
        let backgroundTab = TestWindow.new(id: 6, parent: workspaceA.rootTilingContainer)
        backgroundTab.lifeStatus = .invisible
        let dialog = TestWindow.new(id: 7, parent: workspaceA.floatingWindowsContainer) // AeroSpace doesn't tile dialogs
        dialog.axWindowType = .dialog

        assertEquals(first.appWindowIndex, 1)
        assertEquals(second.appWindowIndex, 2)
        assertEquals(otherApp.appWindowIndex, 1)
        assertEquals(popup.appWindowIndex, 0)
        assertEquals(minimized.appWindowIndex, 3) // Minimized windows keep their position
        assertEquals(backgroundTab.appWindowIndex, 0)
        assertEquals(dialog.appWindowIndex, 0)

        assertEquals(try? FormatVar.app(.appWindowCount).expandFormatVar(obj: .app(TestApp.shared)).get().toString(), "3")
        assertEquals(try? FormatVar.app(.appWindowCount).expandFormatVar(obj: .app(TestApp.other)).get().toString(), "1")
        assertEquals(try? FormatVar.window(.windowAppIndex).expandFormatVar(obj: .window(.forTest(window: second, title: nil))).get().toString(), "2")
    }

    @Test func testOnlyFirstWindowOfAppIsTiled() async {
        let workspace = Workspace.get(byName: name)
        config.onWindowDetected = firstWindowTiledOthersFloating

        let first = TestWindow.new(id: 1, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: first)
        let second = TestWindow.new(id: 2, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: second)

        assertEquals(first.parent === workspace.rootTilingContainer, true)
        assertEquals(second.parent === workspace.floatingWindowsContainer, true)
    }

    @Test func testRulesAreReevaluatedWhenWindowAppIndexChanges() async {
        let workspace = Workspace.get(byName: name)
        config.onWindowDetected = firstWindowTiledOthersFloating

        let splash = TestWindow.new(id: 1, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: splash)
        let main = TestWindow.new(id: 2, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: main)
        assertEquals(main.parent === workspace.floatingWindowsContainer, true)

        // The splash screen is closed. The main window becomes the first window
        splash.unbindFromParent()
        await reevaluateOnWindowDetectedIfAppWindowIndexChanged()
        assertEquals(main.parent === workspace.rootTilingContainer, true)
        assertEquals(main.lastEvaluatedAppWindowIndex, 1)

        // Nothing changed. Callbacks are not re-run
        main.lastEvaluatedAppWindowIndex = 1
        main.bind(to: workspace.floatingWindowsContainer, adaptiveWeight: WEIGHT_AUTO, index: INDEX_BIND_LAST)
        await reevaluateOnWindowDetectedIfAppWindowIndexChanged()
        assertEquals(main.parent === workspace.floatingWindowsContainer, true)
    }

    @Test func testMinimizedWindowKeepsItsPosition() async {
        let workspace = Workspace.get(byName: name)
        config.onWindowDetected = firstWindowTiledOthersFloating

        let main = TestWindow.new(id: 1, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: main)
        let call = TestWindow.new(id: 2, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: call)

        // The main window is minimized. It still exists, so the call window stays the second window
        main.bind(to: macosMinimizedWindowsContainer, adaptiveWeight: WEIGHT_AUTO, index: INDEX_BIND_LAST)
        await reevaluateOnWindowDetectedIfAppWindowIndexChanged()
        assertEquals(main.appWindowIndex, 1)
        assertEquals(call.appWindowIndex, 2)
        assertEquals(call.parent === workspace.floatingWindowsContainer, true)

        // The main window is closed while minimized. The call window becomes the first window
        main.unbindFromParent()
        await reevaluateOnWindowDetectedIfAppWindowIndexChanged()
        assertEquals(call.parent === workspace.rootTilingContainer, true)
    }

    @Test func testMovingFirstWindowToOtherWorkspaceKeepsOrder() async {
        let workspace = Workspace.get(byName: name)
        config.onWindowDetected = firstWindowTiledOthersFloating

        let main = TestWindow.new(id: 1, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: main)
        let call = TestWindow.new(id: 2, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: call)

        // The main window still exists, so the call window stays the second window
        main.bind(to: Workspace.get(byName: "other").rootTilingContainer, adaptiveWeight: WEIGHT_AUTO, index: INDEX_BIND_LAST)
        await reevaluateOnWindowDetectedIfAppWindowIndexChanged()
        assertEquals(main.appWindowIndex, 1)
        assertEquals(call.appWindowIndex, 2)
        assertEquals(call.parent === workspace.floatingWindowsContainer, true)
    }

    @Test func testNoReevaluationWhenConfigDoesNotUseWindowAppIndex() async {
        let workspace = Workspace.get(byName: name)
        config.onWindowDetected = [
            WindowDetectedCallback(
                matcher: .command(parseCommand("test %{app-window-count} = 1").cmdOrDie),
                rawRun: parseCommand("layout tiling").cmdOrDie,
            ),
            WindowDetectedCallback(matcher: .command(.empty), rawRun: parseCommand("layout floating").cmdOrDie),
        ]

        let first = TestWindow.new(id: 1, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: first)
        let second = TestWindow.new(id: 2, parent: workspace.rootTilingContainer)
        await runOnWindowDetected(ifConventional: second)
        assertEquals(second.parent === workspace.floatingWindowsContainer, true)

        first.unbindFromParent()
        await reevaluateOnWindowDetectedIfAppWindowIndexChanged()
        assertEquals(second.parent === workspace.floatingWindowsContainer, true)
    }

    @Test func testDependsOnWindowAppIndex() {
        func callback(_ matcher: String, _ run: String = "layout floating") -> WindowDetectedCallback {
            WindowDetectedCallback(matcher: .command(parseCommand(matcher).cmdOrDie), rawRun: parseCommand(run).cmdOrDie)
        }
        assertEquals(callback("test %{window-app-index} = 1").dependsOnWindowAppIndex, true)
        assertEquals(callback("test %{app-bundle-id} = foo && test-not %{window-app-index} = 1").dependsOnWindowAppIndex, true)
        assertEquals(callback("true", "test %{window-app-index} = 1 && layout tiling").dependsOnWindowAppIndex, true)
        assertEquals(callback("test %{app-window-count} = 1").dependsOnWindowAppIndex, false)
    }
}

@MainActor
private let firstWindowTiledOthersFloating = [
    WindowDetectedCallback(
        matcher: .command(parseCommand("test %{app-bundle-id} = bobko.AeroSpace.test-app && test %{window-app-index} = 1").cmdOrDie),
        rawRun: parseCommand("layout tiling").cmdOrDie,
    ),
    WindowDetectedCallback(
        matcher: .command(.empty), // true
        rawRun: parseCommand("layout floating").cmdOrDie,
    ),
]
