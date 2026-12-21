//
//  ProvisionViewController.swift
//  EatSSU-iOS
//
//  Created by 최지우 on 11/19/23.
//

// Swift Module
import UIKit
import WebKit

// External Module
import SnapKit

final class ProvisionViewController: BaseViewController {
    override var shouldHideTabBar: Bool { true }
    // MARK: - Properties

    var navigationTitle = TextLiteral.MyPage.defaultTerms
    private let screenID: String

    // MARK: - UI Components

    let provisionView: ProvisionView!

    // MARK: - Life Cycles

    // MARK: - Initalizer

    init(agreementType: AgreementType) {
        switch agreementType {
        case .termsOfService:
            screenID = FirebaseScreenID.External.terms
        case .privacyPolicy:
            screenID = FirebaseScreenID.External.privacyPolicy
        }
        provisionView = ProvisionView(agreementType: agreementType)

        super.init(nibName: nil, bundle: nil)
    }

    init(url: URL) {
        screenID = FirebaseScreenID.MyPage.mypage5
        provisionView = ProvisionView(url: url)

        super.init(nibName: nil, bundle: nil)
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        logScreenView(screenID: screenID)
    }

    // MARK: - Functions

    override func setCustomNavigationBar() {
        super.setCustomNavigationBar()
        navigationItem.title = navigationTitle
    }

    override func configureUI() {
        view.addSubview(provisionView)
    }

    override func setLayout() {
        provisionView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }
}
