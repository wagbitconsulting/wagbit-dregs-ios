//
//  MapViewRepresentable.swift
//  Dregs
//
//  Created by Melissa Williams on 3/24/26.
//

import SwiftUI
import MapboxMaps

struct MapViewRepresentable: UIViewControllerRepresentable {
    typealias UIViewControllerType = MapViewController
    
    func makeUIViewController(context: Context) -> MapViewController {
        MapViewController()
    }
    
    func updateUIViewController(_ uiViewController: MapViewController, context: Context) {
        
    }
}
