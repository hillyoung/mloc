import MapKit
import SwiftUI
import UIKit

// MARK: - 相机

struct MapCamera: Equatable {
    var centerCoordinate: CLLocationCoordinate2D
    var distance: Double
    var heading: Double
    var pitch: Double

    init(
        centerCoordinate: CLLocationCoordinate2D,
        distance: Double,
        heading: Double = 0,
        pitch: Double = 0
    ) {
        self.centerCoordinate = centerCoordinate
        self.distance = distance
        self.heading = heading
        self.pitch = pitch
    }

    var mkCamera: MKMapCamera {
        MKMapCamera(
            lookingAtCenter: centerCoordinate,
            fromDistance: distance,
            pitch: CGFloat(pitch),
            heading: heading
        )
    }

    static func == (lhs: MapCamera, rhs: MapCamera) -> Bool {
        lhs.centerCoordinate.latitude == rhs.centerCoordinate.latitude
            && lhs.centerCoordinate.longitude == rhs.centerCoordinate.longitude
            && lhs.distance == rhs.distance
            && lhs.heading == rhs.heading
            && lhs.pitch == rhs.pitch
    }
}

struct MapCameraPosition: Equatable {
    private enum Storage {
        case automatic
        case region(MKCoordinateRegion)
        case rect(MKMapRect)
        case camera(MapCamera)
    }

    private var storage: Storage

    static var automatic: MapCameraPosition {
        MapCameraPosition(storage: .automatic)
    }

    static func region(_ region: MKCoordinateRegion) -> MapCameraPosition {
        MapCameraPosition(storage: .region(region))
    }

    static func rect(_ rect: MKMapRect) -> MapCameraPosition {
        MapCameraPosition(storage: .rect(rect))
    }

    static func camera(_ camera: MapCamera) -> MapCameraPosition {
        MapCameraPosition(storage: .camera(camera))
    }

    static func == (lhs: MapCameraPosition, rhs: MapCameraPosition) -> Bool {
        switch (lhs.storage, rhs.storage) {
        case (.automatic, .automatic):
            return true
        case let (.region(a), .region(b)):
            return a.center.latitude == b.center.latitude
                && a.center.longitude == b.center.longitude
                && a.span.latitudeDelta == b.span.latitudeDelta
                && a.span.longitudeDelta == b.span.longitudeDelta
        case let (.rect(a), .rect(b)):
            return a.origin.x == b.origin.x
                && a.origin.y == b.origin.y
                && a.size.width == b.size.width
                && a.size.height == b.size.height
        case let (.camera(a), .camera(b)):
            return a == b
        default:
            return false
        }
    }

    fileprivate func apply(to mapView: MKMapView) {
        switch storage {
        case .automatic:
            break
        case let .region(region):
            mapView.setRegion(region, animated: true)
        case let .rect(rect):
            mapView.setVisibleMapRect(rect, animated: true)
        case let .camera(camera):
            mapView.setCamera(camera.mkCamera, animated: true)
        }
    }
}

struct MapInteractionModes: OptionSet {
    let rawValue: Int

    static let pan = MapInteractionModes(rawValue: 1 << 0)
    static let zoom = MapInteractionModes(rawValue: 1 << 1)
    static let rotate = MapInteractionModes(rawValue: 1 << 2)
    static let all: MapInteractionModes = [.pan, .zoom, .rotate]
}

struct MapCameraChangeContext {
    let camera: MapCamera
}

enum MapCameraChangeFrequency {
    case continuous
    case onEnd
}

// MARK: - 地图内容

enum MapElement {
    case polyline(coordinates: [CLLocationCoordinate2D], color: UIColor, lineWidth: CGFloat)
    case route(MKRoute, color: UIColor, lineWidth: CGFloat)
    case annotation(
        coordinate: CLLocationCoordinate2D,
        title: String,
        anchor: UnitPoint,
        view: AnyView
    )
    case marker(
        coordinate: CLLocationCoordinate2D,
        title: String,
        systemImage: String?,
        tint: UIColor
    )
    case userLocation
}

protocol MapContent {
    var mapElements: [MapElement] { get }
}

struct AnyMapContent: MapContent {
    let mapElements: [MapElement]

    init(_ elements: [MapElement]) {
        self.mapElements = elements
    }
}

@resultBuilder
struct MapContentBuilder {
    static func buildExpression<C: MapContent>(_ expression: C) -> AnyMapContent {
        AnyMapContent(expression.mapElements)
    }

