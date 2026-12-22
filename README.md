# Hamma – Garmin Forerunner 970

<p align="center"><img src="docs/images/hamma-watch.png" width="380" alt="Hamma watch face on a Forerunner 970"></p>
<p align="center"><sub>Simulator preview with sample data (HRV shows "--" until Garmin Connect has synced last night’s average).</sub></p>

A custom watch face showing steps (with a goal arc), floors, a 3-day date strip, weather,
week number, time with seconds, date, heart rate, HRV, VO2 Max (running) and battery (with a rim arc).

Its colour follows the sun: white from sunrise to sunset, amber after sunset, and red between the
bedtime and wake time set in your Garmin user profile. The steps arc (top) is blue and the battery
arc (bottom) green, except during those sleep hours, when they turn red too. With the wrist down (always-on display) the
whole face stays visible at half brightness, without seconds, to stay under Garmin's AMOLED limit.

**HRV** shows **HRV Status → Last Night Avg** in milliseconds. Garmin’s
[Connect IQ complications](https://developer.garmin.com/connect-iq/api-docs/Toybox/Complications.html)
don’t expose this value on the watch. Hamma reads `lastNightAvg` from the
[Garmin Connect Personal API](https://developer.garmin.com/gc-developer-program/personal/swagger-docs/)
after you sync. [Set up HRV](#hrv) once after installation.

## What you need
- The [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/). Open it, download the latest SDK,
  and under Devices download the **Forerunner 970**.
- [VS Code](https://code.visualstudio.com/) with the **Monkey C** extension (by Garmin), or just a terminal.
- A developer key to sign the build. Every developer makes their own; it is **not** in this repo
  (it's listed in `.gitignore`). Keep it private and keep using the same one.

### Make a developer key (once)
In VS Code: Command Palette → **Monkey C: Generate a Developer Key**, and save it as `developer_key` in this folder.

Or in a terminal, in this folder:
```bash
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key -nocrypt
```

## Build
**In VS Code:** open this folder, then Command Palette → **Monkey C: Build for Device** → choose **fr970**.
To preview first, use **Run → Run Without Debugging**: it builds the face and opens it in the simulator.

**In a terminal:**
```bash
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")/bin"
"$SDK/monkeyc" -d fr970 -f monkey.jungle -o bin/HammaGarmin.prg -y developer_key
```
The finished face is `bin/HammaGarmin.prg`.

Preview it in the simulator:
```bash
"$SDK/connectiq"                          # opens the simulator
"$SDK/monkeydo" bin/HammaGarmin.prg fr970       # loads the face into it
```

Run the unit tests (simulator must be open):
```bash
"$SDK/monkeyc" -d fr970 -f monkey.jungle -o bin/HammaTest.prg -y developer_key --unit-test
"$SDK/monkeydo" bin/HammaTest.prg fr970 -t
```

## Copy it to the watch
1. Connect the watch to your computer with its USB cable.
2. Open the watch's storage:
   - **Mac:** the watch doesn't show up in Finder. Install [OpenMTP](https://openmtp.ganeshrvel.com/) and open it.
     (Quit Garmin Express first if it's running; it can block the connection.)
   - **Windows:** open File Explorer; the watch appears as a device.
3. Go to the `GARMIN/APPS` folder on the watch.
4. Copy `bin/HammaGarmin.prg` into it. If an older `HrvFace.prg` is there, delete it.
5. Unplug the watch. It installs the face; it may take a few seconds.
6. On the watch: hold the middle-left button from the watch face → **Watch Face** → pick **Hamma**.

## HRV
For a USB installation, the watch needs a separate settings file with your personal key.
This is different from the developer key used to sign the watch face.

1. Install `HammaGarmin.prg` as above and select Hamma once.
2. Sign in to [Garmin Connect → Personal API Key](https://connect.garmin.com/app/settings/personalApiToken),
   create a key and copy it. [Garmin shows it only once](https://developer.garmin.com/gc-developer-program/personal/personal-api/).
3. On the Mac with the SDK installed, double-click [Setup HRV.command](tools/Setup%20HRV.command).
   Paste the key at the hidden prompt and press Return. The launcher uses the SDK to create
   `bin/HammaGarmin.SET`. **Keep this file private.** It contains the key in readable form.
4. Reconnect the watch and copy `HammaGarmin.SET` to `GARMIN/APPS/SETTINGS/`.
   If your installed .prg has another filename, rename the .SET to match its base name.
5. Disconnect and sync the watch in Garmin Connect. Within half an hour the field shows the number from
   **HRV Status → Last Night Avg**. Repeat steps 2–5 when the key expires. If the field shows `KEY`
   after you copy a new .prg, copy the .SET again.

Hamma never measures HRV itself: it shows Garmin's overnight average, so the number changes once a day.
It checks at startup and at every :00 and :30 until today's average has synced, then stops asking
for the day. The watch downloads it through Garmin Connect on your phone, so keep the phone nearby.
A failed check keeps the last result.

| The field shows | Meaning |
|---|---|
| a number | last night's average |
| `HRV -1D` and a number | yesterday's average; today's hasn't synced yet |
| `--` | no average for today or yesterday yet |
| `KEY` | no key on the watch: copy the .SET (step 4) |

If the field stays at `--` after syncing, check the .SET filename and the key's expiry date. For details,
create an empty `GARMIN/APPS/LOGS/HAMMAGARMIN.TXT` on the watch and wait for the next :00 or :30.
Hamma writes a line only when something fails, and never logs the key:
- `HRV token request failed: 401`: Garmin refused the key (wrong or expired). Make a new one.
- `HRV summary unavailable: 200`: Garmin answered, but has no average for last night yet.
- A negative code, e.g. `-104`: the watch couldn't reach the phone.

## Using the face
Touch and hold an item on the face to open its Garmin screen: steps, floors, the date strip (calendar),
weather, heart rate, VO2 Max and battery. Holding HRV does nothing: Garmin doesn't let watch faces open
HRV Status. A plain tap does nothing either: Garmin only passes touch-and-hold to watch faces.

## Font
The font is Russo One (SIL Open Font License, see `resources/fonts/OFL.txt`). To change font sizes,
edit `tools/make_fonts.py` and run:
```bash
pip install Pillow
python3 tools/make_fonts.py tools/fonts/RussoOne-Regular.ttf resources/fonts
```

## License
MIT, see [`LICENSE`](LICENSE). The Russo One font keeps its own SIL Open Font License
(`resources/fonts/OFL.txt`).
