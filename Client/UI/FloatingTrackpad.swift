import SwiftUI

struct FloatingTrackpad: View {
    @ObservedObject var model: AppModel
    @State private var frame: CGRect?
    @State private var dragStart: CGRect?

    var body: some View {
        GeometryReader { proxy in
            let bounds = CGRect(origin: .zero, size: proxy.size)
            let current = clamped(frame ?? savedFrame(in: bounds), in: bounds)
            TrackpadPad(onInputs: model.sendTrackpad)
                .overlay(alignment: .top) { moveHandle(current: current, bounds: bounds) }
                .overlay(alignment: .bottomTrailing) { resizeHandle(current: current, bounds: bounds) }
                .shadow(color: .black.opacity(TrackpadUIConstants.shadowOpacity), radius: TrackpadUIConstants.shadowRadius)
                .frame(width: current.width, height: current.height)
                .position(x: current.midX, y: current.midY)
                .onChange(of: isLandscape(bounds)) { _, _ in frame = nil }
        }
    }

    private func moveHandle(current: CGRect, bounds: CGRect) -> some View {
        Capsule()
            .fill(.white.opacity(TrackpadUIConstants.handleOpacity))
            .frame(width: TrackpadUIConstants.handleWidth, height: TrackpadUIConstants.handleHeight)
            .frame(maxWidth: .infinity, minHeight: TrackpadUIConstants.handleTouchHeight)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { value in
                        let start = dragStart ?? current
                        dragStart = start
                        frame = clamped(start.offsetBy(dx: value.translation.width, dy: value.translation.height), in: bounds)
                    }
                    .onEnded { _ in finishDrag(in: bounds) }
            )
            .accessibilityLabel("Mover trackpad")
    }

    private func resizeHandle(current: CGRect, bounds: CGRect) -> some View {
        Image(systemName: "arrow.down.right")
            .font(.system(size: TrackpadUIConstants.resizeIconSize, weight: .semibold))
            .foregroundStyle(.white.opacity(TrackpadUIConstants.handleOpacity))
            .frame(width: TrackpadUIConstants.resizeTouchSize, height: TrackpadUIConstants.resizeTouchSize)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { value in
                        let start = dragStart ?? current
                        dragStart = start
                        frame = clamped(
                            CGRect(x: start.minX, y: start.minY, width: start.width + value.translation.width, height: start.height + value.translation.height),
                            in: bounds
                        )
                    }
                    .onEnded { _ in finishDrag(in: bounds) }
            )
            .accessibilityLabel("Redimensionar trackpad")
    }

    private func finishDrag(in bounds: CGRect) {
        dragStart = nil
        guard let frame, let data = try? JSONEncoder().encode(FloatingTrackpadFrame(frame)) else { return }
        UserDefaults.standard.set(data, forKey: storageKey(for: bounds))
    }

    private func savedFrame(in bounds: CGRect) -> CGRect {
        if let data = UserDefaults.standard.data(forKey: storageKey(for: bounds)),
           let saved = try? JSONDecoder().decode(FloatingTrackpadFrame.self, from: data) {
            return saved.rect
        }
        let margin = TrackpadUIConstants.floatingMargin
        let width = TrackpadUIConstants.floatingDefaultWidth
        let height = TrackpadUIConstants.floatingDefaultHeight
        return CGRect(x: bounds.maxX - width - margin, y: bounds.maxY - height - margin, width: width, height: height)
    }

    private func clamped(_ rect: CGRect, in bounds: CGRect) -> CGRect {
        let maxWidth = max(TrackpadUIConstants.floatingMinWidth, bounds.width * TrackpadUIConstants.floatingMaxFraction)
        let maxHeight = max(TrackpadUIConstants.floatingMinHeight, bounds.height * TrackpadUIConstants.floatingMaxFraction)
        let width = min(max(rect.width, TrackpadUIConstants.floatingMinWidth), maxWidth)
        let height = min(max(rect.height, TrackpadUIConstants.floatingMinHeight), maxHeight)
        let x = min(max(rect.minX, bounds.minX), bounds.maxX - width)
        let y = min(max(rect.minY, bounds.minY), bounds.maxY - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }

    private func isLandscape(_ bounds: CGRect) -> Bool {
        bounds.width >= bounds.height
    }

    private func storageKey(for bounds: CGRect) -> String {
        TrackpadUIConstants.floatingFrameKeyPrefix + (isLandscape(bounds) ? "landscape" : "portrait")
    }
}
