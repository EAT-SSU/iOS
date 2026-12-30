//
//  CustomTabBarContainerController.swift
//  EATSSU-DEV
//
//  Created by 황상환 on 6/21/25.
//

import UIKit

import EATSSUDesign

import SnapKit

final class CustomTabBarContainerController: UITabBarController {

    // MARK: - Types

    private enum Tab: Int {
        case home = 0
        case map = 1
        case like = 2
        case myPage = 3

        /// 지도·찜·마이페이지는 로그인 필요
        var requiresLogin: Bool { self != .home }
    }

    // MARK: - Properties

    private lazy var tabViewControllers: [UIViewController] = [
        UINavigationController(rootViewController: HomeViewController()),
        UINavigationController(rootViewController: MainMapViewController()),
        UINavigationController(rootViewController: LikeViewController()),
        UINavigationController(rootViewController: MyPageViewController())
    ]

    // MARK: - Life Cycle

    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupTabBar()
        setupViewControllers()
        delegate = self
        // 로그인 상태의 모든 진입(앱 실행·로그인·가입·언어 변경 후 재구성)이 이 화면을 거치므로 여기서 서버 언어·푸시 토큰을 맞춘다
        ServerLanguageSync.sync()
        PushTokenManager.shared.sync()
        // 찜 여부로 11시 학식 알림 예약을 정하므로, 다른 기기에서 찜했거나 재설치한 경우도 반영되게 목록을 받아 둔다
        MenuFavoriteManager.shared.refresh { _ in }
        #if DEBUG
            // 개발용: dev 스웨거 Authorize에 붙여 넣을 수 있도록 로그인 토큰을 출력한다
            print("🔑 accessToken(개발용):", TokenStore.accessToken)
        #endif
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // 앱이 꺼진 상태에서 알림으로 실행된 경우, 스플래시·로그인을 거쳐 탭바가 나타난 뒤 이동한다
        PushRouter.shared.applyPendingRoute()
        // 가입(로그인) 직후에는 알림 허용 안내와 겹치지 않게 이벤트 팝업을 다음 접속으로 미룬다
        // presentWelcomeIfNeeded가 isPendingAfterLogin을 끄므로 그보다 먼저 확인한다
        if NotificationPermissionPrompt.isPendingAfterLogin {
            EventPopupPresenter.skipThisVisit()
        } else {
            EventPopupPresenter.presentIfNeeded(on: self)
        }
        // 가입(로그인) 직후 기기 알림 권한이 미결정이면 알림 허용 안내를 띄운다
        NotificationPermissionPrompt.presentWelcomeIfNeeded(on: self)
    }
    
    // MARK: - Setup
    
    private func setupTabBar() {
        tabBar.tintColor = EATSSUDesignAsset.Color.Main.primary.color
        tabBar.unselectedItemTintColor = .gray500
        
        let appearance = UITabBarAppearance()

        appearance.configureWithDefaultBackground()
        appearance.backgroundColor = .white
        
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
    }
    
    private func setupViewControllers() {
        let tabConfigurations: [(title: String, normal: UIImage, selected: UIImage, size: CGSize)] = [
            (TextLiteral.TabBar.meal, EATSSUDesignAsset.Images.tabMeal.image, EATSSUDesignAsset.Images.tabMealSelected.image, CGSize(width: 23, height: 23)),
            (TextLiteral.TabBar.map, EATSSUDesignAsset.Images.tabMap.image, EATSSUDesignAsset.Images.tabMapSelected.image, CGSize(width: 23, height: 23)),
            (TextLiteral.TabBar.like, Self.likeTabIcon(selected: false), Self.likeTabIcon(selected: true), CGSize(width: 23, height: 23)),
            (TextLiteral.TabBar.my, EATSSUDesignAsset.Images.tabMypage.image, EATSSUDesignAsset.Images.tabMypageSelected.image, CGSize(width: 44, height: 23))
        ]

        tabViewControllers.enumerated().forEach { index, navController in
            let config = tabConfigurations[index]
            let normalImage = config.normal.resized(to: config.size).withRenderingMode(.alwaysOriginal)
            let selectedImage = config.selected.resized(to: config.size).withRenderingMode(.alwaysOriginal)

            navController.tabBarItem = UITabBarItem(
                title: config.title,
                image: normalImage,
                selectedImage: selectedImage
            )
        }

        // 폰트 설정
        let normalAttributes: [NSAttributedString.Key: Any] = [
            .font: EATSSUDesignFontFamily.Pretendard.regular.font(size: 11),
            .foregroundColor: UIColor.gray500
        ]
        let selectedAttributes: [NSAttributedString.Key: Any] = [
            .font: EATSSUDesignFontFamily.Pretendard.bold.font(size: 11),
            .foregroundColor: EATSSUDesignAsset.Color.Main.primary.color
        ]

        tabViewControllers.forEach { nav in
            nav.tabBarItem.setTitleTextAttributes(normalAttributes, for: .normal)
            nav.tabBarItem.setTitleTextAttributes(selectedAttributes, for: .selected)
        }

        self.viewControllers = tabViewControllers
    }
    
    // MARK: - Public Interface
    
    /// 외부에서 탭 전환 요청 시 사용. 탭바 탭과 같은 로그인 조건을 적용한다
    /// - Returns: 실제로 전환됐으면 true. 로그인 필요로 막히면 알림만 띄우고 false
    @discardableResult
    public func setTab(index: Int) -> Bool {
        guard index < tabViewControllers.count, let tab = Tab(rawValue: index) else { return false }
        if tab.requiresLogin, !TokenStore.hasAccessToken {
            presentLoginAlert()
            return false
        }
        selectedIndex = index
        return true
    }

    /// 지도 탭 → 찜 탭(제휴 찜)으로 전환. 찜 화면의 뒤로가기로 지도 탭에 복귀할 수 있게 표시한다
    public func showLikedPartnerships(fromMap: Bool) {
        guard let likeVC = getNavController(at: Tab.like.rawValue)?.viewControllers.first as? LikeViewController else { return }
        likeVC.prepare(tab: .partnership, showsBackToMap: fromMap)
        setTab(index: Tab.like.rawValue)
    }

    /// 리뷰 화면 "오늘의 메뉴를 찜해보세요!" → 찜 탭(메뉴 찜)으로 전환해 해당 식당·시간대 카드를 펼친다
    public func showTodayMenuFavorite(slot: TodayMenuSlot) {
        guard let likeVC = getNavController(at: Tab.like.rawValue)?.viewControllers.first as? LikeViewController else { return }
        getNavController(at: Tab.like.rawValue)?.popToRootViewController(animated: false)
        likeVC.showTodayMenu(slot: slot)
        setTab(index: Tab.like.rawValue)
    }

    /// 찜 탭의 뒤로가기 → 지도 탭 복귀
    public func returnToMapTab() {
        setTab(index: Tab.map.rawValue)
    }

    /// 찜 목록에서 업체 선택 → 지도 탭으로 전환해 해당 업체 상세 시트를 띄운다
    public func showPartnershipDetailOnMap(_ store: PartnershipDTO) {
        guard let mapVC = getNavController(at: Tab.map.rawValue)?.viewControllers.first as? MainMapViewController else { return }
        getNavController(at: Tab.map.rawValue)?.popToRootViewController(animated: false)
        mapVC.showDetailFromLikes(store)
        setTab(index: Tab.map.rawValue)
    }
    
    /// 학식 알림 → 학식 탭의 해당 날짜·시간대로 이동 (상세 화면이 아니라 학식 탭 자체)
    public func showHomeMenu(on date: Date, mealTime: PushRoute.MealTime?) {
        guard let navController = getNavController(at: Tab.home.rawValue),
              let homeVC = navController.viewControllers.first as? HomeViewController else { return }
        // 알림 확인 중 떠 있던 시트·알럿·다이얼로그를 닫고, 학식 탭 위에 push된 화면도 정리한다
        presentedViewController?.dismiss(animated: false)
        view.subviews.filter { $0 is EATSSUDialogView }.forEach { $0.removeFromSuperview() }
        navController.popToRootViewController(animated: false)
        selectedIndex = Tab.home.rawValue
        homeVC.show(date: date, mealTimeIndex: mealTime?.tabIndex)
    }

    /// 특정 인덱스의 네비게이션 컨트롤러를 반환
    public func getNavController(at index: Int) -> UINavigationController? {
        guard index < tabViewControllers.count else { return nil }
        return tabViewControllers[index] as? UINavigationController
    }
    
    /// 공용 다이얼로그(팝업)를 표시하는 함수
    public func showDialog(
        title: String,
        message: String,
        cancelButtonTitle: String = TextLiteral.Common.cancelDark,
        confirmButtonTitle: String = TextLiteral.Common.confirm,
        cancelAction: (() -> Void)? = nil,
        confirmAction: @escaping () -> Void
    ) {
        let dialogView = EATSSUDialogView()

        dialogView.configure(title: title, message: message)
        dialogView.setButtonTitles(cancel: cancelButtonTitle, confirm: confirmButtonTitle)

        // 버튼은 dialogView가 소유하므로 액션에서 dialogView를 약하게 잡아야 닫힌 뒤 메모리에서 해제된다
        dialogView.cancelButton.addAction(UIAction { [weak dialogView] _ in
            cancelAction?()
            dialogView?.removeFromSuperview()
        }, for: .touchUpInside)

        dialogView.confirmButton.addAction(UIAction { [weak dialogView] _ in
            confirmAction()
            dialogView?.removeFromSuperview()
        }, for: .touchUpInside)
        
        self.view.addSubview(dialogView)
        dialogView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }
    
    
    /// 탭바를 숨기거나 표시합니다.
    /// - Parameters:
    ///   - hidden: true면 숨김, false면 표시
    ///   - animated: 애니메이션 여부
    public override func setTabBarHidden(_ hidden: Bool, animated: Bool) {
        // 이미 원하는 상태라면 종료
        if tabBar.isHidden == hidden, tabBar.alpha == (hidden ? 0 : 1) {
            return
        }
        
        let tabBarHeight = tabBar.frame.height
        let targetTransform: CGAffineTransform = hidden
        ? CGAffineTransform(translationX: 0, y: tabBarHeight)
        : .identity
        let targetAlpha: CGFloat = hidden ? 0 : 1
        
        // 표시로 전환 시에는 먼저 isHidden을 풀어야 애니메이션이 보임
        if !hidden { tabBar.isHidden = false }
        
        let animations = {
            self.tabBar.transform = targetTransform
            self.tabBar.alpha = targetAlpha
        }
        
        if animated {
            UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseInOut], animations: animations) { _ in
                // 숨김 전환 완료 후 isHidden 처리
                if hidden { self.tabBar.isHidden = true }
            }
        } else {
            animations()
            tabBar.isHidden = hidden
        }
    }
    
    // MARK: - Private Helpers
    
    /// 로그인 필요 시 알림창 표시
    private func presentLoginAlert() {
        let alert = UIAlertController(
            title: TextLiteral.Common.needLogin,
            message: TextLiteral.Common.askLogin,
            preferredStyle: .alert
        )

        let confirmAction = UIAlertAction(title: TextLiteral.Common.confirm, style: .default) { [weak self] _ in
            self?.navigateToLogin()
        }
        let cancelAction = UIAlertAction(title: TextLiteral.Common.cancel, style: .cancel)

        alert.addAction(confirmAction)
        alert.addAction(cancelAction)
        present(alert, animated: true)
    }

    /// 찜 탭 아이콘: 템플릿 하트를 탭바 색으로 칠해 다른 탭과 같은 원본 렌더링 방식으로 맞춘다
    private static func likeTabIcon(selected: Bool) -> UIImage {
        let image = selected ? EATSSUDesignAsset.Images.icLikeFilled.image : EATSSUDesignAsset.Images.icLikeLine.image
        let color: UIColor = selected ? EATSSUDesignAsset.Color.Main.primary.color : .gray500
        return image.withTintColor(color, renderingMode: .alwaysOriginal)
    }

    /// 로그인 화면으로 전환
    private func navigateToLogin() {
        let loginVC = LoginViewController()
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let sceneDelegate = windowScene.delegate as? SceneDelegate,
           let window = sceneDelegate.window {
            // 신규 가입자는 로그인 화면에서 닉네임 설정으로 push되므로 네비게이션으로 감싼다
            window.replaceRootViewController(UINavigationController(rootViewController: loginVC))
        }
    }
}

