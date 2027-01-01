//
//  mini_ninebotApp.swift
//  mini-ninebot
//
//  Created by Jeff He on 2026/7/5.
//

import SwiftUI

@main
struct mini_ninebotApp: App {
    @UIApplicationDelegateAdaptor(NinebotPushManager.self) private var pushManager

    init() {
        NinebotBackgroundTaskManager.register()
        NinebotBackgroundTaskManager.scheduleRefresh()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
