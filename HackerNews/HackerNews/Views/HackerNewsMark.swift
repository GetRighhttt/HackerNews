//
//  HackerNewsMark.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

import SwiftUI

/// Draws the orange mark used in the feed masthead.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
struct HackerNewsMark: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "text.alignleft")
            .font(.system(size: size * 0.53, weight: .heavy))
            .frame(width: size, height: size)
            .foregroundStyle(.black)
            .background(Color(red: 1, green: 0.49, blue: 0.24),
                        in: RoundedRectangle(cornerRadius: size * 0.19))
            .accessibilityHidden(true)
    }
}