    static func buildBlock(_ components: AnyMapContent...) -> AnyMapContent {
        AnyMapContent(components.flatMap(\.mapElements))
    }

    static func buildOptional(_ component: AnyMapContent?) -> AnyMapContent {
        component ?? AnyMapContent([])
    }

    static func buildEither(first component: AnyMapContent) -> AnyMapContent {
        component
    }

    static func buildEither(second component: AnyMapContent) -> AnyMapContent {
        component
    }

    static func buildArray(_ components: [AnyMapContent]) -> AnyMapContent {
        AnyMapContent(components.flatMap(\.mapElements))
    }

    static func buildLimitedAvailability(_ component: AnyMapContent) -> AnyMapContent {
        component
    }
}

struct MapForEach<Data: RandomAccessCollection, ID: Hashable>: MapContent {
    let data: Data
    let id: KeyPath<Data.Element, ID>
    let content: (Data.Element) -> AnyMapContent

    init(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @MapContentBuilder content: @escaping (Data.Element) -> AnyMapContent
    ) {
        self.data = data
        self.id = id
        self.content = content
    }

    var mapElements: [MapElement] {
        data.flatMap { content($0).mapElements }
    }
}

struct MapPolyline: MapContent {
    private enum Kind {
        case route(MKRoute)
        case coordinates([CLLocationCoordinate2D])
    }

    private let kind: Kind
    private var color: UIColor = .systemBlue
    private var lineWidth: CGFloat = 6

    init(_ route: MKRoute) {
        kind = .route(route)
    }

    init(coordinates: [CLLocationCoordinate2D]) {
        kind = .coordinates(coordinates)
    }

    func stroke(_ color: Color, lineWidth: CGFloat = 6) -> MapPolyline {
        var copy = self
        copy.color = UIColor(color)
        copy.lineWidth = lineWidth
        return copy
    }

    var mapElements: [MapElement] {
        switch kind {
        case let .route(route):
            return [.route(route, color: color, lineWidth: lineWidth)]
        case let .coordinates(coordinates):
            return [.polyline(coordinates: coordinates, color: color, lineWidth: lineWidth)]
        }
    }
}

struct Annotation<Content: View>: MapContent {
    let title: String
    let coordinate: CLLocationCoordinate2D
    let anchor: UnitPoint
    let content: Content

    init(
        _ title: String,
        coordinate: CLLocationCoordinate2D,
        anchor: UnitPoint = .center,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.coordinate = coordinate
        self.anchor = anchor
        self.content = content()
    }

    var mapElements: [MapElement] {
        [
            .annotation(
                coordinate: coordinate,
                title: title,
                anchor: anchor,
                view: AnyView(content)
            )
        ]
    }
}

struct Marker: MapContent {
    let title: String
    let coordinate: CLLocationCoordinate2D
    let systemImage: String?
    var tintColor: UIColor = .red

    init(_ title: String, coordinate: CLLocationCoordinate2D) {
        self.title = title
        self.coordinate = coordinate
        self.systemImage = nil
    }

    init(_ title: String, systemImage: String, coordinate: CLLocationCoordinate2D) {
        self.title = title
        self.coordinate = coordinate
        self.systemImage = systemImage
    }

    func tint(_ color: Color) -> Marker {
        var copy = self
        copy.tintColor = UIColor(color)
        return copy
    }

    var mapElements: [MapElement] {
        [
            .marker(
                coordinate: coordinate,
                title: title,
                systemImage: systemImage,
                tint: tintColor
            )
        ]
    }
}

struct UserAnnotation: MapContent {
    var mapElements: [MapElement] {
        [.userLocation]
    }
}

// MARK: - Map 视图

struct WlocMap: View {
    @Binding private var position: MapCameraPosition
    private let interactionModes: MapInteractionModes
    private let elements: [MapElement]
    private var cameraChange: ((MapCameraChangeContext) -> Void)?

    init(
        position: Binding<MapCameraPosition>,
        interactionModes: MapInteractionModes = .all,
        @MapContentBuilder content: () -> AnyMapContent
    ) {
        _position = position
        self.interactionModes = interactionModes
        self.elements = content().mapElements
    }

    var body: some View {
        MapRepresentable(
            position: $position,
            interactionModes: interactionModes,
            elements: elements,
            onCameraChange: cameraChange
        )
    }

    func wlocOnMapCameraChange(
        frequency: MapCameraChangeFrequency = .continuous,
        _ action: @escaping (MapCameraChangeContext) -> Void
    ) -> WlocMap {
        var copy = self
        copy.cameraChange = action
        return copy
    }
}

