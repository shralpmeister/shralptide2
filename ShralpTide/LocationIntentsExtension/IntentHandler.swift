//
//  IntentHandler.swift
//  LocationIntentsExtension
//
//  Created by Michael Parlee on 7/5/21.
//

import Intents
import ShralpTideFramework

class IntentHandler: INExtension,
    SelectLocationIntentHandling,
    TideReportIntentHandling,
    NextHighTideIntentHandling,
    NextLowTideIntentHandling,
    NextTideIntentHandling,
    TideAtTimeIntentHandling {

    let appStateRepo = AppStateRepository()
    let config = ConfigHelper()

    func provideLocationOptionsCollection(for intent: SelectLocationIntent, with completion: @escaping (INObjectCollection<NSString>?, Error?) -> Void) {
        appStateRepo.loadSavedState(isLegacy: config.settings.legacyMode)
        let locationStrings:[NSString] = (appStateRepo.favoriteLocations(isLegacy: config.settings.legacyMode).array as! [SDFavoriteLocation]).map { (fav: SDFavoriteLocation) in
            fav.locationName! as NSString
        }
        completion(INObjectCollection(items: locationStrings), nil)
    }

    func handle(intent: TideReportIntent, completion: @escaping (TideReportIntentResponse) -> Void) {
        let response = TideReportIntentResponse(code: .success, userActivity: nil)
        response.report = currentReport()
        completion(response)
    }

    func handle(intent: NextHighTideIntent, completion: @escaping (NextHighTideIntentResponse) -> Void) {
        let response = NextHighTideIntentResponse(code: .success, userActivity: nil)
        response.report = eventReport(kind: .high)
        completion(response)
    }

    func handle(intent: NextLowTideIntent, completion: @escaping (NextLowTideIntentResponse) -> Void) {
        let response = NextLowTideIntentResponse(code: .success, userActivity: nil)
        response.report = eventReport(kind: .low)
        completion(response)
    }

    func handle(intent: NextTideIntent, completion: @escaping (NextTideIntentResponse) -> Void) {
        let response = NextTideIntentResponse(code: .success, userActivity: nil)
        response.report = eventReport(kind: .next)
        completion(response)
    }

    func resolveDateTime(
        for intent: TideAtTimeIntent,
        with completion: @escaping (INDateComponentsRangeResolutionResult) -> Void
    ) {
        guard let range = intent.dateTime else {
            completion(.needsValue())
            return
        }
        completion(.success(with: range))
    }

    func handle(intent: TideAtTimeIntent, completion: @escaping (TideAtTimeIntentResponse) -> Void) {
        guard let report = tideAtTimeReport(range: intent.dateTime) else {
            let response = TideAtTimeIntentResponse(code: .failure, userActivity: nil)
            response.report = "I couldn't get the tide for that day and time."
            completion(response)
            return
        }

        let response = TideAtTimeIntentResponse(code: .success, userActivity: nil)
        response.report = report
        completion(response)
    }

    /// A full day and time reads as the tide at that moment; a date on its own
    /// reads as that day's highs and lows.
    private func tideAtTimeReport(range: INDateComponentsRange?) -> String? {
        guard let range else { return nil }

        guard let components = range.startDateComponents else { return nil }
        let includesTime = components.hour != nil || components.minute != nil
        guard let date = Calendar.current.date(from: components) else { return nil }

        let (station, units) = selectedStationAndUnits()
        if includesTime {
            return TideReportProvider.report(station: station, units: units, at: date).text
        }
        return TideReportProvider.dayReport(station: station, units: units, date: date)
    }

    override func handler(for intent: INIntent) -> Any {
        // This is the default implementation.  If you want different objects to handle different intents,
        // you can override this and return the handler you want for that particular intent.

        return self
    }

    private func currentReport() -> String {
        let (station, units) = selectedStationAndUnits()
        return TideReportProvider.report(station: station, units: units).text
    }

    private func eventReport(kind: TideEventKind) -> String {
        let (station, units) = selectedStationAndUnits()
        return TideReportProvider.nextEventReport(
            kind: kind,
            station: station,
            units: units
        ).text
    }

    private func selectedStationAndUnits() -> (String, SDTideUnitsPref) {
        let legacy = config.settings.legacyMode
        appStateRepo.loadSavedState(isLegacy: legacy)

        let favorites = (appStateRepo.favoriteLocations(isLegacy: legacy).array as? [SDFavoriteLocation]) ?? []
        let station: String
        if favorites.indices.contains(appStateRepo.locationPage),
           let name = favorites[appStateRepo.locationPage].locationName {
            station = name
        } else {
            station = TideReportProvider.defaultStation
        }

        let units: SDTideUnitsPref = config.settings.unitsPref == "US" ? .US : .METRIC
        return (station, units)
    }
}
