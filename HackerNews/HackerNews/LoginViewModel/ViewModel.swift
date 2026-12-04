//
//  ViewModel.swift
//  HackerNews
//
//  Created by Stefan Bayne on 11/16/22.
//

import Foundation
import SwiftUI


/// Drives the login demo with local sample credentials.
///
/// - Author: Stefan Bayne
/// - Since: 2022-11-16
class ViewModel: ObservableObject {
    
    @AppStorage("AUTH_KEY") var authenticated = false {
        // Notify observers when the stored login state changes.
        willSet {
            objectWillChange.send()
        }
    }
    
    @AppStorage("USER_KEY") var username = ""
    @Published var password = ""
    @Published var invalid: Bool = false

    private var sampleUser = "username"
    private var samplePassword = "password"

    init() {
        print("Currently logged on: \(authenticated)")
        print("Current User: \(username)")
    }

    func adjustAuthentication() {
        self.password = ""
        withAnimation {
            authenticated.toggle()
        }
    }

    func authenticate() {
        guard self.username.lowercased() == sampleUser else {
            self.invalid = true
            return
        }
        
        guard self.password.lowercased() == samplePassword else {
            self.invalid = true
            return
        }
        adjustAuthentication()
    }

    func logOut() {
        adjustAuthentication()
    }

    func buttonsNotUsed() {
        print("Add some code!")
    }
}
