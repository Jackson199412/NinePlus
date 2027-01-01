//
//  mini_ninebotApp.swift
//  mini-ninebot
//

import SwiftUI

@main
struct mini_ninebotApp: App {
    @UIApplicationDelegateAdaptor(NinebotPushManager.self) private var pushManager

    init() {
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
