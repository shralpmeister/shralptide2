---
layout: default
title: Release notes
description: What changed in ShralpTide 4.2.0.
---
# Release notes

## 4.2.0

### Tide on the Lock Screen

- Circular, rectangular, and inline tide widgets for the Lock Screen.
- The circular gauge shows the low on the left, the high on the right, and
  the current level between them.
- The widget refreshes itself in the background, so it stays current without
  opening the app.

### Apple Watch

- Watch complications are rebuilt for the new widget system: **Tide Now**,
  **Tide Chart**, and **Tide Next Event**.
- The corner complication shows the current height, unit, and direction with
  a curved gauge and low and high labels.
- The circular complication uses the same semicircular gauge as the Lock
  Screen widget.

### In the app

- New installs open with a nearby-station picker that preselects the closest
  station. Upgrades keep the station that is already selected.
- The favorites list and Settings now share the same list style. Add stations
  from the map or a region list, swipe to remove one, and set up Siri in the
  same place.
- Settings shows the app version and build, which can be copied when
  reporting a problem.
- One-decimal tide readings now round correctly: `1.15` shows as `1.2`
  instead of `1.1`.

### After updating

Older ShralpTide complications on a watch face do not update on their own. If
one looks blank, remove it from the watch face and add it again. The watch app
shows this tip once after updating.
