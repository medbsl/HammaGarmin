# Hamma – Garmin Forerunner 970

<p align="center"><img src="docs/images/hamma-watch.png" width="380" alt="Hamma watch face on a Forerunner 970"></p>
<p align="center"><sub>Simulator preview with sample data (HRV shows "--" until the face has measured it on the watch).</sub></p>

A custom watch face showing steps (with a goal arc), floors, a 3-day date strip, weather,
week number, time with seconds, date, heart rate, HRV, VO2 Max (running) and battery (with a rim arc).

Its colour follows the sun: white from sunrise to sunset, amber after sunset, and red between the
bedtime and wake time set in your Garmin user profile. The steps arc (top) is blue and the battery
arc (bottom) green, except during those sleep hours, when they turn red too. With the wrist down (always-on display) the
whole face stays visible at half brightness, without seconds, to stay under Garmin's AMOLED limit.

Garmin doesn't let watch faces read its HRV Status, so the face measures HRV itself: at every full and
half hour (08:00, 08:30, 09:00, …) it listens to the wrist heart sensor for about 24 seconds and shows the result (rMSSD, in ms). It's a
short spot reading, noisier than Garmin's overnight HRV, and most accurate when you're still.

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
SDK="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/<your SDK folder>/bin"
"$SDK/monkeyc" -d fr970 -f monkey.jungle -o bin/Hamma.prg -y developer_key
```
The finished face is `bin/Hamma.prg`.

Preview it in the simulator:
```bash
"$SDK/connectiq"                          # opens the simulator
"$SDK/monkeydo" bin/Hamma.prg fr970       # loads the face into it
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
4. Copy `bin/Hamma.prg` into it. If an older `HrvFace.prg` is there, delete it.
5. Unplug the watch. It installs the face; it may take a few seconds.
6. On the watch: hold the middle-left button from the watch face → **Watch Face** → pick **Hamma**.

## HRV
Nothing to set up: the first reading comes right after you choose the face (Garmin allows one
background run every 5 minutes at most), then at every :00 and :30. A failed reading keeps the last value.

To see what each measurement did, create an empty file in `GARMIN/APPS/LOGS` on the watch, named
after the `.prg` you copied (`HAMMAGARMIN.TXT` for `HammaGarmin.prg`). Each attempt adds
`08:30 measuring, next at 09:00`, then a result like `08:30 24 beats [3, 4, 5, 4, 4, 4], HRV 42`
(the numbers in brackets are the beats in each 4-second part of the measurement). `HRV null` means too few clean
heartbeats came through; a `measuring` line with no result after it means the watch sent no heartbeat
data at all. (The simulator never sends this data, so this can only be checked on the watch.)

Optional: until the face has its own reading, it shows HRV from the **Wellness Companion** app
(Connect IQ store) if that's installed. Set it up with your intervals.icu Athlete ID and API key
in its settings, then open it on the watch and press START.

## Using the face
Touch and hold an item on the face to open its Garmin screen: steps, floors, the date strip (calendar),
weather, heart rate, VO2 Max and battery. HRV opens Wellness Companion (Garmin doesn't let watch faces
open its HRV Status screen). A plain tap does nothing: Garmin only passes touch-and-hold to watch faces.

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
