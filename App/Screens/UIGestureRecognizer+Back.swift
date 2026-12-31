import UIKit

extension UIGestureRecognizer {
    /// Whether it swipes back from the page that a view is on.
    func goesBack(from view: UIView?) -> Bool {
        var responder: UIResponder? = view
        while let here = responder, !(here is UINavigationController) { responder = here.next }
        guard let pages = responder as? UINavigationController else { return false }
        return self == pages.interactivePopGestureRecognizer || self == pages.interactiveContentPopGestureRecognizer
    }
}
