import SwiftUI
import UIKit

// The recognizer leaves text input and controls alone and never consumes their taps.
struct BlankAreaKeyboardDismissal: UIViewRepresentable {
  final class Reader: UIView {
    weak var installedWindow: UIWindow?
    lazy var tap = UITapGestureRecognizer(target:self,action:#selector(dismissKeyboard))
    override func didMoveToWindow() {
      super.didMoveToWindow()
      installedWindow?.removeGestureRecognizer(tap)
      installedWindow = window
      tap.cancelsTouchesInView = false
      tap.delegate = self
      window?.addGestureRecognizer(tap)
    }
    @objc private func dismissKeyboard() { window?.endEditing(true) }
    func uninstall() { installedWindow?.removeGestureRecognizer(tap); installedWindow = nil }
  }
  func makeUIView(context:Context) -> Reader { Reader() }
  func updateUIView(_ uiView:Reader,context:Context) {}
  static func dismantleUIView(_ uiView:Reader,coordinator:()) { uiView.uninstall() }
}
extension BlankAreaKeyboardDismissal.Reader: UIGestureRecognizerDelegate {
  func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldReceive touch:UITouch) -> Bool {
    var view = touch.view
    while let current = view {
      if current is UITextField || current is UITextView || current is UIControl { return false }
      view = current.superview
    }
    return true
  }
  func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldRecognizeSimultaneouslyWith other:UIGestureRecognizer) -> Bool { true }
}
