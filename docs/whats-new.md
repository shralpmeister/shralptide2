# What's new

## Getting started

A new install opens with a nearby-station picker. ShralpTide lists the
closest tide stations, preselects the nearest one, and falls back to browsing
regions or La Jolla when location isn't available. Upgrades keep the station
that is already selected.

## Ask Siri for the tide

ShralpTide can answer tide questions with Siri. Each phrase is added per
device, so you can choose only the ones you want.

1. Open ShralpTide and tap the **gear** in the bottom bar.
2. In the **Siri** section, tap a shortcut:
   - **Current tide** — “What’s the tide?”
   - **Next high tide** — “When’s the next high tide?”
   - **Next low tide** — “When’s the next low tide?”
   - **Next tide** — “When’s the next tide?”
   - **Tide at a day and time** — “What’s the tide tomorrow at 3 PM?”
3. Tap **Add to Siri**. The suggested phrase is filled in; change it if you
   like.
4. Ask Siri: **“Hey Siri, what’s the tide?”**

For a specific day, name the day or say “next” and a day: “What’s the tide
Friday at 6 AM?” or “What’s the tide next Tuesday?” Without a time, Siri
reads that day’s highs and lows.

Siri reserves plain “what’s the tide” questions for its own answer, so name
the app: “Ask ShralpTide for the tide tomorrow at 7 AM.”


Siri uses the station selected in the app. For example:

> “The tide at La Jolla is 0.1 feet and rising. The next high tide is
> 3.6 feet at 7:45 PM.”

The same shortcuts are available from the Favorites list, and the Shortcuts
app can also run the **Tide Report** action.

## Tide on the Lock Screen

1. Long-press the Lock Screen and tap **Customize**.
2. Choose the Lock Screen, then tap the widget area.
3. Find **ShralpTide** and choose **circular**, **rectangular**, or
   **inline**.

The circular gauge is a water-level gauge: the left number is the low, the
right number is the high, and the marker shows the current level between
them. “Low” and “high” are the events that bracket the current reading, so
the gauge stays meaningful while the tide is rising or falling.

The Lock Screen widget reads a compact snapshot that the app writes when it
opens, when the selected station or units change, and again in the background
so the reading stays current without opening the app.

## Watch

- **Watch face:** customize the face and choose **Tide Now**, **Tide
  Chart**, or **Tide Next Event**.
- **Smart Stack:** open the stack, tap **Edit**, then add **Tide Now**.
- The watch widget follows the station selected in the watch app.
- Older ShralpTide complications do not update on their own. If one looks
  blank, remove it from the watch face and add it again; the watch app also
  shows this tip once after updating.

## Favorites and Settings

The favorites list now uses the same list style as Settings: tap a station to
use it, swipe to remove one, and use **Add Station** to pick a station from
the map or browse by region. Siri phrases are added from the same sheet.

The in-app **Settings** screen collects Siri setup, a link to the iOS Settings
app, and the app version and build. The version and build values can be
selected and copied when reporting a problem.

## Smaller improvements

- One-decimal tide readings now round correctly. For example, `1.15` shows
  as `1.2` instead of `1.1`.
- The circular Lock Screen and watch gauges both use the low and high that
  bracket the current level.
- The watch corner complication keeps its low and high labels while showing
  the current height, unit, and direction.
- The placeholder version row was removed from the iOS Settings app, where it
  had shown raw build tokens since the version script was retired.
