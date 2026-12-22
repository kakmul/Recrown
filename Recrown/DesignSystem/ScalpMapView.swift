import SwiftUI

/// Geometry of the top-down scalp map, in "unit head" coordinates:
/// the head is the unit circle, the front (forehead) is at y = -1 and the back at y = +1.
nonisolated enum ScalpMapGeometry {
    static let innerRadius: CGFloat = 0.60
    static let crownCenter = CGPoint(x: 0, y: 0.22)
    static let crownRadius: CGFloat = 0.34
    /// Angular boundaries of the outer ring, in degrees away from the front.
    static let hairlineHalfAngle: CGFloat = 36
    static let templeEndAngle: CGFloat = 76
    static let sideEndAngle: CGFloat = 138

    nonisolated struct Label: Sendable {
        let text: String
        let point: CGPoint
    }

    static func zone(at point: CGPoint) -> ScalpZone? {
        let distance = hypot(point.x, point.y)
        guard distance <= 1.03 else { return nil }
        if distance <= innerRadius {
            let fromCrown = hypot(point.x - crownCenter.x, point.y - crownCenter.y)
            return fromCrown <= crownRadius ? .crown : .midScalp
        }
        let angle = abs(atan2(point.x, -point.y)) * 180 / .pi
        if angle < hairlineHalfAngle { return .hairline }
        if angle < templeEndAngle { return .temples }
        if angle < sideEndAngle { return .sides }
        return .back
    }

    static func path(for zone: ScalpZone, in rect: CGRect) -> Path {
        var path = Path()
        switch zone {
        case .hairline:
            path.addPath(ringSector(from: -hairlineHalfAngle, to: hairlineHalfAngle))
        case .temples:
            path.addPath(ringSector(from: hairlineHalfAngle, to: templeEndAngle))
            path.addPath(ringSector(from: -templeEndAngle, to: -hairlineHalfAngle))
        case .sides:
            path.addPath(ringSector(from: templeEndAngle, to: sideEndAngle))
            path.addPath(ringSector(from: -sideEndAngle, to: -templeEndAngle))
        case .back:
            path.addPath(ringSector(from: sideEndAngle, to: 360 - sideEndAngle))
        case .midScalp:
            path.addEllipse(in: CGRect(
                x: -innerRadius,
                y: -innerRadius,
                width: innerRadius * 2,
                height: innerRadius * 2
            ))
        case .crown:
            path.addEllipse(in: CGRect(
                x: crownCenter.x - crownRadius,
                y: crownCenter.y - crownRadius,
                width: crownRadius * 2,
                height: crownRadius * 2
            ))
        }
        let toRect = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: rect.width / 2, y: rect.height / 2)
        return path.applying(toRect)
    }

    static func labels(for zone: ScalpZone) -> [Label] {
        switch zone {
        case .hairline: [Label(text: "Hairline", point: CGPoint(x: 0, y: -0.80))]
        case .temples: [
            Label(text: "Temple", point: CGPoint(x: -0.66, y: -0.45)),
            Label(text: "Temple", point: CGPoint(x: 0.66, y: -0.45)),
        ]
        case .sides: [
            Label(text: "Side", point: CGPoint(x: -0.77, y: 0.23)),
            Label(text: "Side", point: CGPoint(x: 0.77, y: 0.23)),
        ]
        case .back: [Label(text: "Back", point: CGPoint(x: 0, y: 0.80))]
        case .midScalp: [Label(text: "Top", point: CGPoint(x: 0, y: -0.36))]
        case .crown: [Label(text: "Crown", point: CGPoint(x: 0, y: 0.22))]
        }
    }

    /// A slice of the outer ring between two angles (degrees clockwise from the front).
    private static func ringSector(from start: CGFloat, to end: CGFloat) -> Path {
        var path = Path()
        let steps = 30
        func point(_ index: Int, radius: CGFloat) -> CGPoint {
            let angle = (start + (end - start) * CGFloat(index) / CGFloat(steps)) * .pi / 180
            return CGPoint(x: sin(angle) * radius, y: -cos(angle) * radius)
        }
        path.move(to: point(0, radius: 1))
        for index in 1...steps {
            path.addLine(to: point(index, radius: 1))
        }
        for index in stride(from: steps, through: 0, by: -1) {
            path.addLine(to: point(index, radius: innerRadius))
        }
        path.closeSubpath()
        return path
    }
}

