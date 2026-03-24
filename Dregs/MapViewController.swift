//
//  MapViewController.swift
//  Dregs
//
//  Created by Sean Williams on 3/24/26.
//
import UIKit
import MapboxMaps
import CoreLocation

private var locationObserver: Cancelable?

final class MapViewController: UIViewController {
    
    private var mapView: MapView!
    private let locationManager = CLLocationManager()
    private var locationObserver: Cancelable?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        
        setupMap()
        setupInitialCamera()
        setupLocation()
        setupCamera()
        observeLocation()
    }
}

// MARK: - Setup
private extension MapViewController {
    
    func setupMap() {
        let options = MapInitOptions(styleURI: .streets)
        mapView = MapView(frame: view.bounds, mapInitOptions: options)
        
        mapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(mapView)
    }
    
    // 🎯 Start in Missouri (prevents globe weirdness)
    func setupInitialCamera() {
        mapView.mapboxMap.setCamera(
            to: CameraOptions(
                center: CLLocationCoordinate2D(latitude: 37.6, longitude: -93.4),
                zoom: 10,
                pitch: 60
            )
        )
    }
}
// MARK: - Location
private extension MapViewController {
    
    func setupLocation() {
        locationManager.requestWhenInUseAuthorization()
        
        mapView.location.options.puckType = .puck2D()
        mapView.location.options.puckBearingEnabled = true
        mapView.location.options.puckBearing = .heading
        
        // 👇 THIS is where tilt comes from in your version
        mapView.mapboxMap.setCamera(
            to: CameraOptions(
                pitch: 60
            )
        )
    }
    // MARK: Camera
    func setupCamera() {
        let followState = mapView.viewport.makeFollowPuckViewportState()
        
        mapView.viewport.transition(
            to: followState,
            transition: mapView.viewport.makeDefaultViewportTransition()
        )
    }
    // MARK: -Location Observer
    func observeLocation() {
        locationObserver = mapView.location.onLocationChange.observe { locations in
            guard let location = locations.last else { return }
            
            let lat = location.coordinate.latitude
            let lon = location.coordinate.longitude
            
            print("📍 Driver:", lat, lon)
        }
    }
}
// MARK: - CLLocationManagerDelegate
extension MapViewController: CLLocationManagerDelegate {
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            print("✅ Location authorized")
        case .denied, .restricted:
            print("❌ Location denied")
        case .notDetermined:
            break
        @unknown default:
            break
        }
    }
}
