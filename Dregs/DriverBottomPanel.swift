//
//  DriverBottomPanel.swift
//  Dregs
//
//  Created by Melissa Williams on 3/26/26.
//
import SwiftUI

struct DriverBottomPanel: View {
    var onComplete: (() -> Void)? = nil
    var onSkip: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            
            // NEXT STOP
            VStack(alignment: .leading, spacing: 6) {
                Text("Next Stop")
                    .font(.caption)
                    .foregroundColor(.gray)
                
                Text("123 Main St")
                    .font(.headline)
                    .foregroundColor(.white)
                
                Text("2 mins • 0.3 mi")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            // ACTION BUTTONS
            HStack(spacing: 12) {
                
                Button("Complete") {
                    onComplete?()
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.green)
                .foregroundColor(.white)
                .cornerRadius(10)
                
                Button("Skip") {
                    onSkip?()
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.red)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .cornerRadius(16)
        .padding(.horizontal)
    }
}

