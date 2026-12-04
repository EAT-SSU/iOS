//
//  GoodPriceDetailSheetViewController.swift
//  EATSSU
//
//  Created by 황상환 on 8/23/26.
//

import UIKit

import Kingfisher
import SnapKit

import EATSSUDesign

/// 착한가격업소 마커 선택 시 업소명/업종/주소/대표메뉴/가격/대표이미지를 보여주는 바텀시트
/// 하단에 카카오맵/네이버지도 이동 버튼 제공 (서버 URL이 없어 카카오 로컬 검색 → 폴백 경로로 연결)
final class GoodPriceDetailSheetViewController: BaseViewController {

    // MARK: - Constants

    private enum Layout {
        static let horizontalInset: CGFloat = 24
        static let imageSize: CGFloat = 120
    }

    // MARK: - Properties

    private let store: GoodPriceStoreDTO
    private var mapAppLauncher: MapAppLauncher

    // MARK: - UI Components

    private let storeNameLabel = UILabel()
    private let categoryStackView = UIStackView()
    private let categoryIconImageView = UIImageView()
    private let categoryTextLabel = UILabel()
    private let addressLabel = UILabel()
    private let menuLabel = UILabel()
    private let textStackView = UIStackView()
    private let storeImageView = UIImageView()
    private let mapAppButtonBar = MapAppButtonBar()

    // MARK: - Init

    init(store: GoodPriceStoreDTO) {
        self.store = store
        // 지도 URL은 상세 응답에만 있어, 상세 로드 전까지는 상호명 + 좌표 기반 검색으로 연결
        self.mapAppLauncher = MapAppLauncher(destination: .init(
            name: store.storeName,
            latitude: store.latitude,
            longitude: store.longitude
        ))
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - View Setup

    override func configureUI() {
        view.backgroundColor = .white

        storeNameLabel.font = .header2
        storeNameLabel.textColor = .label
        storeNameLabel.numberOfLines = 2

        categoryIconImageView.contentMode = .scaleAspectFit
        categoryIconImageView.snp.makeConstraints { $0.width.height.equalTo(18) }

        categoryTextLabel.font = .body2
        categoryTextLabel.textColor = .gray

        categoryStackView.axis = .horizontal
        categoryStackView.alignment = .center
        categoryStackView.spacing = 4
        categoryStackView.addArrangedSubview(categoryIconImageView)
        categoryStackView.addArrangedSubview(categoryTextLabel)

        addressLabel.font = .subtitle2
        addressLabel.textColor = .label
        addressLabel.numberOfLines = 0

        menuLabel.font = .body3
        menuLabel.textColor = .gray700
        menuLabel.numberOfLines = 0

        textStackView.axis = .vertical
        textStackView.alignment = .leading
        textStackView.spacing = 6
        textStackView.addArrangedSubview(storeNameLabel)
        textStackView.addArrangedSubview(categoryStackView)
        textStackView.setCustomSpacing(16, after: categoryStackView)
        textStackView.addArrangedSubview(addressLabel)
        textStackView.addArrangedSubview(menuLabel)

        storeImageView.contentMode = .scaleAspectFill
        storeImageView.clipsToBounds = true
        storeImageView.layer.cornerRadius = 8
        storeImageView.backgroundColor = .gray300

        mapAppButtonBar.onKakaoMapTap = { [weak self] in self?.mapAppLauncher.openKakaoMap() }
        mapAppButtonBar.onNaverMapTap = { [weak self] in self?.mapAppLauncher.openNaverMap() }

        view.addSubviews(textStackView, storeImageView, mapAppButtonBar)
    }

    override func setLayout() {
        storeImageView.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide).offset(20)
            $0.trailing.equalToSuperview().inset(Layout.horizontalInset)
            $0.width.height.equalTo(Layout.imageSize)
        }

