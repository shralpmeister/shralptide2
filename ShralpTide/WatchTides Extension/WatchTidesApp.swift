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
                .onOpenURL { url in
                    openStation(from: url)
                }
        }
    }

    /// Smart Stack widgets deep link to the station they are showing.
    private func openStation(from url: URL) {
        guard url.scheme == "shralp", url.host == "location",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let name = components.queryItems?.first(where: { $0.name == "name" })?.value,
              !name.isEmpty
        else {
            return
        }
        TideUsageProfile.recordWidgetTap()
        appDelegate.changeTideLocation(name)
        appDelegate.refreshComplications()
    }
}
