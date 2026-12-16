//
//  LaunchSourceManager.swift
//  EATSSU
//
//  Created by 황상환 on 3/23/25.
//

import UIKit

enum LaunchSource: String {
    case icon
    case localNotification = "local_notification"
    case remoteNotification = "remote_notification"
    case widget
}

final class LaunchSourceManager {
    static let shared = LaunchSourceManager(logEvent: AnalyticsService.logEvent)

    private(set) var source: LaunchSource = .icon
    private var hasLogged = false
    private var backgroundEntryTime: Date?
    private let newSessionThreshold: TimeInterval = 300

    private let logEvent: (String, [String: Any]?) -> Void

    init(logEvent: @escaping (String, [String: Any]?) -> Void) {
        self.logEvent = logEvent
    }

    /// 앱 실행 소스를 설정합니다
    /// - Parameter source: 설정할 실행 소스
    func setSource(_ source: LaunchSource) {
        print("소스 설정 시도: \(source.rawValue) (현재 소스: \(self.source.rawValue), 로깅 상태: \(hasLogged))")

        // 알림, 위젯을 통해 실행된 경우, 항상 우선적으로 해당 소스로 설정
        // 명시적으로 설정된 실행 경로가 없을 경우 기본값은 .icon
        switch source {
        case .localNotification, .remoteNotification, .widget:
            let changed = self.source != source
            self.source = source
            if changed {
                hasLogged = false
            }
            return
        case .icon:
            self.source = source
            return
        }
    }

    /// 앱이 백그라운드로 갈 때 호출
    func appDidEnterBackground() {
        backgroundEntryTime = Date()
        // 다음 진입 경로가 따로 전달되지 않으면 이전 알림이나 위젯으로 집계하지 않는다.
        source = .icon
    }

    /// 새 세션인지 체크 - 앱이 백그라운드에서 일정 시간 이상 있었는지 확인
    /// - Returns: 새 세션 여부
    func checkNewSession() -> Bool {
        // 권한 팝업을 닫는 등 백그라운드 진입 없이 다시 활성화된 경우는 제외한다.
        guard let backgroundTime = backgroundEntryTime else { return !hasLogged }

        let timeDifference = Date().timeIntervalSince(backgroundTime)
        return timeDifference >= newSessionThreshold
    }

    /// 필요시 Firebase Analytics에 앱 실행 이벤트 로깅
    func logIfNeeded() {
        // 콜드 스타트이거나 백그라운드에서 오래 있었던 경우(새 세션)
        let isNewSession = checkNewSession()

        if isNewSession {
            // 이전에 로깅했던 상태 초기화 (새 세션이므로)
            hasLogged = false
            // 소스는 초기화하지 않음 - 이미 setSource에서 설정된 값 유지
        }

        // 아직 로깅하지 않았으면 로깅 수행
        if !hasLogged {
            logEvent("app_launch", [
                "launch_path": source.rawValue,
                "app_locale": AppLanguageManager.shared.currentLanguage.rawValue
            ])
            hasLogged = true

            print("App launch logged: \(source.rawValue) (New session: \(isNewSession))")
        }

        backgroundEntryTime = nil
    }
}
