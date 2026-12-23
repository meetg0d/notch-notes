import SwiftUI

/// The outline of the notch: flat against the screen edge, rounded below, with ears that curve into the edge.
nonisolated struct NotchShape: Shape {
    static let closedCorner: CGFloat = 10

    var ear: CGFloat
    var corner: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(ear, corner) }
        set { (ear, corner) = (newValue.first, newValue.second) }
    }

    /// `rect` is the body. The ears reach past it on both sides.
    func path(in rect: CGRect) -> Path {
        let topLeft = CGPoint(x: rect.minX, y: rect.minY)
        let topRight = CGPoint(x: rect.maxX, y: rect.minY)
        let bottomLeft = CGPoint(x: rect.minX, y: rect.maxY)
        let bottomRight = CGPoint(x: rect.maxX, y: rect.maxY)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX - ear, y: rect.minY))
        path.addArc(tangent1End: topLeft, tangent2End: bottomLeft, radius: ear)
        path.addArc(tangent1End: bottomLeft, tangent2End: bottomRight, radius: corner)
        path.addArc(tangent1End: bottomRight, tangent2End: topRight, radius: corner)
        path.addArc(tangent1End: topRight, tangent2End: CGPoint(x: rect.maxX + ear, y: rect.minY), radius: ear)
        path.closeSubpath()
        return path
    }
}
