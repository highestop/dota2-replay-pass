import AppKit
import SwiftUI

/// The logo: a play triangle torn in two like a ticket, along the slant of the Dota river.
/// `Support/AppIcon.icon/Assets` holds the same geometry exported as SVG.
struct BrandMarkShape: Shape {
    let part: TicketShape.Part

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let origin = CGPoint(x: rect.midX - side / 2, y: rect.midY - side / 2)

        // Unit-space triangle (0.08, 0.02) – (1, 0.5) – (0.08, 0.98), cut by x = tear - lean * y.
        let slope: CGFloat = 0.48 / 0.92
        let lean: CGFloat = 0.36
        let tear: CGFloat = part == .main ? 0.62 : 0.70
        let topX = (tear - lean * (0.02 - 0.08 * slope)) / (1 + lean * slope)
        let bottomX = (tear - lean * (0.98 + 0.08 * slope)) / (1 - lean * slope)
        let top = CGPoint(x: topX, y: 0.02 + (topX - 0.08) * slope)
        let bottom = CGPoint(x: bottomX, y: 0.98 - (bottomX - 0.08) * slope)

        let outer: CGFloat = 0.10
        let inner: CGFloat = 0.035
        let corners: [(point: CGPoint, radius: CGFloat)] = part == .main
            ? [(CGPoint(x: 0.08, y: 0.02), outer), (top, inner), (bottom, inner), (CGPoint(x: 0.08, y: 0.98), outer)]
            : [(top, inner), (CGPoint(x: 1, y: 0.5), outer), (bottom, inner)]

        let points = corners.map { CGPoint(x: origin.x + $0.point.x * side, y: origin.y + $0.point.y * side) }
        let last = points[points.count - 1]
        let path = CGMutablePath()
        path.move(to: CGPoint(x: (last.x + points[0].x) / 2, y: (last.y + points[0].y) / 2))
        for index in points.indices {
            path.addArc(
                tangent1End: points[index],
                tangent2End: points[(index + 1) % points.count],
                radius: corners[index].radius * side
            )
        }
        path.closeSubpath()
        return Path(path)
    }
}

struct BrandMark: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            BrandMarkShape(part: .main)
            BrandMarkShape(part: .stub).opacity(0.5)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { bounds in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let rect = bounds.insetBy(dx: 1, dy: 1)
            for (part, alpha) in [(TicketShape.Part.main, 1.0), (.stub, 0.55)] {
                context.setFillColor(NSColor.black.withAlphaComponent(alpha).cgColor)
                context.addPath(BrandMarkShape(part: part).path(in: rect).cgPath)
                context.fillPath()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
