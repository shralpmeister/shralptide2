//
//  WatchTidesApp.swift
//  WatchTides Extension
//
//  SwiftUI App lifecycle entry point for the watch app.
//

import SwiftUI
import WatchKit

@main
struct WatchTidesApp: App {
    @WKApplicationDelegateAdaptor(ExtensionDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