// MARK: - MapReader / MapProxy

enum MapCoordinateSpace {
    case local
    case global
}

final class MapProxy: ObservableObject {
    weak var mapView: MKMapView?

    func convert(_ point: CGPoint, from space: MapCoordinateSpace) -> CLLocationCoordinate2D? {
        guard let mapView else { return nil }
        return mapView.convert(point, toCoordinateFrom: mapView)
    }

    func convert(_ coordinate: CLLocationCoordinate2D, to space: MapCoordinateSpace) -> CGPoint? {
        guard let mapView else { return nil }
        return mapView.convert(coordinate, toPointTo: mapView)
    }
}

struct WlocMapReader<Content: View>: View {
    @StateObject private var proxy = MapProxy()
    private let content: (MapProxy) -> Content

    init(@ViewBuilder content: @escaping (MapProxy) -> Content) {
        self.content = content
    }

    var body: some View {
        content(proxy)
            .environmentObject(proxy)
    }
}

// MARK: - MKMapView 包装

private struct MapRepresentable: UIViewRepresentable {
    @Binding var position: MapCameraPosition
    let interactionModes: MapInteractionModes
    let elements: [MapElement]
    let onCameraChange: ((MapCameraChangeContext) -> Void)?

    @EnvironmentObject private var proxy: MapProxy
    @Environment(\.wlocMapDisplayStyle) private var mapDisplayStyle

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.tintColor = .systemBlue
        context.coordinator.mapView = mapView
        proxy.mapView = mapView
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onCameraChange = onCameraChange
        proxy.mapView = mapView

        mapView.mapType = mapDisplayStyle.mkMapType
        mapView.isScrollEnabled = interactionModes.contains(.pan)
        mapView.isZoomEnabled = interactionModes.contains(.zoom)
        mapView.isRotateEnabled = interactionModes.contains(.rotate)
        mapView.isPitchEnabled = interactionModes.contains(.rotate)

        let signature = Self.signature(for: elements)
        if coordinator.lastSignature != signature {
            coordinator.lastSignature = signature
            rebuildAnnotations(on: mapView)
            rebuildOverlays(on: mapView)
        }

