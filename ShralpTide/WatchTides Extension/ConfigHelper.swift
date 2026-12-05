//
//  ConfigHelper.swift
//  ShralpTide2
//
//  Created by Michael Parlee on 11/6/16.
//
//

import Foundation
import WatchTideFramework

class ConfigHelper {
    public static let SelectedStationKey = "selected_station"
    public static let SelectedUnitsKey = "units_preference"
    public static let FavoritesKey = "favorite_locations"

    private static let USUnitsString = "US"
    private static let MetricUnitsString = "metric"

    public static let sharedInstance = ConfigHelper()

    private let defaults = UserDefaults.standard
    private let groupDefaults = UserDefaults(suiteName: "group.com.shralpsoftware.shared.config")

    var selectedStationUserDefault: String? {
        get {
            return defaults.string(forKey: ConfigHelper.SelectedStationKey)
        }
        set {
            defaults.set(newValue, forKey: ConfigHelper.SelectedStationKey)
            groupDefaults?.set(newValue, forKey: ConfigHelper.SelectedStationKey)
        }
    }

    var selectedUnitsUserDefault: SDTideUnitsPref? {
        get {
            let unitsString = defaults.string(forKey: ConfigHelper.SelectedUnitsKey)
            return unitsString == ConfigHelper.MetricUnitsString ? SDTideUnitsPref.METRIC : SDTideUnitsPref.US
        }
        set {
            let value = newValue == SDTideUnitsPref.US ? ConfigHelper.USUnitsString : ConfigHelper.MetricUnitsString
            defaults.set(value, forKey: ConfigHelper.SelectedUnitsKey)
            groupDefaults?.set(value, forKey: ConfigHelper.SelectedUnitsKey)
        }
    }

    var favoriteLocationsUserDefault: [String]? {
        get {
            return defaults.array(forKey: ConfigHelper.FavoritesKey) as? [String]
        }
        set {
            defaults.set(newValue, forKey: ConfigHelper.FavoritesKey)
        }
    }

    private init() {
        // Existing installs may only have these in the app's own defaults.
        // Mirror them into the shared suite so the widget extension can read
        // the selected station and units without waiting for a sync.
        if let station = defaults.string(forKey: ConfigHelper.SelectedStationKey) {
            groupDefaults?.set(station, forKey: ConfigHelper.SelectedStationKey)
        }
        if let units = defaults.string(forKey: ConfigHelper.SelectedUnitsKey) {
            groupDefaults?.set(units, forKey: ConfigHelper.SelectedUnitsKey)
        }
    }

    public func provision(message: [String: Any]) {
        if selectedStationUserDefault == nil {
            selectedStationUserDefault = message["selected_station"] as? String
        }
        setSelectedUnits(units: message["units_preference"] as? String)
        favoriteLocationsUserDefault = message["favorite_locations"] as? [String]

        if let data = message["usage_profile"] as? Data {
            TideUsageProfile.merge(from: data)
        }
    }

    func setSelectedUnits(units: String?) {
        selectedUnitsUserDefault = units == "metric" ? SDTideUnitsPref.METRIC : SDTideUnitsPref.US
    }
}
