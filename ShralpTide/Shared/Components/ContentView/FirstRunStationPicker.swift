//
//  FirstRunStationPicker.swift
//  ShralpTide
//
//  First-launch station selection. Finds nearby tide stations, preselects the
//  closest, and lets the user scroll and choose another before opening the app.
//

import CoreLocation
import MapKit
import ShralpTideFramework
import SwiftUI

struct FirstRunStationPicker: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var config: ConfigHelper
    @Environment(\.appStateInteractor) private var interactor: AppStateInteractor
    @Environment(\.watchSessionManager) private var watchSession: WatchSessionManager
    @Environment(\.stationInteractor) private var stationInteractor: TideStationInteractor

    @StateObject private var locationProvider = OnboardingLocationProvider()
    @State private var nearby: [NearbyStation] = []
    @State private var selectedName: String?
    @State private var isLoading = true
    @State private var browseActiveSheet: ActiveSheet?
    @State private var browseInitialSelection: String?
    @State private var browseSelectedStation = false

    let onComplete: () -> Void

    private static let defaultStation = "La Jolla (Scripps Institution Wharf), California"

    private static let distanceFormatter: MKDistanceFormatter = {
        let formatter = MKDistanceFormatter()
        formatter.unitStyle = .abbreviated
        return formatter
    }()

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    loadingView
                } else if nearby.isEmpty {
                    fallbackView
                } else {
                    stationList
                }
            }
            .navigationTitle("Choose your tide station")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if !nearby.isEmpty {
                    bottomControls
                }
            }
        }
        .interactiveDismissDisabled()
        .onAppear {
            locationProvider.request()
        }
        .onReceive(locationProvider.$location) { location in
            guard let location else { return }
            loadStations(near: location)
        }
        .onReceive(locationProvider.$authorizationStatus) { status in
            if status == .denied || status == .restricted {
                isLoading = false
            }
        }
        .onReceive(locationProvider.$failed) { failed in
            if failed {
                isLoading = false
            }
        }
        .task {
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            if isLoading {
                isLoading = false
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .tideStationSelected)) { _ in
            browseSelectedStation = true
        }
        .sheet(item: $browseActiveSheet, onDismiss: browseDidDismiss) { _ in
            RegionSelectionView(activeSheet: $browseActiveSheet)
                .environmentObject(appState)
                .environmentObject(config)
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Finding nearby stations…")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var stationList: some View {
        List(nearby) { station in
            Button {
                selectedName = station.name
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(station.name)
                            .foregroundStyle(.primary)
                        Text(Self.distanceFormatter.string(fromDistance: station.distance))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if station.name == selectedName {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.tint)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var fallbackView: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "location.slash")
                .font(.largeTitle)
                .foregroundStyle(.secondary)

            Text("We couldn't find nearby stations.")
                .font(.headline)

            Text("Check location access, or choose a station from the full list.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Browse all stations") {
                openBrowse()
            }
            .buttonStyle(.borderedProminent)

            Button("Use La Jolla") {
                finish(with: Self.defaultStation, alreadySelected: false)
            }

            Spacer()
        }
        .padding()
    }

    private var bottomControls: some View {
        VStack(spacing: 8) {
            Text("You can add more stations later from the list button.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                guard let selectedName else { return }
                finish(with: selectedName, alreadySelected: false)
            } label: {
                Text(selectedName.map { "Use \($0)" } ?? "Choose a station")
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(selectedName == nil)

            Button("Browse all stations") {
                openBrowse()
            }
            .font(.footnote)
        }
        .padding()
        .background(.bar)
    }

    private func loadStations(near location: CLLocation) {
        for meters in [250_000.0, 750_000.0, 2_000_000.0] {
            let region = MKCoordinateRegion(
                center: location.coordinate,
                latitudinalMeters: meters,
                longitudinalMeters: meters
            )
            let found = stationInteractor.tideStations(in: region)
            let sorted = found.compactMap { station -> NearbyStation? in
                guard let name = station.name,
                      let latitude = station.latitude?.doubleValue,
                      let longitude = station.longitude?.doubleValue else {
                    return nil
                }
                let distance = location.distance(
                    from: CLLocation(latitude: latitude, longitude: longitude)
                )
                return NearbyStation(name: name, distance: distance)
            }
            .sorted { $0.distance < $1.distance }

            if !sorted.isEmpty {
                nearby = sorted
                if selectedName == nil {
                    selectedName = sorted.first?.name
                }
                isLoading = false
                return
            }
        }

        nearby = []
        isLoading = false
    }

    private func openBrowse() {
        browseInitialSelection = currentAppStationName() ?? Self.defaultStation
        browseSelectedStation = false
        browseActiveSheet = .list
    }

    private func browseDidDismiss() {
        guard let current = currentAppStationName() else { return }
        guard browseSelectedStation || current != browseInitialSelection else { return }

        removeDefaultIfNeeded(current)
        interactor.updateState(appState: appState, settings: config.settings)
        watchSession.sendStateUpdate()
        onComplete()
    }

    private func finish(with name: String, alreadySelected: Bool) {
        if !alreadySelected {
            interactor.addFavoriteStandardLocation(name: name)
            interactor.setSelectedStandardLocation(name: name)
        }

        removeDefaultIfNeeded(name)
        interactor.updateState(appState: appState, settings: config.settings)
        watchSession.sendStateUpdate()
        onComplete()
    }

    private func removeDefaultIfNeeded(_ name: String) {
        guard name != Self.defaultStation else { return }
        interactor.removeFavoriteStandardLocation(name: Self.defaultStation)
    }

    private func currentAppStationName() -> String? {
        guard appState.tides.indices.contains(appState.locationPage) else { return nil }
        return appState.tides[appState.locationPage].stationName
    }
}

private struct NearbyStation: Identifiable {
    let name: String
    let distance: CLLocationDistance

    var id: String { name }
}

private final class OnboardingLocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var location: CLLocation?
    @Published var failed = false

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        authorizationStatus = manager.authorizationStatus
    }

    func request() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        location = locations.last
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        failed = true
    }
}
