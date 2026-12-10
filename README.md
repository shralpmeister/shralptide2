<img src="icon.png" width="100" height="100"/>

ShralpTide2  
-----------
A tide clock and tide predictor for mobile devices.

Introduction
------------

ShralpTide2 provides a reduced feature set of the excellent Unix
command line tide tool, XTide, in a format accessible to the casual
beachgoer on Apple mobile devices including iPhone, iPad, and Apple Watch.

What's new
----------

See [docs/whats-new.md](docs/whats-new.md) for the latest features:
Siri tide shortcuts, Lock Screen widgets, watch complications, and a
refreshed station and favorites experience. The full list is in
[docs/release-notes.md](docs/release-notes.md).

Hardware and operating system requirements
------------------------------------------

ShralpTide2 runs on iPhone, iPad, and Apple Watch. It requires iOS 17 or
later and watchOS 10 or later.

ShralpTide2 can be installed from the App Store or built from source with a
current version of Xcode, which includes the iOS and watchOS simulators.

Usage
-----

Launching ShralpTide2 will bring up a utility style interface with the current
tide level for the selected location displayed at the top and each tide event
for the day displayed at the bottom.

Scroll horizontally in the bottom half of the screen to show tide events for
the next few days. Dots at the bottom of the screen show
the number of pages -- the highlighted dot showing the position of the
current page.

Turning the device from a portrait to landscape orientation will display a
plot of the tidal movement for the selected day. If the present day is 
selected a red line or cursor indicates the current time. In the bar at the
top of the screen the tide level and associated time are displayed. Touching 
the screen causes the cursor to jump to the point of contact and the tide
shown at the top of the screen changes to reflect the tide level at the 
point in time nearest the cursor. This works the same for the following days
except that the cursor rests on midnight instead of the current time. New
in ShralpTide2 are sunrise, sunset and moonrise, moonset times. They are
displayed in the header of the landscape plot screen. Daylight hours are
plotted with a blue background and moonlit hours are plotted with a trans-
parent white overlay.

When ShralpTide2 is first launched after installation the station picker
lists the tide stations nearest you and preselects the closest one. You can
also browse every station in the local database by country and region. To
change the station later, tap the list icon in the bottom bar, choose a
station, or use Add Station to pick one from the map or the region list. The
last tide station selected will be remembered as long as ShralpTide2 remains
installed on the device.

Tap the gear in the bottom bar to open ShralpTide's Settings screen. It
includes Siri tide shortcuts, a link to the iOS Settings app (units of
measure, number of days, currents, and legacy data), and the app version and
build.

Siri
----

ShralpTide can answer tide questions with Siri. The phrases are added per
device, so you can choose the ones you want.

1. Tap the gear and find the Siri section.
2. Tap Current tide, Next high tide, Next low tide, Next tide, or Tide at a
   day and time.
3. Tap Add to Siri; the suggested phrase is pre-filled.
4. Ask, for example, "Hey Siri, what's the tide?" or "When's the next high
   tide?"

For a specific day, name the day or say "next" and a day, with or without a
time: "What's the tide tomorrow at 3 PM?", "What's the tide Friday at 6 AM?",
or "What's the tide next Tuesday?" A day and time reads the tide at that
moment; a day on its own lists that day's highs and lows.

Siri reserves plain "what's the tide" questions for its own answer, so name
the app: "Ask ShralpTide for the tide tomorrow at 7 AM."


Lock Screen
-----------

Long-press the Lock Screen, tap Customize, and add a ShralpTide widget in the
circular, rectangular, or inline slot. The circular gauge shows the low on
the left, the high on the right, and the current level between them.

Apple Watch
-----------

If you have paired an Apple Watch with your iPhone, ShralpTide2 will be
installed on the watch automatically.

To see the current tide level on your watch face you must customize the
watch face and select a ShralpTide complication. 

There are tide complications
for just about every watch face and complication style. It's just a matter 
of selecting the one that best suits your preferences.

On watchOS 10 or later, the tide widget can also be added to the Smart Stack.
Open the Smart Stack, scroll to the bottom, choose Edit, then add Tide Now. The
widget follows the station selected in the watch app and asks the system to
raise it around high and low tide and at times you typically check. If an older
ShralpTide complication on a watch face looks blank, remove it and add it
again; the watch app shows this tip once after updating.


Building from source
--------------------

ShralpTide builds with Xcode on macOS and has no external package
dependencies. The workspace includes the app project and the
`ShralpTideFramework` project that provides the tide engine.

1. Clone the repository:

       git clone https://github.com/shralpmeister/shralptide2.git

2. Open `ShralpTide.xcworkspace` in Xcode.
3. Select the **ShralpTide2** scheme and an iOS simulator or a connected
   iPhone, then press Run.
4. To run on a device, choose your development team under
   **Signing & Capabilities** for the app, the watch app, and each extension,
   and change the bundle identifiers if they conflict with the App Store copy.
5. The watch app and widget extensions are embedded in the iPhone app, so
   installing on the iPhone also installs them on a paired Apple Watch.

The `TideUnitsTests` scheme runs the unit tests on an iOS simulator.

The app targets iOS 17 and later, and the watch app targets watchOS 10 and
later.

Acknowledgements
----------------

Thanks to Dave Flater of XTide fame for providing excellent free software
and writing awesome FAQs.

Thanks to all the XTide contributors.

Thanks to my wife Larissa and my children Alexander and Dasha.

Contact Info
------------

Mike Parlee
[shralpmeister@icloud.com](mailto://shralpmeister@icloud.com)
