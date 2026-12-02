import Common

extension AbstractApp {
    /// Existing windows of the app, ordered by appearance (creation). Minimized windows keep their position.
    /// Windows that AeroSpace doesn't tile by default (dialogs, popups), background tabs
    /// and windows of other macOS Spaces are excluded.
    @MainActor var windowsByAppearance: [Window] {
        (Workspace.all.flatMap { $0.allLeafWindowsRecursive } + macosMinimizedWindowsContainer.allLeafWindowsRecursive)
            .filter { $0.app.pid == pid && $0.lifeStatus.isInhabited && $0.axWindowType == .window }
            .sorted { $0.appearanceOrder < $1.appearanceOrder }
    }
}

extension Window {
    /// 1-based position of the window among ``AbstractApp/windowsByAppearance``.
    /// 0 if the window isn't counted there (e.g. it's a dialog)
    @MainActor var appWindowIndex: Int {
        app.windowsByAppearance.firstIndex(where: { $0 === self }).map { $0 + 1 } ?? 0
    }
}

/// `%{window-app-index}` of a window changes when the earlier windows of the same app are closed.
/// Re-run on-window-detected callbacks for such windows,
/// so that they follow the rules for their new position.
/// E.g. the app shows a splash screen (index 1), then the main window (index 2), then closes the splash screen.
/// The main window becomes index 1 and gets the rules of the first window.
@MainActor
func reevaluateOnWindowDetectedIfAppWindowIndexChanged() async {
    guard config.onWindowDetected.contains(where: \.dependsOnWindowAppIndex) else { return }
    // Minimized windows are skipped. If their index changes, the callbacks are re-run once they are unminimized
    let windows = Workspace.all
        .flatMap { $0.allLeafWindowsRecursive }
        .filter { $0.lifeStatus.isInhabited }
        .sorted { $0.appearanceOrder < $1.appearanceOrder }
    for window in windows {
        let index = window.appWindowIndex
        switch window.lastEvaluatedAppWindowIndex {
            case nil: // Callbacks were never run for the window (e.g. restored from the closed windows cache)
                window.lastEvaluatedAppWindowIndex = index
            case index: break
            case _?:
                _ = await runOnWindowDetectedCallbacks(.defaultEnv, CmdIoImpl.emptyStdinIgnoringOut, window)
        }
    }
}

extension WindowDetectedCallback {
    var dependsOnWindowAppIndex: Bool {
        let matcherDepends = switch matcher {
            case .command(let command): command.usesWindowAppIndex
            case .legacy: false
        }
        return matcherDepends || run.usesWindowAppIndex
    }
}

extension Shell<any Command> {
    fileprivate var usesWindowAppIndex: Bool {
        switch self {
            case .empty: false
            case .cmd(let cmd):
                switch cmd {
                    case let cmd as TestCommand: cmd.args.lhs.val == .window(.windowAppIndex)
                    case let cmd as TestNotCommand: cmd.args.testArgs.lhs.val == .window(.windowAppIndex)
                    default: false
                }
            case .pipe(let it), .and(let it), .or(let it), .seq(let it): it.contains { $0.usesWindowAppIndex }
        }
    }
}
