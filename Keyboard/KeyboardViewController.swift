import UIKit
import SwiftUI

/// The entry point iOS loads when you switch to "Translate Keys".
final class KeyboardViewController: UIInputViewController {
    private var model: KeyboardModel!
    private var hostingController: UIHostingController<KeyboardRootView>!
    private let globeButton = UIButton(type: .system)
    private var globeHeight: NSLayoutConstraint!

    override func viewDidLoad() {
        super.viewDidLoad()

        let model = KeyboardModel(proxyProvider: { [weak self] in self?.textDocumentProxy })
        self.model = model

        let host = UIHostingController(rootView: KeyboardRootView(model: model))
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)
        hostingController = host

        // The "next keyboard" button. iOS requires every keyboard to offer a way to switch.
        // Tap it to go to the next keyboard, or press and hold to pick one from a list.
        globeButton.setImage(UIImage(systemName: "globe"), for: .normal)
        globeButton.tintColor = .label
        globeButton.accessibilityLabel = "Next keyboard"
        globeButton.translatesAutoresizingMaskIntoConstraints = false
        globeButton.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        view.addSubview(globeButton)

        globeHeight = globeButton.heightAnchor.constraint(equalToConstant: 40)

        let height = view.heightAnchor.constraint(equalToConstant: 340)
        height.priority = UILayoutPriority(999)

        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.bottomAnchor.constraint(equalTo: globeButton.topAnchor),

            globeButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            globeButton.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -2),
            globeButton.widthAnchor.constraint(equalToConstant: 48),
            globeHeight,

            height
        ])

        model.reloadLanguages()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Languages may have been downloaded in the app since the last time we were shown.
        model.reloadLanguages()
        model.refreshSource()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        // On iPhones with Face ID, iOS draws its own globe under the keyboard,
        // so we only draw ours when iOS says it's needed.
        let needsGlobe = needsInputModeSwitchKey
        globeButton.isHidden = !needsGlobe
        globeHeight.constant = needsGlobe ? 40 : 0
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        model.refreshSource()
    }
}
