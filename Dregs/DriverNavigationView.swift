import SwiftUI
import CoreLocation
#if canImport(MapboxMaps)
import MapboxMaps
#endif
#if canImport(MapboxNavigation)
import MapboxNavigation
#endif
#if canImport(MapboxCoreNavigation)
import MapboxCoreNavigation
#endif
#if canImport(MapboxGeocoder)
import MapboxGeocoder
#endif

#if canImport(MapboxNavigation) && canImport(MapboxMaps) && canImport(MapboxCoreNavigation)

struct DriverNavigationView: View {
    // Optional route for turn-by-turn navigation
    var routeResponse: RouteResponse? = nil
    @State private var dynamicRouteResponse: RouteResponse? = nil
    
    // If true, start free-drive mode instead of turn-by-turn
    var startFreeDrive: Bool = false
    
    // Access token from Info.plist
    private var accessToken: String? {
        Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") as? String
    }
    @State private var currentAccessToken: String = ""
    
    @StateObject private var offlineManager = OfflineNavigationManager()
    @State private var activeNavigation: Bool = false
    @State private var isFreeDriveActive: Bool = false
    @State private var showPermissionAlert: Bool = false
    @State private var locationAuthorized: Bool = CLLocationManager.authorizationStatus() == .authorizedAlways || CLLocationManager.authorizationStatus() == .authorizedWhenInUse
    
    // Location manager to check authorization status
    private let locationManager = CLLocationManager()
    
    // Current user location for offline region download center point
    @State private var currentLocation: CLLocationCoordinate2D? = nil
    
    #if canImport(MapboxGeocoder)
    @State private var searchQuery: String = ""
    @State private var searchResults: [GeocodedPlacemark] = []
    private var geocoder: Geocoder? {
        guard !currentAccessToken.isEmpty else { return nil }
        return Geocoder(accessToken: currentAccessToken)
    }
    #endif
    @State private var didAutoRouteToDispatch: Bool = false
    
    // Navigator menu actions wired from Coordinator
    @State private var onLocateMe: (() -> Void)? = nil
    @State private var onOverview: (() -> Void)? = nil
    @State private var onZoomIn: (() -> Void)? = nil
    @State private var onZoomOut: (() -> Void)? = nil
    @State private var onEndNavigation: (() -> Void)? = nil
    
