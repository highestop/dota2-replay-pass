import SwiftUI

/// One half of a ticket torn along a slanted perforation, with punched notches at both ends.
struct TicketShape: Shape {
    enum Part { case main, stub }

    let part: Part
    /// The edge the stub hangs from: `.trailing` for list rows, `.bottom` for posters.
    var stubEdge: Edge = .trailing
    var stubLength: CGFloat
    var radius: CGFloat = 10
    var notch: CGFloat = 6
    var gap: CGFloat = 2
    var slant: CGFloat = 5

    func path(in rect: CGRect) -> Path {
        let card = Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        let vertical = stubEdge == .bottom
        let tear = (vertical ? rect.maxY : rect.maxX) - stubLength
        let half = gap / 2
        let far: CGFloat = 40

        // Points on the tear line at the two card edges it crosses.
        let start = vertical
            ? CGPoint(x: rect.minX, y: tear + slant)
            : CGPoint(x: tear + slant, y: rect.minY)
        let end = vertical
            ? CGPoint(x: rect.maxX, y: tear - slant)
            : CGPoint(x: tear - slant, y: rect.maxY)

        let sign: CGFloat = part == .main ? -1 : 1
        var side = Path()
        if vertical {
            let outer = part == .main ? rect.minY - far : rect.maxY + far
            side.move(to: CGPoint(x: start.x, y: start.y + sign * half))
            side.addLine(to: CGPoint(x: end.x, y: end.y + sign * half))
            side.addLine(to: CGPoint(x: end.x, y: outer))
            side.addLine(to: CGPoint(x: start.x, y: outer))
        } else {
            let outer = part == .main ? rect.minX - far : rect.maxX + far
            side.move(to: CGPoint(x: start.x + sign * half, y: start.y))
            side.addLine(to: CGPoint(x: end.x + sign * half, y: end.y))
            side.addLine(to: CGPoint(x: outer, y: end.y))
            side.addLine(to: CGPoint(x: outer, y: start.y))
        }
        side.closeSubpath()

        var notches = Path()
        for point in [start, end] {
            notches.addEllipse(in: CGRect(x: point.x - notch, y: point.y - notch, width: notch * 2, height: notch * 2))
        }
        return card.intersection(side).subtracting(notches)
    }
}
