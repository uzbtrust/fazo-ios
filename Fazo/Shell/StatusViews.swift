import UIKit

/// Continues the launch screen (same colour, same mark, same position) until the first page has loaded.
final class SplashView: UIView {
    private let spinner = UIActivityIndicatorView(style: .medium)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(named: "LaunchBackground")
        accessibilityIdentifier = "fazo.splash"
        let mark = UIImageView(image: UIImage(named: "LaunchIcon"))
        mark.translatesAutoresizingMaskIntoConstraints = false
        mark.isAccessibilityElement = true
        mark.accessibilityLabel = "Fazo"
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        addSubview(mark)
        addSubview(spinner)
        NSLayoutConstraint.activate([
            mark.centerXAnchor.constraint(equalTo: centerXAnchor),
            mark.centerYAnchor.constraint(equalTo: centerYAnchor),
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor),
            spinner.topAnchor.constraint(equalTo: mark.bottomAnchor, constant: 28),
        ])
        // A slow network: show that something is happening, but not on an ordinary launch.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.spinner.startAnimating() }
    }

    required init?(coder: NSCoder) { nil }

    func dismiss() {
        guard superview != nil else { return }
        UIView.animate(withDuration: 0.25, delay: 0, options: [.beginFromCurrentState], animations: {
            self.alpha = 0
        }, completion: { _ in self.removeFromSuperview() })
    }
}

/// «Internetga ulanib bo‘lmadi»: shown when the site cannot be reached. Retries by itself when the network returns.
final class OfflineView: UIView {
    var onRetry: (() -> Void)?
    private let button: UIButton

    override init(frame: CGRect) {
        var config = UIButton.Configuration.filled()
        config.title = "Qayta urinish"
        config.cornerStyle = .capsule
        config.baseBackgroundColor = UIColor(named: "AccentColor")
        config.baseForegroundColor = .white
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 22, bottom: 10, trailing: 22)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFont.preferredFont(forTextStyle: .body).withWeight(.semibold)
            return attributes
        }
        button = UIButton(configuration: config)
        super.init(frame: frame)
        backgroundColor = .systemBackground
        accessibilityIdentifier = "fazo.offline"

        let mark = UIImageView(image: UIImage(named: "LaunchIcon"))
        mark.contentMode = .scaleAspectFit
        mark.translatesAutoresizingMaskIntoConstraints = false
        mark.widthAnchor.constraint(equalToConstant: 64).isActive = true
        mark.heightAnchor.constraint(equalToConstant: 64).isActive = true

        let title = UILabel()
        title.text = "Internetga ulanib bo‘lmadi"
        title.font = UIFont.preferredFont(forTextStyle: .title3).withWeight(.semibold)
        title.adjustsFontForContentSizeCategory = true
        title.textAlignment = .center
        title.numberOfLines = 0
        title.accessibilityTraits = .header

        let message = UILabel()
        message.text = "Ulanishni tekshiring. Internet qaytganda Fazo o‘zi ochiladi."
        message.font = .preferredFont(forTextStyle: .subheadline)
        message.adjustsFontForContentSizeCategory = true
        message.textColor = .secondaryLabel
        message.textAlignment = .center
        message.numberOfLines = 0

        button.accessibilityIdentifier = "fazo.offline.retry"
        button.addAction(UIAction { [weak self] _ in self?.retry() }, for: .primaryActionTriggered)

        let stack = UIStackView(arrangedSubviews: [mark, title, message, button])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 8
        stack.setCustomSpacing(20, after: mark)
        stack.setCustomSpacing(24, after: message)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: safeAreaLayoutGuide.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: safeAreaLayoutGuide.centerYAnchor, constant: -20),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: safeAreaLayoutGuide.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: safeAreaLayoutGuide.trailingAnchor, constant: -32),
            message.widthAnchor.constraint(lessThanOrEqualToConstant: 300),
        ])
    }

    required init?(coder: NSCoder) { nil }

    /// While a retry is running the button shows a spinner and ignores taps.
    var isRetrying = false {
        didSet {
            var config = button.configuration
            config?.showsActivityIndicator = isRetrying
            button.configuration = config
            button.isUserInteractionEnabled = !isRetrying
        }
    }

    private func retry() {
        guard !isRetrying else { return }
        onRetry?()
    }
}

extension UIFont {
    func withWeight(_ weight: UIFont.Weight) -> UIFont {
        let descriptor = fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]])
        return UIFont(descriptor: descriptor, size: 0)
    }
}
