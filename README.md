# Hamma – Garmin Forerunner 970

A custom amber watch face showing steps (with a goal arc), floors, a 3-day date strip, weather,
week number, time with seconds, date, heart rate, HRV, VO2 Max (running) and battery (with a rim arc).

The font is Russo One (SIL Open Font License, see resources/fonts/OFL.txt). To change font sizes,
edit tools/make_fonts.py and run: python3 tools/make_fonts.py tools/fonts/RussoOne-Regular.ttf resources/fonts
(needs Pillow: pip install Pillow).

HRV comes from the **Wellness Companion** app (Connect IQ store), which gets it from intervals.icu.
Garmin doesn't let watch faces read HRV directly.

## Build
1. Install the Connect IQ SDK Manager (developer.garmin.com/connect-iq/sdk), then download the latest SDK and the Forerunner 970 device.
2. Install VS Code and the "Monkey C" extension (by Garmin).
3. In VS Code, open the Command Palette and run: Monkey C: Generate a Developer Key.
4. Open this folder, then run: Monkey C: Build for Device, and choose fr970. You get Hamma.prg.
   (You can also test it first with Run > Run Without Debugging, which opens the simulator.)

## Install on the watch
Copy Hamma.prg into GARMIN/APPS on the watch over USB (if an older HrvFace.prg is there, delete it).
On Windows, use File Explorer. On a Mac, use OpenMTP.

## HRV setup
intervals.icu: connect Garmin, then copy your Athlete ID and API key.
Wellness Companion settings: enter the Athlete ID and API key.
On the watch: open Wellness Companion and press START to sync.

Touch and hold an item on the face to open its Garmin screen: steps, floors, the date strip (calendar),
weather, heart rate, VO2 Max and battery. HRV opens Wellness Companion (Garmin doesn't let watch faces
open its HRV Status screen). A plain tap does nothing: Garmin only passes touch-and-hold to watch faces.
