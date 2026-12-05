//
//  WatchTideComplicationBundle.swift
//  WatchTideComplication
//
//  Created by Michael Parlee on 12/3/26.
//

import WidgetKit
import SwiftUI

@main
struct WatchTideComplicationBundle: WidgetBundle {
    var body: some Widget {
        WatchTideComplication()
        TideChartComplication()
        TideNextEventComplication()
    }
}
