//
//  EventPopupConfigTests.swift
//  EATSSUUnitTests
//

import XCTest

@testable import EATSSU_DEV

final class EventPopupConfigTests: XCTestCase {

    private let start = ISO8601DateFormatter().date(from: "2027-01-05T00:00:00+09:00")!
    private let end = ISO8601DateFormatter().date(from: "2027-01-19T23:59:59+09:00")!

    private func makeConfig(enabled: Bool = true, startAt: Date? = nil) -> EventPopupConfig {
        let json = """
        {
          "enabled": \(enabled),
          "id": "2027_survey",
          "title": "커피 쿠폰 받아 갈 사람?",
          "message": "설문 참여하고 커피 쿠폰까지 받아가세요",
          "confirmTitle": "참여하기",
          "cancelTitle": "닫기",
          "url": "https://example.com/survey",
          \(startAt.map { "\"startAt\": \"\(ISO8601DateFormatter().string(from: $0))\"," } ?? "")
          "endAt": "2027-01-19T23:59:59+09:00",
          "snoozeHours": 48,
          "maxDismissCount": 2
        }
        """
        return EventPopupConfig.decode(from: Data(json.utf8))!
    }

    // MARK: - 해석

    func test_시간대가_있는_ISO8601_기간을_해석한다() {
        let config = makeConfig(startAt: start)
        XCTAssertEqual(config.startAt, start)
        XCTAssertEqual(config.endAt, end)
        XCTAssertEqual(config.snoozeHours, 48)
        XCTAssertEqual(config.maxDismissCount, 2)
    }

    func test_링크가_http가_아니거나_필수값이_없으면_nil() {
        let badScheme = #"{"enabled":true,"id":"a","title":"t","message":"m","confirmTitle":"c","cancelTitle":"x","url":"javascript:alert(1)","endAt":"2027-01-19T23:59:59+09:00","snoozeHours":48,"maxDismissCount":2}"#
        let missingEnd = #"{"enabled":true,"id":"a","title":"t","message":"m","confirmTitle":"c","cancelTitle":"x","url":"https://a.com"}"#
        XCTAssertNil(EventPopupConfig.decode(from: Data(badScheme.utf8)))
        XCTAssertNil(EventPopupConfig.decode(from: Data(missingEnd.utf8)))
        XCTAssertNil(EventPopupConfig.decode(from: Data()))
    }

    // MARK: - 노출 정책

    func test_최초_접속시_노출된다() {
        XCTAssertTrue(makeConfig().shouldShow(record: EventPopupRecord(), now: start))
    }

    func test_참여하기를_누르면_영구_미노출() {
        var record = EventPopupRecord()
        record.recordConfirm()
        XCTAssertFalse(makeConfig().shouldShow(record: record, now: start))
    }

    func test_첫_닫기_후_48시간_동안_미노출이고_지나면_다시_노출된다() {
        let config = makeConfig()
        var record = EventPopupRecord()
        record.recordDismiss(at: start)

        XCTAssertFalse(config.shouldShow(record: record, now: start.addingTimeInterval(47 * 3600)))
        XCTAssertTrue(config.shouldShow(record: record, now: start.addingTimeInterval(48 * 3600)))
    }

    func test_두번째_닫기_후_영구_미노출() {
        var record = EventPopupRecord()
        record.recordDismiss(at: start)
        record.recordDismiss(at: start.addingTimeInterval(48 * 3600))

        XCTAssertFalse(makeConfig().shouldShow(record: record, now: start.addingTimeInterval(200 * 3600)))
    }

    func test_기간_밖이거나_꺼져_있으면_미노출() {
        let config = makeConfig(startAt: start)
        XCTAssertFalse(config.shouldShow(record: EventPopupRecord(), now: start.addingTimeInterval(-1)))
        XCTAssertTrue(config.shouldShow(record: EventPopupRecord(), now: end))
        XCTAssertFalse(config.shouldShow(record: EventPopupRecord(), now: end.addingTimeInterval(1)))
        XCTAssertFalse(makeConfig(enabled: false).shouldShow(record: EventPopupRecord(), now: start))
    }

    // MARK: - 기록 저장

    func test_기록은_이벤트_id별로_따로_저장된다() {
        let suiteName = "EventPopupConfigTests"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = EventPopupRecordStore(defaults: defaults)

        store.update(id: "old_survey") { $0.recordConfirm() }
        store.update(id: "old_survey") { $0.recordDismiss(at: start) }

        let old = store.record(for: "old_survey")
        XCTAssertTrue(old.hasConfirmed)
        XCTAssertEqual(old.dismissCount, 1)
        XCTAssertEqual(store.record(for: "new_survey"), EventPopupRecord())
    }
}
