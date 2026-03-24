//
//  ContentView.swift
//  Dregs
//
//  Created by Melissa Williams on 3/24/26.
//

import SwiftUI

struct ContentView: View {
    @StateObject var auth = AuthManager.shared
    @State private var email = ""
    @State private var password = ""
    @State private var isLoggedIn = false
    @State private var errorMessage: String?
    
    var body: some View {
        if auth.isLoggedIn {
            
            // OVERLAY UI
            ZStack {
                MapViewRepresentable()

                VStack {
                    HStack {
                        Spacer()
                        TopUserCard(username: auth.userEmail ?? "Driver")
                    }
                    .padding(.top, 10)

                    Spacer()
                    
                    // Bottom Driver Panel
                    DriverBottomPanel()
                        .padding(.bottom, 10)
                }
            }
            .padding()
        } else {
            VStack(spacing: 16) {
                Text("Dregs Driver Login")
                    .font(.title)
                
                TextField("Email", text: $email)
                    .textFieldStyle(.roundedBorder)
                
                SecureField("Password", text: $password)
                    .textFieldStyle(.roundedBorder)
                
                Button(action: login) {
                    Text("Login")
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.red)
                        .cornerRadius(8.0)
                }
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.white)
                }
            }
                    .padding()
            }
        }
    
        func login() {
            Task {
                do {
                    
                    try await AuthManager.shared.signIn(
                        email: email,
                        password: password
                    )
                } catch {
                    errorMessage = "Login failed"
                    print("Login error:", error)
                }
            }
        }
    }