// MARK: - UITabBarControllerDelegate

extension CustomTabBarContainerController: UITabBarControllerDelegate {
    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        guard let index = tabViewControllers.firstIndex(of: viewController),
              let selectedTab = Tab(rawValue: index) else {
            return true
        }
        
        if selectedTab.requiresLogin, !TokenStore.hasAccessToken {
            presentLoginAlert()
            return false
        }
        
        // 지도 탭 클릭 시 Firebase 이벤트 호출 (로그인된 상태에서만)
        if selectedTab == .map {
            let userInfo = UserInfoManager.shared.getCurrentUserInfo()
            let mapVC = (viewController as? UINavigationController)?.viewControllers.first as? MainMapViewController
            MapAnalyticsManager.shared.logClickMap(
                collegeId: userInfo?.collegeId,
                majorId: userInfo?.departmentId,
                isFestival: mapVC?.isShowingFestival ?? false
            )
        }
        
        // 다른 탭에서 찜 탭으로 오면 메뉴 찜부터 보여준다 (지도의 플로팅 하트는 showLikedPartnerships로 따로 진입)
        // 제휴 찜 편집처럼 위에 push된 화면이 남아 있으면 그 흐름을 유지한다
        if selectedTab == .like, index != selectedIndex,
           let navController = viewController as? UINavigationController,
           navController.viewControllers.count == 1,
           let likeVC = navController.viewControllers.first as? LikeViewController {
            likeVC.prepare(tab: .menu, showsBackToMap: false)
        }

        // 같은 탭 다시 클릭 시 처리
        if let navController = viewController as? UINavigationController, index == selectedIndex {
            switch selectedTab {
            case .home:
                if let homeVC = navController.viewControllers.first as? HomeViewController {
                    homeVC.resetToToday()
                }
            case .map:
                if let mapVC = navController.viewControllers.first as? MainMapViewController {
                    mapVC.reloadContent()
                }
            case .like:
                if let likeVC = navController.viewControllers.first as? LikeViewController {
                    likeVC.reloadContent()
                }
            case .myPage:
                break
            }
        }
        
        return true
    }
}

extension UIImage {
    func resized(to size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            self.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
