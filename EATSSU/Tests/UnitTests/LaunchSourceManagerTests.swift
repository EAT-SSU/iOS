//
//  LaunchSourceManagerTests.swift
//  EATSSUUnitTests
//

import XCTest

@testable import EATSSU_DEV

final class LaunchSourceManagerTests: XCTestCase {
    func test_최초_활성화에서만_실행_경로와_앱_언어를_기록한다() {
        let language = AppLanguageSandbox()
        defer { language.restore() }
        language.set(.vietnamese)

        var launches: [[String: String]] = []
        let manager = LaunchSourceManager { name, parameters in
            XCTAssertEqual(name, "app_launch")
            launches.append(parameters as? [String: String] ?? [:])
        }

        manager.logIfNeeded()
        // 권한 팝업을 닫아 다시 활성화되거나 잠시 백그라운드에 다녀와도 같은 세션이다.
        manager.logIfNeeded()
        manager.appDidEnterBackground()
        manager.logIfNeeded()

        XCTAssertEqual(launches, [["launch_path": "icon", "app_locale": "vi"]])
    }

    func test_같은_경로로_다시_진입해도_실제_진입마다_한_번씩_기록한다() {
        var paths: [String] = []
        let manager = LaunchSourceManager { _, parameters in
            paths.append(parameters?["launch_path"] as? String ?? "")
        }

        for source in [LaunchSource.widget, .widget, .localNotification, .remoteNotification] {
            manager.setSource(source)
            manager.logIfNeeded()
            manager.setSource(source)
            manager.logIfNeeded()
            manager.appDidEnterBackground()
            XCTAssertEqual(manager.source, .icon)
        }

        XCTAssertEqual(paths, ["widget", "widget", "local_notification", "remote_notification"])
    }
}
