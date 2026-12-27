import XCTest

final class WanzaiSnapshotUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    @MainActor
    private func snap(_ name: String) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.75))
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func tapTab(_ title: String, in app: XCUIApplication) -> Bool {
        let inTabBar = app.tabBars.buttons[title]
        if inTabBar.waitForExistence(timeout: 3) {
            inTabBar.tap()
            return true
        }
        let fallback = app.buttons[title].firstMatch
        if fallback.waitForExistence(timeout: 2) {
            fallback.tap()
            return true
        }
        return false
    }

    @MainActor
    private func tapBack(in app: XCUIApplication) {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.waitForExistence(timeout: 3) && back.isHittable {
            back.tap()
        }
    }

    @MainActor
    private func launchChineseApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        return app
    }

    @MainActor
    private func tapSegment(_ title: String, in app: XCUIApplication) -> Bool {
        let seg = app.segmentedControls.buttons[title]
        if seg.waitForExistence(timeout: 3) {
            seg.tap()
            return true
        }
        let btn = app.buttons[title].firstMatch
        if btn.waitForExistence(timeout: 2) {
            btn.tap()
            return true
        }
        return false
    }

    @MainActor
    func testCaptureLightModeWalkthrough() throws {
        let app = launchChineseApp()

        // 01: Home (Light Mode Liquid Glass)
        _ = app.staticTexts["此刻"].waitForExistence(timeout: 10)
        snap("01-home-light")

        // 02: Home Status Orb (long-press to reveal real status popover)
        let orb = app.descendants(matching: .any)["首页状态球"].firstMatch
        if orb.waitForExistence(timeout: 3) {
            orb.press(forDuration: 0.8)
            snap("02-home-ball-status")
            orb.tap()
        }

        // 03: Unified Search (0ms pinyin initial query `sjjg`)
        let searchButton = app.buttons["搜索"].firstMatch
        if searchButton.waitForExistence(timeout: 3) {
            searchButton.tap()
            let chip = app.buttons["sjjg"].firstMatch
            if chip.waitForExistence(timeout: 4) {
                chip.tap()
            }
            snap("03-search-sjjg")
            let close = app.buttons["关闭"].firstMatch
            if close.waitForExistence(timeout: 3) {
                close.tap()
            }
        }

        // 04: Todo Board zoom card
        let todoCard = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "待办")).firstMatch
        if todoCard.waitForExistence(timeout: 3) {
            todoCard.tap()
            _ = app.navigationBars["待办看板"].waitForExistence(timeout: 4)
            snap("04-todo-board")
            tapBack(in: app)
        }

        // 05-06: Timetable (Monday populated day & Full Week)
        if tapTab("课表", in: app) {
            let monday = app.buttons["周一"].firstMatch
            if monday.waitForExistence(timeout: 3) {
                monday.tap()
            }
            snap("05-timetable-day")
            if tapSegment("整周", in: app) {
                snap("06-timetable-week")
            }
        }

        // 07-08: Notify (Broadcast & Messages)
        if tapTab("通知", in: app) {
            snap("07-notify-broadcast")
            if tapSegment("消息", in: app) {
                snap("08-notify-messages")
            }
        }

        // 09: Apps Hub
        if tapTab("应用", in: app) {
            snap("09-apps-hub")
        }

        // 10-12: Settings, Quick Actions Editor & Appearance Preview
        if tapTab("首页", in: app) {
            let settingsButton = app.buttons["设置"].firstMatch
            if settingsButton.waitForExistence(timeout: 4) {
                settingsButton.tap()
                _ = app.navigationBars["设置"].waitForExistence(timeout: 4)
                snap("10-settings")

                let quickEntry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "首页快捷入口")).firstMatch
                if quickEntry.waitForExistence(timeout: 3) {
                    quickEntry.tap()
                    snap("11-quick-actions-editor")
                    tapBack(in: app)
                }

                let appearance = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "外观预览与说明")).firstMatch
                if appearance.waitForExistence(timeout: 3) {
                    appearance.tap()
                    snap("12-appearance-preview")
                    tapBack(in: app)
                }

                let done = app.buttons["完成"].firstMatch
                if done.waitForExistence(timeout: 3) {
                    done.tap()
                }
            }
        }
    }

    @MainActor
    func testCaptureDarkModeKeyScreens() throws {
        let app = launchChineseApp()
        _ = app.staticTexts["此刻"].waitForExistence(timeout: 10)
        snap("13-home-dark")

        if tapTab("课表", in: app) {
            let monday = app.buttons["周一"].firstMatch
            if monday.waitForExistence(timeout: 3) {
                monday.tap()
            }
            snap("14-timetable-dark")
        }
        if tapTab("通知", in: app) {
            snap("15-notify-dark")
        }
        if tapTab("应用", in: app) {
            snap("16-apps-dark")
        }
    }
}