nonisolated struct ScalpZoneShape: Shape {
    let zone: ScalpZone

    func path(in rect: CGRect) -> Path {
        ScalpMapGeometry.path(for: zone, in: rect)
    }
}

/// A top-down map of the scalp, split into the zones Recrown tracks.
/// Pass `onTap` to make it interactive.
struct ScalpMapView: View {
    let selected: Set<ScalpZone>
    var showsLabels = true
    /// Fill of the zones that are not selected.
    var zoneFill: Color = Theme.surface
    /// The color of the seams between zones; match it to whatever sits behind the map.
    var gapColor: Color = Theme.bg
    var onTap: ((ScalpZone) -> Void)? = nil

    private static let drawOrder: [ScalpZone] = [.hairline, .temples, .sides, .back, .midScalp, .crown]

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let headSize = CGSize(width: size.width * 0.86, height: size.height * 0.93)
            let headRect = CGRect(
                x: (size.width - headSize.width) / 2,
                y: size.height - headSize.height,
                width: headSize.width,
                height: headSize.height
            )
            let gap = max(2, size.width * 0.014)

            ZStack {
                // Ears and nose orient the map: the nose points to the front.
                ForEach([-1.0, 1.0], id: \.self) { side in
                    Ellipse()
                        .fill(Theme.surfaceAlt)
                        .frame(width: size.width * 0.13, height: headSize.height * 0.2)
                        .position(
                            x: headRect.midX + side * (headSize.width / 2 - size.width * 0.004),
                            y: headRect.midY + headSize.height * 0.03
                        )
                }
                Ellipse()
                    .fill(Theme.surfaceAlt)
                    .frame(width: size.width * 0.15, height: size.height * 0.13)
                    .position(x: headRect.midX, y: headRect.minY + size.height * 0.004)

                ForEach(Self.drawOrder) { zone in
                    ScalpZoneShape(zone: zone)
                        .fill(selected.contains(zone) ? Theme.brand : zoneFill)
                        .overlay {
                            ScalpZoneShape(zone: zone).stroke(gapColor, lineWidth: gap)
                        }
                        .frame(width: headSize.width, height: headSize.height)
                        .position(x: headRect.midX, y: headRect.midY)
                }

                if showsLabels {
                    ForEach(ScalpZone.allCases) { zone in
                        let labels = ScalpMapGeometry.labels(for: zone)
                        ForEach(labels.indices, id: \.self) { index in
                            Text(labels[index].text)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(selected.contains(zone) ? Theme.onBrand : Theme.inkSecondary)
                                .position(
                                    x: headRect.midX + labels[index].point.x * headRect.width / 2,
                                    y: headRect.midY + labels[index].point.y * headRect.height / 2
                                )
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { value in
                    guard let onTap else { return }
                    let unitPoint = CGPoint(
                        x: (value.location.x - headRect.midX) / (headRect.width / 2),
                        y: (value.location.y - headRect.midY) / (headRect.height / 2)
                    )
                    if let zone = ScalpMapGeometry.zone(at: unitPoint) {
                        onTap(zone)
                    }
                },
                including: onTap == nil ? .none : .all
            )
        }
        .aspectRatio(0.82, contentMode: .fit)
        .animation(.snappy(duration: 0.24), value: selected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Scalp map")
        .accessibilityValue(accessibilitySummary)
        .accessibilityRepresentation {
            if let onTap {
                VStack {
                    ForEach(ScalpZone.allCases) { zone in
                        Toggle(zone.title, isOn: Binding(
                            get: { selected.contains(zone) },
                            set: { _ in onTap(zone) }
                        ))
                    }
                }
            } else {
                Text("Scalp map: \(accessibilitySummary)")
            }
        }
    }

    private var accessibilitySummary: String {
        let names = ScalpZone.allCases.filter { selected.contains($0) }.map(\.title)
        return names.isEmpty ? "No zones selected" : ListFormatter.localizedString(byJoining: names)
    }
}
