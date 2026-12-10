//
//  ContentView.swift
//  WatchTides Extension
//
//  Created by Michael Parlee on 4/25/21.
//

import SwiftUI
import WatchTideFramework

struct ContentView: View {
    @ObservedObject
    var extDelegate = ExtensionDelegate.shared

    @AppStorage(
        "hasSeenWatchComplicationUpdate",
        store: UserDefaults(suiteName: "group.com.shralpsoftware.shared.config")
    )
    private var hasSeenWatchComplicationUpdate = false

    /// Follow the units of the tide data actually on screen, so a settings
    /// change never pairs old heights with a new unit symbol.
    private var displayUnits: SDTideUnitsPref {
        extDelegate.tides?.unitShort == "m" ? .METRIC : .US
    }

    var body: some View {
        let today = Date()
        if extDelegate.tides == nil {
            Text("Syncing. Make sure iPhone is nearby.")
                .lineLimit(3)
                .padding()
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.gray))
        } else {
            NavigationStack {
                List {
                    if !hasSeenWatchComplicationUpdate {
                        Section {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Complications changed")
                                    .font(.headline)
                                Text(
                                    "If a ShralpTide complication looks blank, remove it "
                                        + "from the watch face and add it again."
                                )
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)

                            Button("Got It") {
                                hasSeenWatchComplicationUpdate = true
                            }
                        }
                    }

                    NavigationLink(extDelegate.tides?.shortLocationName ?? "No station selected", destination: StationSelectionView())
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)

                    HStack {
                        Spacer()
                        Text(extDelegate.currentTideDisplay)
                            .font(.largeTitle)
                        Spacer()
                    }

                    WatchChartView(tide: extDelegate.tides!, time: extDelegate.currentTime)
                        .frame(height: 60)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .clipShape(RoundedRectangle(cornerRadius: 5))

                    let todaysEvents = extDelegate.tides?.events.filter { event in
                        event.eventTime?.startOfDay() == today.startOfDay()
                    }

                    ForEach(todaysEvents!, id: \.eventTime) { event in
                        HStack {
                            Text(String.localizedTime(tideEvent: event))
                            Spacer()
                            Text(event.eventTypeDescription)
                            Spacer()
                            Text(String.tideFormatString(value: event.eventHeight, units: displayUnits))
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.1)
                    }
                }
            }
            .navigationBarTitle("Tides")
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
