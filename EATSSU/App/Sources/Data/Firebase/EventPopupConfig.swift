//
//  EventPopupConfig.swift
//  EATSSU
//
//  Created by 황상환 on 12/30/26.
//

import Foundation

/// 홈 이벤트 팝업(설문 등) 설정. Remote Config의 JSON 값 하나로 받아, 앱 업데이트 없이 문구·링크·기간·재노출 정책을 바꾼다
///
/// `id`를 바꾸면 새 이벤트로 보고 이전 이벤트의 노출 기록(참여·닫기)을 쓰지 않는다
struct EventPopupConfig: Decodable, Equatable {
    let enabled: Bool
    let id: String
    let title: String
    let message: String
    /// 링크로 이동하는 버튼 문구 (예: 참여하기)
    let confirmTitle: String
    /// 팝업을 닫는 버튼 문구 (예: 닫기)
    let cancelTitle: String
    let url: URL
    /// 없으면 바로 노출
    let startAt: Date?
    /// 이 시각이 지나면 무조건 미노출. 받아 둔 설정이 오래돼도(오프라인 등) 기간이 끝나면 뜨지 않도록 필수로 둔다
    let endAt: Date
    /// 닫기 후 다시 띄우지 않는 시간
    let snoozeHours: Double
    /// 닫기를 이 횟수만큼 누르면 영구 미노출
    let maxDismissCount: Int

    /// Remote Config 문자열 값(JSON)을 해석한다. 형식이 틀리거나 링크가 http(s)가 아니면 nil
    static func decode(from data: Data) -> EventPopupConfig? {
        // 콘솔에 키가 없으면 빈 값이 온다. 이벤트가 없는 평소 상태라 실패 로그를 남기지 않는다
        guard !data.isEmpty else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let config = try decoder.decode(EventPopupConfig.self, from: data)
            guard let scheme = config.url.scheme?.lowercased(), ["http", "https"].contains(scheme) else { return nil }
            return config
        } catch {
            #if DEBUG
                print("[EventPopup] 설정 해석 실패: \(error)")
            #endif
            return nil
        }
    }

    /// 노출 조건: 켜져 있고 기간 안이며, 참여하지 않았고, 닫기 횟수가 남았고, 마지막으로 닫은 뒤 snoozeHours가 지났을 때
    func shouldShow(record: EventPopupRecord, now: Date) -> Bool {
        guard enabled else { return false }
        if let startAt, now < startAt { return false }
        guard now <= endAt else { return false }
        guard !record.hasConfirmed else { return false }
        guard record.dismissCount < maxDismissCount else { return false }
        if let lastDismissedAt = record.lastDismissedAt,
           now.timeIntervalSince(lastDismissedAt) < snoozeHours * 3600 {
            return false
        }
        return true
    }
}

/// 이벤트 id별 노출 기록
struct EventPopupRecord: Codable, Equatable {
    var hasConfirmed = false
    var dismissCount = 0
    var lastDismissedAt: Date?

    mutating func recordConfirm() {
        hasConfirmed = true
    }

    mutating func recordDismiss(at date: Date) {
        dismissCount += 1
        lastDismissedAt = date
    }
}

/// 이벤트 id별 노출 기록을 UserDefaults에 저장한다
struct EventPopupRecordStore {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func record(for id: String) -> EventPopupRecord {
        guard let data = defaults.data(forKey: key(for: id)),
              let record = try? JSONDecoder().decode(EventPopupRecord.self, from: data) else {
            return EventPopupRecord()
        }
        return record
    }

    func update(id: String, _ change: (inout EventPopupRecord) -> Void) {
        var record = record(for: id)
        change(&record)
        guard let data = try? JSONEncoder().encode(record) else { return }
        defaults.set(data, forKey: key(for: id))
    }

    private func key(for id: String) -> String {
        "EventPopup.record.\(id)"
    }
}
