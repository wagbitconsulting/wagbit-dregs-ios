//
//  TopUserCard.swift
//  Dregs
//
//  Created by Melissa Williams on 3/26/26.
//

import SwiftUI

struct TopUserCard: View {
    var username: String

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text("Logged in")
                .font(.caption2)
                .foregroundColor(.gray)

            Text(username)
                .font(.caption)
                .bold()
                .foregroundColor(.white)
        }
        .padding(10)
        .background(Color.black.opacity(0.7))
        .cornerRadius(10)
    }
}
