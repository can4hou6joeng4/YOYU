import SwiftUI

struct YoyuBrandMark: View {
    var size: CGFloat = 18
    var color: Color = YoyuColor.onHeroPrimary

    var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let center = CGPoint(x: canvasSize.width * 0.5, y: canvasSize.height * 0.46)
            let radius = side * 0.34
            let lineWidth = max(2.0, side * 0.145)

            var arc = Path()
            arc.addArc(
                center: center,
                radius: radius,
                startAngle: .degrees(148),
                endAngle: .degrees(344),
                clockwise: false
            )
            context.stroke(
                arc,
                with: .color(color),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )

            let dotDiameter = max(2.4, side * 0.175)
            let dotAngle = CGFloat(106 * Double.pi / 180)
            let dotCenter = CGPoint(
                x: center.x + cos(dotAngle) * (radius * 0.96),
                y: center.y + sin(dotAngle) * (radius * 0.96)
            )
            let dotRect = CGRect(
                x: dotCenter.x - dotDiameter * 0.5,
                y: dotCenter.y - dotDiameter * 0.5,
                width: dotDiameter,
                height: dotDiameter
            )
            context.fill(Path(ellipseIn: dotRect), with: .color(color))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