        if position != coordinator.lastPosition {
            coordinator.lastPosition = position
            coordinator.isUpdatingCamera = true
            position.apply(to: mapView)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                coordinator.isUpdatingCamera = false
            }
        }
    }

    private static func signature(for elements: [MapElement]) -> String {
        var parts: [String] = []
        for element in elements {
            switch element {
            case let .polyline(coordinates, color, width):
                parts.append("p\(coordinates.count)-\(coordinates.first?.latitude ?? 0)-\(coordinates.first?.longitude ?? 0)-\(color)-\(width)")
            case let .route(route, color, width):
                parts.append("r\(route.polyline.pointCount)-\(color)-\(width)")
            case let .annotation(coordinate, title, anchor, view):
                parts.append("a\(coordinate.latitude)-\(coordinate.longitude)-\(title)-\(anchor.x)-\(anchor.y)-\(String(describing: view))")
            case let .marker(coordinate, title, image, tint):
                parts.append("m\(coordinate.latitude)-\(coordinate.longitude)-\(title)-\(image ?? "")-\(tint)")
            case .userLocation:
                parts.append("u")
            }
        }
        return parts.joined(separator: "|")
    }

    private func rebuildAnnotations(on mapView: MKMapView) {
        let old = mapView.annotations.filter { $0 is WlocAnnotation }
        mapView.removeAnnotations(old)

        var annotations: [WlocAnnotation] = []
        for element in elements {
            switch element {
            case let .annotation(coordinate, title, anchor, view):
                annotations.append(
                    WlocAnnotation(
                        coordinate: coordinate,
                        title: title,
                        kind: .hosted(view: view, anchor: anchor)
                    )
                )
            case let .marker(coordinate, title, systemImage, tint):
                annotations.append(
                    WlocAnnotation(
                        coordinate: coordinate,
                        title: title,
                        kind: .marker(systemImage: systemImage, tint: tint)
                    )
                )
            case .userLocation:
                mapView.showsUserLocation = true
            default:
                break
            }
        }
        mapView.addAnnotations(annotations)
    }

    private func rebuildOverlays(on mapView: MKMapView) {
        mapView.removeOverlays(mapView.overlays)
        for element in elements {
            switch element {
            case let .polyline(coordinates, color, width):
                guard coordinates.count >= 2 else { continue }
                let polyline = MKPolyline(coordinates: coordinates, count: coordinates.count)
                mapView.addOverlay(
                    WlocPolylineOverlay(polyline: polyline, color: color, lineWidth: width),
                    level: .aboveRoads
                )
            case let .route(route, color, width):
                mapView.addOverlay(
                    WlocPolylineOverlay(polyline: route.polyline, color: color, lineWidth: width),
                    level: .aboveRoads
                )
            default:
                break
            }
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        weak var mapView: MKMapView?
        var onCameraChange: ((MapCameraChangeContext) -> Void)?
        var lastPosition: MapCameraPosition?
        var lastSignature: String?
        var isUpdatingCamera = false

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            guard !isUpdatingCamera else { return }
            let camera = mapView.camera
            onCameraChange?(
                MapCameraChangeContext(
                    camera: MapCamera(
                        centerCoordinate: camera.centerCoordinate,
                        distance: camera.altitude,
                        heading: camera.heading,
                        pitch: Double(camera.pitch)
                    )
                )
            )
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let annotation = annotation as? WlocAnnotation else { return nil }
            switch annotation.kind {
            case let .marker(systemImage, tint):
                let view = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: nil)
                view.markerTintColor = tint
                view.glyphImage = systemImage.flatMap { UIImage(systemName: $0) }
                view.titleVisibility = .adaptive
                return view
            case let .hosted(view, anchor):
                let container = MKAnnotationView(annotation: annotation, reuseIdentifier: nil)
                container.canShowCallout = false
                container.isUserInteractionEnabled = true

                let host = UIHostingController(rootView: AnyView(view))
                host.view.backgroundColor = .clear
                let size = host.view.sizeThatFits(CGSize(width: 260, height: 180))
                host.view.frame = CGRect(origin: .zero, size: size)
                container.frame = CGRect(origin: .zero, size: size)
                container.addSubview(host.view)
                container.centerOffset = CGPoint(
                    x: (0.5 - anchor.x) * size.width,
                    y: (0.5 - anchor.y) * size.height
                )
                objc_setAssociatedObject(
                    container,
                    &hostingControllerKey,
                    host,
                    .OBJC_ASSOCIATION_RETAIN_NONATOMIC
                )
                return container
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let overlay = overlay as? WlocPolylineOverlay {
                let renderer = MKPolylineRenderer(polyline: overlay.polyline)
                renderer.strokeColor = overlay.color
                renderer.lineWidth = overlay.lineWidth
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}

private var hostingControllerKey: UInt8 = 0

private final class WlocAnnotation: NSObject, MKAnnotation {
    enum Kind {
        case hosted(view: AnyView, anchor: UnitPoint)
        case marker(systemImage: String?, tint: UIColor)
    }

    let coordinate: CLLocationCoordinate2D
    let title: String?
    let kind: Kind

    init(coordinate: CLLocationCoordinate2D, title: String, kind: Kind) {
        self.coordinate = coordinate
        self.title = title
        self.kind = kind
    }
}

private final class WlocPolylineOverlay: NSObject, MKOverlay {
    let polyline: MKPolyline
    let color: UIColor
    let lineWidth: CGFloat

    init(polyline: MKPolyline, color: UIColor, lineWidth: CGFloat) {
        self.polyline = polyline
        self.color = color
        self.lineWidth = lineWidth
    }

    var coordinate: CLLocationCoordinate2D { polyline.coordinate }
    var boundingMapRect: MKMapRect { polyline.boundingMapRect }
}

// MARK: - 地图样式环境

private struct WlocMapDisplayStyleKey: EnvironmentKey {
    static let defaultValue = MapDisplayStyle.standard
}

extension EnvironmentValues {
    var wlocMapDisplayStyle: MapDisplayStyle {
        get { self[WlocMapDisplayStyleKey.self] }
        set { self[WlocMapDisplayStyleKey.self] = newValue }
    }
}

extension View {
    func wlocMapDisplayStyle(_ style: MapDisplayStyle) -> some View {
        environment(\.wlocMapDisplayStyle, style)
    }
}

private extension MapDisplayStyle {
    var mkMapType: MKMapType {
        switch self {
        case .standard:
            return .standard
        case .satellite:
            return .satellite
        case .hybrid:
            return .hybrid
        }
    }
}

extension MKMapItem {
    static func wloc(coordinate: CLLocationCoordinate2D) -> MKMapItem {
        if #available(iOS 26.0, *) {
            return MKMapItem(
                location: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude),
                address: nil
            )
        }
        return MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
    }
}
