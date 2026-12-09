import UIKit

/// A small capsule at the top of the window for short native messages («Yuklanmoqda…», errors).
final class Toast: UIView {
    private let label = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private static weak var current: Toast?

    /// Shows `text`; with `busy` a spinner is shown and the toast stays until `hide()` (or the next toast).
    @discardableResult
    static func show(_ text: String, in window: UIWindow?, busy: Bool = false) -> Toast? {
        guard let window else { return nil }
        current?.removeFromSuperview()
        let toast = Toast(text: text, busy: busy)
        toast.accessibilityIdentifier = "fazo.toast"
        window.addSubview(toast)
        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: window.centerXAnchor),
            toast.topAnchor.constraint(equalTo: window.safeAreaLayoutGuide.topAnchor, constant: 8),
            toast.leadingAnchor.constraint(greaterThanOrEqualTo: window.leadingAnchor, constant: 16),
        ])
        current = toast
        toast.alpha = 0
        toast.transform = CGAffineTransform(translationX: 0, y: -8)
        UIView.animate(withDuration: 0.25) {
            toast.alpha = 1
            toast.transform = .identity
        }
        UIAccessibility.post(notification: .announcement, argument: text)
        if !busy {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak toast] in toast?.hide() }
        }
        return toast
    }

    private init(text: String, busy: Bool) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.17, alpha: 0.96) : UIColor(white: 0.12, alpha: 0.92) }
        layer.cornerRadius = 19
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityLabel = text

        label.text = text
        label.textColor = .white
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 2
        spinner.color = .white
        spinner.isHidden = !busy
        if busy { spinner.startAnimating() }

        let stack = UIStackView(arrangedSubviews: busy ? [spinner, label] : [label])
        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 9),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -9),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 38),
        ])
    }

    required init?(coder: NSCoder) { nil }

    func hide() {
        UIView.animate(withDuration: 0.2, animations: { self.alpha = 0 }, completion: { _ in self.removeFromSuperview() })
    }
}
