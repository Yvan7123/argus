import SwiftUI
import QuartzCore

struct Seagull: NSViewRepresentable {
    final class BirdView: NSImageView {
        private var hover: NSTrackingArea?
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let hover { removeTrackingArea(hover) }
            let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self, userInfo: nil)
            addTrackingArea(area)
            hover = area
        }

        override func mouseEntered(with event: NSEvent) {
            guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
            let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
            let lift: CGFloat = superview?.isFlipped == true ? -1 : 1
            hop.values = [0, lift * 8, 0, lift * 3, 0]
            hop.keyTimes = [0, 0.33, 0.60, 0.78, 1]
            hop.timingFunctions = [.init(name: .easeOut), .init(name: .easeIn), .init(name: .easeOut), .init(name: .easeIn)]
            hop.duration = 0.52
            layer?.add(hop, forKey: "hop")
        }
    }

    func makeNSView(context: Context) -> BirdView {
        let view = BirdView()
        let url = Bundle.main.url(forResource: "Seagull", withExtension: "png") ?? Bundle.module.url(forResource: "Seagull", withExtension: "png")
        view.image = url.flatMap(NSImage.init(contentsOf:))
        view.wantsLayer = true
        view.imageScaling = .scaleProportionallyUpOrDown
        view.setAccessibilityLabel("海鸥")
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return view
    }
    func updateNSView(_ nsView: BirdView, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: BirdView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 45, height: proposal.height ?? 45)
    }
}
