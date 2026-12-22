import SwiftUI

/// The outline of a head for one view of a scan. Drawn small in the list of views, and large
/// and dashed over the camera for the views that have one to line up with.
struct HeadGuide: Shape {
    let angle: ScanAngle

    nonisolated func path(in rect: CGRect) -> Path {
        // Everything is laid out in a 3:4 box, the shape of the photo, fitted into `rect`.
        let width = min(rect.width, rect.height * 0.75)
        let height = width / 0.75
        let origin = CGPoint(x: rect.midX - width / 2, y: rect.midY - height / 2)

        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + x * width, y: origin.y + y * height)
        }

        func ellipse(_ center: CGPoint, _ radiusX: CGFloat, _ radiusY: CGFloat) -> CGRect {
            CGRect(
                x: center.x - radiusX * width,
                y: center.y - radiusY * height,
                width: radiusX * width * 2,
                height: radiusY * height * 2
            )
        }

        var path = Path()
        switch angle {
        case .front, .back:
            path.addEllipse(in: ellipse(point(0.5, 0.42), 0.29, 0.27))
            // Neck and shoulders.
            path.move(to: point(0.39, 0.675))
            path.addLine(to: point(0.38, 0.75))
            path.addQuadCurve(to: point(0.06, 0.99), control: point(0.10, 0.79))
            path.move(to: point(0.61, 0.675))
            path.addLine(to: point(0.62, 0.75))
            path.addQuadCurve(to: point(0.94, 0.99), control: point(0.90, 0.79))
            if angle == .front {
                // The hairline, which this view is for.
                path.move(to: point(0.29, 0.335))
                path.addQuadCurve(to: point(0.71, 0.335), control: point(0.5, 0.215))
            }
        case .left, .right:
            // Drawn facing left, which shows the left side of the head; mirrored below
            // for the right.
            path.addEllipse(in: ellipse(point(0.52, 0.42), 0.30, 0.27))
            path.move(to: point(0.228, 0.40))
            path.addLine(to: point(0.165, 0.485))
            path.addLine(to: point(0.236, 0.505))
            path.addEllipse(in: ellipse(point(0.60, 0.455), 0.035, 0.045))
            path.move(to: point(0.44, 0.68))
            path.addLine(to: point(0.44, 0.78))
            path.move(to: point(0.68, 0.645))
            path.addQuadCurve(to: point(0.92, 0.99), control: point(0.86, 0.76))
        case .top:
            // Seen from above: a round head with an ear on each side.
            let center = point(0.5, 0.47)
            path.addEllipse(in: ellipse(center, 0.33, 0.2475))
            path.addEllipse(in: ellipse(point(0.152, 0.47), 0.02, 0.04))
            path.addEllipse(in: ellipse(point(0.848, 0.47), 0.02, 0.04))
        }
        if angle == .right {
            return path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: rect.midX * 2, ty: 0))
        }
        return path
    }
}

#Preview {
    HStack(spacing: 16) {
        ForEach(ScanAngle.allCases) { angle in
            HeadGuide(angle: angle)
                .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .frame(width: 72, height: 96)
        }
    }
    .padding(24)
    .background(Theme.stage)
}