    var body: some View {
        ZStack {
            if !locationAuthorized {
                VStack(spacing: 16) {
                    Text("Location permissions are required for navigation.")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.red.opacity(0.85))
                        .cornerRadius(10)
                    Button("Request Permission") {
                        locationManager.requestWhenInUseAuthorization()
                    }
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .onAppear {
                    locationManager.delegate = LocationDelegate { status in
                        locationAuthorized = status
                    }
                }
            } else if activeNavigation || isFreeDriveActive {
                ZStack(alignment: .topTrailing) {
                    NavigationContainerView(routeResponse: dynamicRouteResponse ?? routeResponse, startFreeDrive: isFreeDriveActive,
                                            onReady: { actions in
                                                // Wire coordinator actions
                                                self.onLocateMe = actions.locateMe
                                                self.onOverview = actions.overview
                                                self.onZoomIn = actions.zoomIn
                                                self.onZoomOut = actions.zoomOut
                                                self.onEndNavigation = {
                                                    actions.endNavigation()
                                                    // Return to control overlay
                                                    self.activeNavigation = false
                                                    self.isFreeDriveActive = false
                                                }
                                            })
                        .ignoresSafeArea()

                    VStack(spacing: 8) {
                        Button("Locate Me") { onLocateMe?() }
                            .buttonStyle(PrimaryButtonStyle())
                        Button("Overview") { onOverview?() }
                            .buttonStyle(PrimaryButtonStyle())
                        HStack(spacing: 8) {
                            Button("Zoom -") { onZoomOut?() }
                                .buttonStyle(PrimaryButtonStyle(color: .gray))
                            Button("Zoom +") { onZoomIn?() }
                                .buttonStyle(PrimaryButtonStyle(color: .gray))
                        }
                        Button("End Nav") { onEndNavigation?() }
                            .buttonStyle(PrimaryButtonStyle(color: .red))
                    }
                    .padding(12)
                    .background(Color.black.opacity(0.6))
                    .cornerRadius(10)
                    .padding(.top, 20)
                    .padding(.trailing, 20)
                }
            } else {
                VStack(spacing: 12) {
                    if currentAccessToken.isEmpty {
                        Text("No Mapbox token detected.")
                            .foregroundColor(.red)
                    } else {
                        Text("Token loaded.")
                            .foregroundColor(.green)
                    }
                    Button("Reload Token") {
                        let token = accessToken ?? ""
                        currentAccessToken = token
                        offlineManager.configureIfNeeded(accessToken: token)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    
                    #if canImport(MapboxGeocoder)
                    HStack {
                        TextField("Search destination", text: $searchQuery)
                            .textFieldStyle(.roundedBorder)
                            .disableAutocorrection(true)
                            .autocapitalization(.none)
                        Button("Search") {
                            performSearch()
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                    if !searchResults.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(searchResults.enumerated()), id: \.offset) { index, placemark in
                                Button(action: { routeToPlacemark(placemark) }) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(placemark.name ?? "Result")
                                            .foregroundColor(.white)
                                        if let formatted = placemark.formattedName(style: .medium) {
                                            Text(formatted)
                                                .font(.footnote)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(PrimaryButtonStyle(color: .gray))
                            }
                        }
                    }
                    #endif
                    
                    if offlineManager.isOfflineRegionDownloaded {
                        Text("Offline tiles are downloaded.")
                            .foregroundColor(.white)
                    } else {
                        Text("Offline tiles not downloaded.")
                            .foregroundColor(.yellow)
                    }
                    HStack(spacing: 20) {
                        Button("Free Drive") {
                            guard !currentAccessToken.isEmpty else { return }
                            isFreeDriveActive = true
                            activeNavigation = false
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        
                        if routeResponse != nil {
                            Button("Start Route") {
                                guard !currentAccessToken.isEmpty else { return }
                                isFreeDriveActive = false
                                activeNavigation = true
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                    }
                    if let loc = currentLocation {
                        Button("Route to Dispatch") {
                            guard !currentAccessToken.isEmpty else { return }
                            requestRouteToDispatch(from: loc, token: currentAccessToken) { response in
                                DispatchQueue.main.async {
                                    self.dynamicRouteResponse = response
                                    if response != nil {
                                        self.isFreeDriveActive = false
                                        self.activeNavigation = true
                                    }
                                }
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                    Divider()
                        .background(Color.white.opacity(0.7))
                        .padding(.vertical, 8)
                    if let location = currentLocation {
                        Button("Download Offline Tiles") {
                            offlineManager.downloadRegion(
                                for: "OfflineRegion",
                                boundingBox: BoundingBox(
                                    southWest: CLLocationCoordinate2D(latitude: location.latitude - 0.1, longitude: location.longitude - 0.1),
                                    northEast: CLLocationCoordinate2D(latitude: location.latitude + 0.1, longitude: location.longitude + 0.1)
                                ),
                                zoomRange: 8...16
                            ) { result in
                                // No UI update needed here; offlineManager updates internally
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        if offlineManager.isDownloading {
                            ProgressView("Downloading...")
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        }
                        if offlineManager.isOfflineRegionDownloaded {
                            Button("Remove Offline Tiles") {
                                offlineManager.removeAllTiles { _ in }
                            }
                            .buttonStyle(PrimaryButtonStyle(color: .red))
                        }
                    } else {
                        Text("Waiting for current location...")
                            .foregroundColor(.white)
                    }
                }
                .padding()
                .background(Color.black.opacity(0.7))
                .cornerRadius(12)
                .padding()
                .onAppear {
                    let token = accessToken ?? ""
                    currentAccessToken = token
                    offlineManager.configureIfNeeded(accessToken: token)
                    locationManager.delegate = LocationDelegate { status in
                        locationAuthorized = status
                    }
                    locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
                    locationManager.startUpdatingLocation()
                }
                .onReceive(LocationManagerPublisher.shared.$lastLocation) { location in
                    if let loc = location {
                        currentLocation = loc.coordinate
                        if !didAutoRouteToDispatch && !currentAccessToken.isEmpty {
                            didAutoRouteToDispatch = true
                            requestRouteToDispatch(from: loc.coordinate, token: currentAccessToken) { response in
                                DispatchQueue.main.async {
                                    self.dynamicRouteResponse = response
                                    if response != nil {
                                        self.isFreeDriveActive = false
                                        self.activeNavigation = true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
    
    // MARK: - Location Delegate Helper
    private class LocationDelegate: NSObject, CLLocationManagerDelegate {
        var onAuthChange: (Bool) -> Void
        init(onAuthChange: @escaping (Bool) -> Void) {
            self.onAuthChange = onAuthChange
        }
        func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
            let status = manager.authorizationStatus
            onAuthChange(status == .authorizedAlways || status == .authorizedWhenInUse)
        }
    }
    
    // MARK: - Button Style
    struct PrimaryButtonStyle: ButtonStyle {
        var color: Color = Color.blue
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .padding(.vertical, 10)
                .padding(.horizontal, 18)
                .background(color.opacity(configuration.isPressed ? 0.6 : 1))
                .foregroundColor(.white)
                .cornerRadius(8)
        }
    }
    
    private var dispatchCoordinate: CLLocationCoordinate2D {
        // 4823 S 133rd Rd Suite B, Bolivar, MO 65613 (approximate coords)
        CLLocationCoordinate2D(latitude: 37.5659, longitude: -93.4204)
    }

    private func requestRouteToDispatch(from origin: CLLocationCoordinate2D, token: String, completion: @escaping (RouteResponse?) -> Void) {
        // Build route options
        let originWaypoint = Waypoint(coordinate: origin, name: "Current Location")
        let destinationWaypoint = Waypoint(coordinate: dispatchCoordinate, name: "Dispatch")
        let routeOptions = NavigationRouteOptions(waypoints: [originWaypoint, destinationWaypoint], profileIdentifier: .automobileAvoidingTraffic)

        // Use Directions configured with tileStore if available
        let directions = NavigationSettings.shared.directions ?? Directions(accessToken: token)
        directions.calculate(routeOptions) { session, result in
            switch result {
            case .failure:
                completion(nil)
            case .success(let response):
                completion(response)
            }
        }
    }
    
    #if canImport(MapboxGeocoder)
    private func performSearch() {
        guard let geocoder = geocoder, !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        var options = ForwardGeocodeOptions(query: searchQuery)
        // Bias around current location if available
        if let loc = currentLocation {
            options.focalLocation = CLLocation(latitude: loc.latitude, longitude: loc.longitude)
            options.allowedScopes = [.address, .pointOfInterest]
        }
        geocoder.geocode(options) { (placemarks, attribution, error) in
            DispatchQueue.main.async {
                self.searchResults = placemarks ?? []
            }
        }
    }

    private func routeToPlacemark(_ placemark: GeocodedPlacemark) {
        guard let loc = currentLocation, let coordinate = placemark.location?.coordinate else { return }
        requestRoute(to: coordinate, from: loc)
    }
    #endif

    private func requestRoute(to destination: CLLocationCoordinate2D, from origin: CLLocationCoordinate2D) {
        guard !currentAccessToken.isEmpty else { return }
        let originWaypoint = Waypoint(coordinate: origin, name: "Current Location")
        let destinationWaypoint = Waypoint(coordinate: destination, name: "Destination")
        let routeOptions = NavigationRouteOptions(waypoints: [originWaypoint, destinationWaypoint], profileIdentifier: .automobileAvoidingTraffic)
        let directions = NavigationSettings.shared.directions ?? Directions(accessToken: currentAccessToken)
        directions.calculate(routeOptions) { session, result in
            switch result {
            case .failure:
                break
            case .success(let response):
                DispatchQueue.main.async {
                    self.dynamicRouteResponse = response
                    self.isFreeDriveActive = false
                    self.activeNavigation = true
                }
            }
        }
    }
}

// MARK: - Navigation Container View (UIViewControllerRepresentable)

fileprivate struct NavigationContainerView: UIViewControllerRepresentable {
    struct Actions {
        let locateMe: () -> Void
        let overview: () -> Void
        let zoomIn: () -> Void
        let zoomOut: () -> Void
        let endNavigation: () -> Void
    }

    var routeResponse: RouteResponse?
    var startFreeDrive: Bool
    var onReady: ((Actions) -> Void)? = nil
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeUIViewController(context: Context) -> UIViewController {
        guard let accessToken = Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") as? String, !accessToken.isEmpty else {
            return UIViewController() // Empty controller if missing token
        }
        NavigationSettings.shared.accessToken = accessToken
        
        if startFreeDrive {
            // Free Drive - NavigationMapView + NavigationViewController with FreeDriveManager
            let navigationMapView = NavigationMapView(frame: .zero)
            navigationMapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            
            // Setup tile store and navigation settings for offline support if needed
            // NavigationSettings.shared.accessToken = accessToken // Removed duplicate
            
            // Camera options: follow behind puck, pitch 45, bearing follow course
            let viewportDataSource = NavigationViewportDataSource(navigationMapView.mapView,
                                                                  overviewPadding: .zero,
                                                                  nearPadding: UIEdgeInsets(top: 100, left: 100, bottom: 300, right: 100))
            viewportDataSource.followingCameraState = .init(pitch: 45, padding: .zero, zoom: 15.5, bearing: .course)
            
            let navigationCamera = NavigationCamera(cameraView: navigationMapView.mapView.camera,
                                                    viewportDataSource: viewportDataSource)
            
            let freeDriveOptions = FreeDriveOptions()
            let freeDriveManager = FreeDriveManager(options: freeDriveOptions)
            
            let navigationViewController = NavigationViewController(
                navigationCamera: navigationCamera,
                navigationService: freeDriveManager.navigationService,
                mapView: navigationMapView.mapView,
                styles: nil,
                navigationOptions: NavigationOptions(navigationService: freeDriveManager.navigationService)
            )
            context.coordinator.freeDriveManager = freeDriveManager
            context.coordinator.navigationViewController = navigationViewController
            DispatchQueue.main.async {
                let actions = Actions(
                    locateMe: { context.coordinator.locateMe() },
                    overview: { context.coordinator.overviewRoute() },
                    zoomIn: { context.coordinator.adjustZoom(by: 0.5) },
                    zoomOut: { context.coordinator.adjustZoom(by: -0.5) },
                    endNavigation: { context.coordinator.endNavigation() }
                )
                onReady?(actions)
            }
            
            return navigationViewController
        } else if let routeResponse = routeResponse,
                  let route = routeResponse.routes?.first {
            // Turn-by-turn navigation
            let navigationService = MapboxNavigationService(route: route, routeIndex: 0, routeOptions: routeResponse.routeOptions!, simulatesLocation: false)
            let navigationOptions = NavigationOptions(navigationService: navigationService)
            
            // Create NavigationViewController with custom NavigationCamera to follow puck behind with pitch 45 and bearing follow course
            let navigationViewController = NavigationViewController(for: route, routeOptions: routeResponse.routeOptions!, navigationOptions: navigationOptions)
            navigationViewController.navigationCamera.followingPitch = 45
            navigationViewController.navigationCamera.followingDistance = 15.5
            navigationViewController.navigationCamera.followingBearing = .course
            
            context.coordinator.navigationService = navigationService
            context.coordinator.navigationViewController = navigationViewController
            DispatchQueue.main.async {
                let actions = Actions(
                    locateMe: { context.coordinator.locateMe() },
                    overview: { context.coordinator.overviewRoute() },
                    zoomIn: { context.coordinator.adjustZoom(by: 0.5) },
                    zoomOut: { context.coordinator.adjustZoom(by: -0.5) },
                    endNavigation: { context.coordinator.endNavigation() }
                )
                onReady?(actions)
            }
            
            return navigationViewController
        } else {
            // No route and not free drive: empty view
            return UIViewController()
        }
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        // No dynamic updates required
    }
    
    class Coordinator: NSObject {
        var parent: NavigationContainerView
        var navigationService: NavigationService?
        var navigationViewController: NavigationViewController?
        var freeDriveManager: FreeDriveManager?
        
        init(_ parent: NavigationContainerView) {
            self.parent = parent
            super.init()
        }
        
        func locateMe() {
            guard let nvc = navigationViewController else { return }
            nvc.navigationCamera.follow()
        }

        func overviewRoute() {
            guard let nvc = navigationViewController else { return }
            nvc.navigationCamera.moveToOverview()
        }

        func adjustZoom(by delta: Double) {
            guard let mapView = navigationViewController?.mapView else { return }
            let currentCamera = mapView.cameraState
            let newZoom = max(0.0, currentCamera.zoom + delta)
            mapView.camera.ease(to: CameraOptions(center: currentCamera.center, zoom: newZoom, bearing: currentCamera.bearing, pitch: currentCamera.pitch), duration: 0.3, curve: .easeInOut, completion: nil)
        }

        func endNavigation() {
            navigationService?.stop()
        }
    }
}

// MARK: - OfflineNavigationManager

final class OfflineNavigationManager: NSObject, ObservableObject {
    @Published private(set) var isDownloading: Bool = false
    @Published private(set) var isOfflineRegionDownloaded: Bool = false
    
    private(set) var tileStore: TileStore?
    private var regionLoadOptions: TileRegionLoadOptions?
    private var tileRegion: TileRegion?
    private var tileRegionId: String?
    
    override init() {
        super.init()
        setupTileStore()
    }
    
    private func setupTileStore() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let tileStoreURL = docs.appendingPathComponent("MapboxTileStore", isDirectory: true)
        
        do {
            try FileManager.default.createDirectory(at: tileStoreURL, withIntermediateDirectories: true, attributes: nil)
        } catch {
            print("Failed to create tile store directory: \(error.localizedDescription)")
        }
        do {
            tileStore = try TileStore(configuration: TileStoreConfiguration(path: tileStoreURL.path))
        } catch {
            print("Failed to initialize TileStore: \(error.localizedDescription)")
        }
    }
    
    func configureIfNeeded(accessToken: String) {
        if NavigationSettings.shared.accessToken != accessToken {
            NavigationSettings.shared.accessToken = accessToken
        }
        if let tileStore = tileStore {
            NavigationSettings.shared.tileStore = tileStore
            NavigationSettings.shared.directions = Directions(accessToken: accessToken, tileStore: tileStore)
        }
    }
    
    /// Downloads an offline region for the bounding box and zoom range.
    /// - Parameters:
    ///   - id: Identifier for the region.
    ///   - boundingBox: Region bounding box.
    ///   - zoomRange: Range of zoom levels to download.
    ///   - completion: Completion handler with optional error.
    func downloadRegion(for id: String,
                        boundingBox: BoundingBox,
                        zoomRange: ClosedRange<Int>,
                        completion: @escaping (Error?) -> Void) {
        guard let tileStore = tileStore else {
            completion(NSError(domain: "OfflineNavigationManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "TileStore is not initialized."]))
            return
        }
        
        if isDownloading {
            completion(NSError(domain: "OfflineNavigationManager", code: -2, userInfo: [NSLocalizedDescriptionKey: "Download already in progress."]))
            return
        }
        
        isDownloading = true
        tileRegionId = id
        
        let tilesetDescriptorOptions = TilesetDescriptorOptions()
        tilesetDescriptorOptions.styleURL = .streets
        tilesetDescriptorOptions.idealZoom = zoomRange.upperBound
        
        let tilesetDescriptor = TilesetDescriptor(tilesetDescriptorOptions)
        
        let descriptors = [tilesetDescriptor]
        
        regionLoadOptions = TileRegionLoadOptions(
            descriptors: descriptors,
            metadata: ["name": id],
            acceptExpired: true,
            networkRestriction: .none
        )
        
        guard let regionLoadOptions = regionLoadOptions else {
            completion(NSError(domain: "OfflineNavigationManager", code: -3, userInfo: [NSLocalizedDescriptionKey: "Failed to create region load options."]))
            isDownloading = false
            return
        }
        
        tileRegion = TileRegion(id: id, geometry: .boundingBox(boundingBox), descriptors: descriptors)
        
        guard let tileRegion = tileRegion else {
            completion(NSError(domain: "OfflineNavigationManager", code: -4, userInfo: [NSLocalizedDescriptionKey: "Failed to create tile region."]))
            isDownloading = false
            return
        }
        
        tileStore.loadTileRegion(forId: id, loadOptions: regionLoadOptions, progress: { progress in
            // Progress can be handled here if needed
        }, completion: { result in
            DispatchQueue.main.async {
                self.isDownloading = false
                switch result {
                case .success:
                    self.isOfflineRegionDownloaded = true
                    completion(nil)
                case .failure(let error):
                    self.isOfflineRegionDownloaded = false
                    completion(error)
                }
            }
        })
    }
    
    func removeAllTiles(completion: @escaping (Error?) -> Void) {
        guard let tileStore = tileStore, let tileRegionId = tileRegionId else {
            completion(nil)
            return
        }
        tileStore.removeTileRegion(forId: tileRegionId) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self.isOfflineRegionDownloaded = false
                    completion(nil)
                case .failure(let error):
                    completion(error)
                }
            }
        }
    }
}

// MARK: - Location Manager Publisher

final class LocationManagerPublisher: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationManagerPublisher()
    
    @Published var lastLocation: CLLocation?
    
    private let locationManager: CLLocationManager
    
    private override init() {
        locationManager = CLLocationManager()
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.startUpdatingLocation()
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        lastLocation = locations.last
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Handle failure silently
    }
}

#else

struct DriverNavigationView: View {
    var routeResponse: Any? = nil
    var startFreeDrive: Bool = false
    var body: some View {
        VStack(spacing: 12) {
            Text("Mapbox Navigation SDK not linked")
                .font(.headline)
            Text("Add the Mapbox Navigation SDK to your target to enable navigation.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            Text("Package URL: https://github.com/mapbox/mapbox-navigation-ios")
                .font(.footnote)
                .foregroundColor(.secondary)
            Text("Make sure the package products (MapboxNavigation, MapboxCoreNavigation, MapboxMaps) are added to this app target.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .padding()
    }
}

#endif