        textStackView.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide).offset(20)
            $0.leading.equalToSuperview().inset(Layout.horizontalInset)
            $0.trailing.equalTo(storeImageView.snp.leading).offset(-16)
        }

        // 시트 높이가 내용보다 커져도(iOS 15 large 등) 버튼 바가 시트 하단에 붙어있도록 bottom 고정
        mapAppButtonBar.snp.makeConstraints {
            $0.top.greaterThanOrEqualTo(textStackView.snp.bottom).offset(MapAppButtonBar.Layout.topSpacing)
            $0.top.greaterThanOrEqualTo(storeImageView.snp.bottom).offset(MapAppButtonBar.Layout.topSpacing)
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(MapAppButtonBar.Layout.bottomInset)
        }
    }

    // MARK: - Life Cycle

    override func viewDidLoad() {
        super.viewDidLoad()
        configureBasicInfo()
        fetchDetail()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(screenID: FirebaseScreenID.Map.map4)
    }

    /// 시트에 붙어 너비가 확정되거나 상세 응답으로 내용이 바뀌면 시트 높이를 다시 맞춘다
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updatePreferredSheetHeight()
    }

    // MARK: - Data

    /// 목록 API에 있는 정보(업소명/업종)는 상세 응답 전에 먼저 표시
    private func configureBasicInfo() {
        storeNameLabel.text = store.storeName
        categoryIconImageView.image = MainMapViewController.goodPriceIcon(for: store.category)
        categoryTextLabel.text = GoodPriceCategory(serverValue: store.category)?.title ?? store.category
    }

    private func fetchDetail() {
        NetworkService.shared.request(
            GoodPriceStoreRouter.getStoreDetail(id: store.id),
            responseType: GoodPriceStoreDetailDTO.self,
            useAuth: false
        ) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let detail):
                self.applyDetail(detail)
            case .failure(let error):
                print("착한가격업소 상세 조회 실패: \(error.localizedDescription)")
                // 시트가 지도 위에 떠 있으므로 토스트는 시트 자신의 view에 띄운다
                self.showToast(message: TextLiteral.Map.storeLoadFailed, type: .danger)
            }
        }
    }

    private func applyDetail(_ detail: GoodPriceStoreDetailDTO) {
        storeNameLabel.text = detail.storeName
        addressLabel.text = detail.roadAddress
        addressLabel.isHidden = (detail.roadAddress ?? "").isEmpty

        menuLabel.text = Self.menuText(menu: detail.mainMenu, price: detail.price)
        menuLabel.isHidden = menuLabel.text == nil

        // 상세 응답의 지도 URL로 런처 교체. URL이 없는 지도 버튼은 비활성 처리한다
        let kakaoMapUrl = Self.nonEmpty(detail.kakaoMapUrl)
        let naverMapUrl = Self.nonEmpty(detail.naverMapUrl)
        mapAppLauncher = MapAppLauncher(destination: .init(
            name: detail.storeName,
            latitude: store.latitude,
            longitude: store.longitude,
            kakaoMapUrl: kakaoMapUrl,
            naverMapUrl: naverMapUrl
        ))
        mapAppButtonBar.setKakaoMapEnabled(kakaoMapUrl != nil)
        mapAppButtonBar.setNaverMapEnabled(naverMapUrl != nil)

        if let imageUrl = Self.nonEmpty(detail.imageUrl) {
            storeImageView.contentMode = .scaleAspectFill
            storeImageView.kfSetImage(url: imageUrl)
        } else {
            // 이미지가 없는 업소는 카테고리 아이콘을 회색으로 중앙에 표시
            storeImageView.contentMode = .center
            storeImageView.tintColor = .gray400
            storeImageView.image = MainMapViewController.goodPriceIcon(for: detail.category)
                .withRenderingMode(.alwaysTemplate)
        }
        // 주소·메뉴 표시 여부가 바뀌면 다음 레이아웃(viewDidLayoutSubviews)에서 시트 높이가 다시 맞춰진다
    }

    /// 빈 문자열을 nil로 정규화
    private static func nonEmpty(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    /// "메뉴명 가격원" 형태로 조합. 둘 다 없으면 nil
    private static func menuText(menu: String?, price: Int?) -> String? {
        let menuPart = menu?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let pricePart: String
        if let price {
            pricePart = TextLiteral.Map.priceWon(price.formattedWithCommas)
        } else {
            pricePart = ""
        }

        let joined = [menuPart, pricePart].filter { !$0.isEmpty }.joined(separator: " ")
        return joined.isEmpty ? nil : joined
    }

    // MARK: - Sheet Height

    /// 커스텀 detent가 돌려줄 시트 높이
    ///
    /// detent resolver 안에서 레이아웃을 돌리면 UIKit의 detent 계산이 다시 시작돼 앱이 종료된다(EXC_BREAKPOINT).
    /// 그래서 높이는 레이아웃이 끝난 뒤(`viewDidLayoutSubviews`) 계산해 두고, resolver는 이 값만 읽는다
    private(set) var preferredSheetHeight: CGFloat = 0

    /// 표시 전에 첫 높이를 잡아 둔다. 시트 표시 전이라 detent 계산 중이 아니므로 레이아웃을 돌려도 안전하다
    /// (아직 시트에 붙기 전이라 너비는 표시 후 레이아웃에서 다시 맞춰진다)
    func preparePreferredSheetHeight() {
        loadViewIfNeeded()
        view.layoutIfNeeded()
    }

    /// 텍스트/이미지 중 더 큰 쪽 기준으로 계산한다. 버튼 바는 시트 하단에 고정이므로 컨텐츠 높이 기준이다.
    /// 값이 바뀌었으면 레이아웃이 끝난 다음 runloop에서 detent를 다시 계산하게 한다
    private func updatePreferredSheetHeight() {
        let contentBottom = max(textStackView.frame.maxY, storeImageView.frame.maxY)
        let height = contentBottom + MapAppButtonBar.Layout.totalArea + sheetBottomInset
        guard abs(height - preferredSheetHeight) > 0.5 else { return }
        preferredSheetHeight = height

        guard #available(iOS 16.0, *), presentingViewController != nil else { return }
        DispatchQueue.main.async { [weak self] in
            // 예약한 사이 시트가 닫히는 중이면 건드리지 않는다
            guard let self, self.presentingViewController != nil, !self.isBeingDismissed,
                  let sheet = self.sheetPresentationController else { return }
            sheet.animateChanges { sheet.invalidateDetents() }
        }
    }

    /// 시트 하단 safe area. 시트 view의 safe area는 끄는 동안 바뀔 수 있어(그러면 드래그 중에 높이가 다시 계산된다)
    /// 창 기준 값을 쓴다. 표시 전에는 아직 창에 붙기 전이라 앱의 key window 값을 쓴다
    private var sheetBottomInset: CGFloat {
        let window = view.window ?? UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        return window?.safeAreaInsets.bottom ?? 0
    }
}
