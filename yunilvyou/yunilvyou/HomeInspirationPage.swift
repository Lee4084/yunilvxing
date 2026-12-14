import SwiftUI
import UIKit

struct HomeInspirationPage<Content: View>: View {
  @ViewBuilder var content: Content
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var visible = false
  @State private var showHint = false
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) { content }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(maxWidth: 640, alignment: .leading).frame(maxWidth: .infinity)
        .background(HomeHintScrollObserver(enabled: visible, showHint: $showHint))
    }
    .travelKeyboardDismissal().background(Ink.canvas).foregroundStyle(Ink.text)
    .overlay(alignment: .bottom) {
      if showHint {
        HStack(spacing: 8) {
          Image(systemName: "chevron.down.circle.fill").font(.travel(.title3))
          Text("下滑，更多精彩").font(.travel(.subheadline))
        }
        .foregroundStyle(Ink.accent).padding(.horizontal, 18).padding(.vertical, 12)
        .background(Ink.paper, in: Capsule())
        .overlay(Capsule().strokeBorder(Ink.line))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .padding(.horizontal, 16).padding(.bottom, 14)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.scrollHint")
        .allowsHitTesting(false)
        .transition(reduceMotion ? .identity : .opacity)
      }
    }
    .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: showHint)
    .onAppear { visible = true }
    .onDisappear { visible = false; showHint = false }
  }
}

// Read the actual vertical scroll view, rather than relying on SwiftUI content
// frame preferences propagating through the navigation/tab/overlay hierarchy.
private struct HomeHintScrollObserver: UIViewRepresentable {
  let enabled: Bool
  @Binding var showHint: Bool
  final class Reader: UIView {
    var enabled = false {
      didSet { if oldValue != enabled { lastActivity = ProcessInfo.processInfo.systemUptime } }
    }
    var changed: (Bool) -> Void = { _ in }
    private weak var scroll: UIScrollView?
    private var timer: Timer?
    private var lastActivity = ProcessInfo.processInfo.systemUptime
    private var lastOffset: CGFloat?
    private var lastShown = false

    override func didMoveToWindow() {
      super.didMoveToWindow()
      stop()
      scroll = nil
      lastOffset = nil
      lastActivity = ProcessInfo.processInfo.systemUptime
      guard window != nil else { return }
      let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
        Task { @MainActor [weak self] in self?.tick() }
      }
      self.timer = timer
      RunLoop.main.add(timer, forMode: .common)
    }
    func stop() { timer?.invalidate(); timer = nil }
    private func publish(_ shown: Bool) {
      guard shown != lastShown else { return }
      lastShown = shown
      changed(shown)
    }
    private func tick() {
      let now = ProcessInfo.processInfo.systemUptime
      if scroll == nil {
        var ancestor = superview
        while let view = ancestor {
          if let candidate = view as? UIScrollView, !(candidate is UITextView) { scroll = candidate; break }
          ancestor = view.superview
        }
      }
      guard enabled, let window, window.windowScene?.activationState == .foregroundActive,
        let scroll, scroll.window === window, scroll.bounds.height > 0 else {
        lastActivity = now
        publish(false)
        return
      }
      var ancestor: UIView? = scroll
      while let view = ancestor {
        if view.isHidden || view.alpha < 0.01 { lastActivity = now; publish(false); return }
        ancestor = view.superview
      }
      let offset = scroll.contentOffset.y
      let moved = lastOffset.map { abs(offset - $0) > 0.5 } ?? true
      lastOffset = offset
      if moved || scroll.isTracking || scroll.isDragging || scroll.isDecelerating {
        lastActivity = now
        publish(false)
        return
      }
      let remaining = scroll.contentSize.height + scroll.adjustedContentInset.bottom - offset - scroll.bounds.height
      publish(HomeScrollHintPolicy.shouldShow(idleSeconds: now - lastActivity,
        remaining: Double(remaining), isActive: true))
    }
  }
  func makeUIView(context: Context) -> Reader {
    let view = Reader()
    view.isUserInteractionEnabled = false
    return view
  }
  func updateUIView(_ view: Reader, context: Context) {
    view.enabled = enabled
    view.changed = { showHint = $0 }
  }
  static func dismantleUIView(_ view: Reader, coordinator: ()) { view.stop() }
}
