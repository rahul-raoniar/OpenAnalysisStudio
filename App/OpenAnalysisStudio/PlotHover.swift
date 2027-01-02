import Charts
import SwiftUI

/// Shows values beside the pointer, and a summary of the part of a plot that is dragged over. Only on screen, never in saved images.
/// It keeps its own state, so that moving the pointer does not draw the plot again.
struct PlotHover: View {
    typealias Found = PlotFound
    /// The plot's own area within this view.
    let area: CGRect
    /// The direction that a selection spans in full: nil for a free rectangle.
    var fullAxis: Axis?
    let find: (CGPoint) -> Found?
    let select: ((CGRect) -> [String])?

    @State private var found: Found?
    @State private var place = CGPoint.zero
    /// A click keeps the values until the next one.
    @State private var isKept = false
    @State private var selection: CGRect?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(.rect)
            if let selection {
                Rectangle().fill(.tint.opacity(0.14)).overlay { Rectangle().strokeBorder(.tint, lineWidth: 1) }
                    .frame(width: selection.width, height: selection.height).offset(x: selection.minX, y: selection.minY)
                if let lines = select?(selection) { tip(lines, at: CGPoint(x: selection.maxX, y: selection.minY)) }
            } else if let found {
                if let guide = found.guide {
                    Path { p in
                        if fullAxis == .horizontal { p.move(to: CGPoint(x: area.minX, y: guide.y)); p.addLine(to: CGPoint(x: area.maxX, y: guide.y)) } else { p.move(to: CGPoint(x: guide.x, y: area.minY)); p.addLine(to: CGPoint(x: guide.x, y: area.maxY)) }
                    }
                    .stroke(.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                if let mark = found.mark { Circle().strokeBorder(.primary, lineWidth: 1.5).frame(width: 13, height: 13).position(mark) }
                tip(found.lines, at: found.mark ?? place)
            }
        }
        .onContinuousHover { phase in
            guard !isKept, selection == nil else { return }
            if case .active(let point) = phase { show(point) } else { found = nil }
        }
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { drag in
                guard select != nil, max(abs(drag.translation.width), abs(drag.translation.height)) > 4, area.contains(drag.startLocation) else { return }
                (found, isKept, selection) = (nil, false, rectangle(drag.startLocation, drag.location))
            }
            .onEnded { drag in
                guard max(abs(drag.translation.width), abs(drag.translation.height)) <= 4 else { return }
                let wasShown = isKept || selection != nil
                (selection, isKept) = (nil, false)
                show(drag.location)
                isKept = !wasShown && found != nil
            })
        .accessibilityHidden(true)
    }

    private func show(_ point: CGPoint) {
        let new = area.contains(point) ? find(point) : nil
        if new != nil { place = point }
        if new != found { found = new }
    }

    private func rectangle(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        var r = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y)).intersection(area)
        if r.isNull { r = CGRect(origin: a, size: .zero) }
        switch fullAxis {
        case .vertical: (r.origin.y, r.size.height) = (area.minY, area.height)
        case .horizontal: (r.origin.x, r.size.width) = (area.minX, area.width)
        case nil: break
        }
        return r
    }

    private func tip(_ lines: [String], at point: CGPoint) -> some View {
        Beside(point: point) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(lines.indices, id: \.self) { Text(verbatim: lines[$0]).font(.system(size: 12.5, weight: $0 == 0 ? .semibold : .regular)).lineLimit(2) }
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 9).padding(.vertical, 6)
            .background(.regularMaterial, in: .rect(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.separator) }
            .shadow(color: .black.opacity(0.15), radius: 5, y: 2)
        }
        .allowsHitTesting(false)
    }
}

/// Places a view next to a point, and moves it to stay inside.
private struct Beside: Layout {
    let point: CGPoint

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: min(300, bounds.width), height: nil))
            var x = point.x + 14, y = point.y - size.height - 10
            if x + size.width > bounds.width { x = point.x - size.width - 14 }
            if y < 0 { y = point.y + 16 }
            x = max(0, min(x, bounds.width - size.width))
            y = max(0, min(y, bounds.height - size.height))
            view.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), proposal: ProposedViewSize(size))
        }
    }
}

extension ChartProxy: PlotScale {
    func place(x: Double) -> CGFloat? { position(forX: x) }
    func place(y: Double) -> CGFloat? { position(forY: y) }
    func number(atX place: CGFloat) -> Double? { value(atX: place, as: Double.self) }
    func number(atY place: CGFloat) -> Double? { value(atY: place, as: Double.self) }
}
