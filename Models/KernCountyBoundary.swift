import MapKit

@MainActor
struct KernCountyBoundary {
    static let bundled: KernCountyBoundary? = {
        guard let url = Bundle.main.url(forResource: "kern_county", withExtension: "geojson"),
              let data = try? Data(contentsOf: url),
              let feature = try? MKGeoJSONDecoder().decode(data).first as? MKGeoJSONFeature,
              let polygon = feature.geometry.first as? MKPolygon else { return nil }
        return KernCountyBoundary(polygon: polygon)
    }()

    let polygon: MKPolygon
    private let outline: CGPath

    private init(polygon: MKPolygon) {
        self.polygon = polygon
        let points = UnsafeBufferPointer(start: polygon.points(), count: polygon.pointCount)
        let path = CGMutablePath()
        path.addLines(between: points.map { CGPoint(x: $0.x, y: $0.y) })
        path.closeSubpath()
        outline = path
    }

    var bounds: MKMapRect { polygon.boundingMapRect }

    // Leave room to see the stroke at the eastern and western limits.
    var overview: MKMapRect { bounds.insetBy(dx: -bounds.width * 0.02, dy: -bounds.height * 0.02) }

    func panBounds(for viewport: MKMapRect) -> MKMapRect {
        // On an axis where the whole county is visible, hold the camera at its midpoint.
        // MapKit requires a nonempty rectangle even when both axes are locked.
        let width = max(1, bounds.width - viewport.width)
        let height = max(1, bounds.height - viewport.height)
        return MKMapRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2,
                         width: width, height: height)
    }

    func contains(_ point: MKMapPoint) -> Bool {
        outline.contains(CGPoint(x: point.x, y: point.y))
    }

    func constrainedCenter(_ point: MKMapPoint, in panBounds: MKMapRect) -> MKMapPoint {
        var outside = MKMapPoint(x: min(max(point.x, panBounds.minX), panBounds.maxX),
                                 y: min(max(point.y, panBounds.minY), panBounds.maxY))
        if contains(outside) { return outside }

        // The midpoint is inside Kern County and every pan rectangle. Stop on the
        // county side of the line, including along its irregular western edge.
        var inside = MKMapPoint(x: bounds.midX, y: bounds.midY)
        while max(abs(outside.x - inside.x), abs(outside.y - inside.y)) > 1 {
            let middle = MKMapPoint(x: (inside.x + outside.x) / 2, y: (inside.y + outside.y) / 2)
            if contains(middle) { inside = middle } else { outside = middle }
        }
        return inside
    }
}
