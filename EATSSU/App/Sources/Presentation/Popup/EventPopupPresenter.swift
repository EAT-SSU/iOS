//
//  EventPopupPresenter.swift
//  EATSSU
//
//  Created by 황상환 on 12/30/26.
//

import UIKit

/// 홈 이벤트 팝업을 Remote Config 설정과 이벤트별 노출 기록에 따라 띄운다
///
/// "접속"은 앱 실행과 백그라운드에서 돌아온 경우를 모두 뜻하며, 접속마다 한 번만 확인한다
/// 로그인한 사용자에게만 띄우고, 가입·로그인 직후 접속은 건너뛰므로 설치 후 첫 실행에는 뜨지 않는다
enum EventPopupPresenter {

    /// 이번 접속에서 이미 확인했는지. 탭바가 다시 나타나도(모달 닫힘·언어 변경 등) 같은 접속에서는 다시 띄우지 않는다
    private static var hasCheckedThisVisit = false

    /// 백그라운드로 나가면 다음 접속에서 다시 확인하도록 초기화한다
    static func appDidEnterBackground() {
        hasCheckedThisVisit = false
    }

    /// 이번 접속은 확인하지 않고 넘긴다 (예: 가입 직후 알림 허용 안내를 먼저 보여줄 때)
    static func skipThisVisit() {
        hasCheckedThisVisit = true
    }

    static func presentIfNeeded(on tabBar: CustomTabBarContainerController,
                                store: EventPopupRecordStore = EventPopupRecordStore()) {
        // 로그인한 사용자에게만 띄운다 (설치 직후 둘러보기 중인 비로그인 사용자 제외)
        guard TokenStore.hasAccessToken, !hasCheckedThisVisit else { return }
        hasCheckedThisVisit = true
        // 다른 다이얼로그나 모달이 떠 있으면 겹치지 않게 이번 접속은 건너뛴다.
        // 설정을 받는 동안 닫혀도 띄우지 않도록 요청 전에 확인하고, 그사이 새로 떴을 수 있어 응답 후에도 확인한다
        guard !isShowingOtherUI(on: tabBar) else { return }

        FirebaseRemoteConfig.shared.fetchEventPopup { [weak tabBar] config in
            guard let tabBar, let config,
                  config.shouldShow(record: store.record(for: config.id), now: Date()),
                  !isShowingOtherUI(on: tabBar) else { return }

            tabBar.showDialog(
                title: config.title,
                message: config.message,
                cancelButtonTitle: config.cancelTitle,
                confirmButtonTitle: config.confirmTitle,
                cancelAction: {
                    store.update(id: config.id) { $0.recordDismiss(at: Date()) }
                },
                confirmAction: {
                    store.update(id: config.id) { $0.recordConfirm() }
                    UIApplication.shared.open(config.url)
                }
            )
        }
    }

    private static func isShowingOtherUI(on tabBar: CustomTabBarContainerController) -> Bool {
        tabBar.presentedViewController != nil
            || tabBar.view.subviews.contains(where: { $0 is EATSSUDialogView })
    }
}
