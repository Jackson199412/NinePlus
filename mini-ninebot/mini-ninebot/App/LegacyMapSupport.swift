import MapKit
import SwiftUI

// iOS 15-compatible replacements for the SwiftUI Map API introduced in iOS 17.
// Backed by MKMapView (UIKit) so markers, polylines and regions keep working on iOS 15.6.

struct LegacyMapMarker: Identifiable {
    enum Style {
        case marker
        case dot
    }

    let id: String
    var coordinate: CLLocationCoordinate2D
    var title: String?
    var glyph: String?
    var tint: Color
    var style: Style = .marker
}

struct LegacyMapPolyline: Identifiable {
    let id: String
    var coordinates: [CLLocationCoordinate2D]
    var color: Color
    var lineWidth: CGFloat = 4
}

struct LegacyMapView: UIViewRepresentable {
    var region: MKCoordinateRegion
    var markers: [LegacyMapMarker] = []
    var polylines: [LegacyMapPolyline] = []
    var isInteractive: Bool = true
    var showsUserLocation: Bool = false

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.showsCompass = false
        map.showsScale = false
        map.pointOfInterestFilter = .excludingAll
        map.isUserInteractionEnabled = isInteractive
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self

        map.isUserInteractionEnabled = isInteractive
        map.showsUserLocation = showsUserLocation

        if coordinator.shouldApplyRegion(region) {
            coordinator.lastRegion = region
            map.setRegion(region, animated: false)
        }

        let markerSignature = markersSignature
        if coordinator.markerSignature != markerSignature {
            coordinator.markerSignature = markerSignature
            map.removeAnnotations(map.annotations.filter { !($0 is MKUserLocation) })
            map.addAnnotations(markers.map { marker in
                let annotation = LegacyPointAnnotation()
                annotation.coordinate = marker.coordinate
                annotation.title = marker.title
                annotation.marker = marker
                return annotation
            })
        }

        let polylineSignature = polylinesSignature
        if coordinator.polylineSignature != polylineSignature {
            coordinator.polylineSignature = polylineSignature
            map.removeOverlays(map.overlays)
            for line in polylines where line.coordinates.count > 1 {
                var coordinates = line.coordinates
                let polyline = MKPolyline(coordinates: &coordinates, count: coordinates.count)
                polyline.title = line.id
                map.addOverlay(polyline)
            }
        }
    }

    private var markersSignature: String {
        markers.map { marker in
            let lat = String(format: "%.6f", marker.coordinate.latitude)
            let lon = String(format: "%.6f", marker.coordinate.longitude)
            return "\(marker.id)|\(lat)|\(lon)|\(marker.title ?? "")|\(marker.glyph ?? "")|\(marker.style == .dot ? "d" : "m")"
        }.joined(separator: ";")
    }

    private var polylinesSignature: String {
        polylines.map { line in
            let first = line.coordinates.first
            let last = line.coordinates.last
            let firstLat = String(format: "%.6f", first?.latitude ?? 0)
            let firstLon = String(format: "%.6f", first?.longitude ?? 0)
            let lastLat = String(format: "%.6f", last?.latitude ?? 0)
            let lastLon = String(format: "%.6f", last?.longitude ?? 0)
            return "\(line.id)|\(line.coordinates.count)|\(firstLat),\(firstLon)|\(lastLat),\(lastLon)"
        }.joined(separator: ";")
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: LegacyMapView
        var lastRegion: MKCoordinateRegion?
        var markerSignature = ""
        var polylineSignature = ""

        init(_ parent: LegacyMapView) {
            self.parent = parent
        }

        func shouldApplyRegion(_ region: MKCoordinateRegion) -> Bool {
            guard let last = lastRegion else { return true }
            let centerChanged = abs(last.center.latitude - region.center.latitude) > 1e-7
                || abs(last.center.longitude - region.center.longitude) > 1e-7
            let spanChanged = abs(last.span.latitudeDelta - region.span.latitudeDelta) > 1e-7
                || abs(last.span.longitudeDelta - region.span.longitudeDelta) > 1e-7
            return centerChanged || spanChanged
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let point = annotation as? LegacyPointAnnotation, let marker = point.marker else {
                return nil
            }

            if marker.style == .dot {
                let identifier = "legacy-map-dot"
                let view = (mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKAnnotationView)
                    ?? MKAnnotationView(annotation: point, reuseIdentifier: identifier)
                view.annotation = point
                view.canShowCallout = false
                let size: CGFloat = 8
                view.frame = CGRect(x: 0, y: 0, width: size, height: size)
                view.backgroundColor = UIColor(marker.tint)
                view.layer.cornerRadius = size / 2
                view.layer.borderWidth = 1
                view.layer.borderColor = UIColor.white.cgColor
                return view
            }

            let identifier = "legacy-map-marker"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: point, reuseIdentifier: identifier)
            view.annotation = point
            view.canShowCallout = marker.title != nil
            view.markerTintColor = UIColor(marker.tint)
            view.glyphImage = marker.glyph.flatMap { UIImage(systemName: $0) }
            view.displayPriority = .required
            return view
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let polyline = overlay as? MKPolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKPolylineRenderer(polyline: polyline)
            if let style = parent.polylines.first(where: { $0.id == polyline.title }) {
                renderer.strokeColor = UIColor(style.color)
                renderer.lineWidth = style.lineWidth
            } else {
                renderer.strokeColor = .systemGreen
                renderer.lineWidth = 4
            }
            renderer.lineCap = .round
            renderer.lineJoin = .round
            return renderer
        }
    }
}

final class LegacyPointAnnotation: NSObject, MKAnnotation {
    var coordinate: CLLocationCoordinate2D = CLLocationCoordinate2D()
    var title: String?
    var marker: LegacyMapMarker?
}

