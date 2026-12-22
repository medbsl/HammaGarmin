# Hamma watch face progress

Updated 2026-12-22 · Forerunner 970 (`fr970`) · Connect IQ SDK 9.3.1

## Resume here

**HRV works on the watch (owner, 2026-12-22).** Next step: the owner checks the number against
**HRV Status → Last Night Avg** for the same morning.

- The first copy of `HammaGarmin.SET` was followed by a "media error" on the watch, and after the new
  .prg was copied the face showed `KEY`. Copying the .SET into `GARMIN/APPS/SETTINGS` again fixed it.
  Unconfirmed whether the error or the .prg replacement removed the file. The local .SET has the same
  layout as the simulator's own settings files.

1. Copy `bin/HammaGarmin.prg` to `GARMIN/APPS` ([USB installation](README.md#copy-it-to-the-watch)).
2. The owner creates a key and runs [Setup HRV.command](tools/Setup%20HRV.command) ([HRV setup](README.md#hrv)).
   That writes `bin/HammaGarmin.SET`, which holds the key in readable form. Keep it out of Git and chat.
3. Copy `HammaGarmin.SET` to `GARMIN/APPS/SETTINGS`, then sync the watch. The value comes at the next :00 or :30.
4. If the field stays at `--`, create `GARMIN/APPS/LOGS/HAMMAGARMIN.TXT`, wait for the next :00 or :30
   and read the log: it names the failing stage (token or summary) and the response code.

## What changed

- The 24-second wrist measurement was dropped. The watch log at 11:10–13:00 on 2026-12-21
  showed 0 heartbeat intervals on every run, so it never produced a value.
- [HammaHrv.mc](source/HammaHrv.mc) uses Garmin's [Personal API](https://developer.garmin.com/gc-developer-program/personal/personal-api)
  (launched October 2026). It sends a POST to `/personalapitoken-service/personal-api/personal-api-key/token` with
  `Authorization: ApiKey <key>`. The reply is the raw token as plain text. Then it sends a GET to
  `/hrv-service/hrv/daily/{yesterday}/{today}` with `Bearer <token>` and reads `hrvSummaries[].lastNightAvg`.
  The URLs and headers match Garmin's [Python client](https://github.com/garmin/connect-personal-api-python).
  The field names `calendarDate` and `lastNightAvg` are not confirmed by any public doc.
- The face shows `KEY` when no key is set. It shows yesterday's average as `HRV -1D` until today's
  syncs.
- [HammaApp.mc](source/HammaApp.mc) fetches at every :00 and :30 until today's value is cached,
  then stops for the day. The owner asked on 2026-12-22 to drop the touch-and-hold refresh and only
  show last night's HRV, so holding HRV now does nothing and `...` is gone.

## Verification on 2026-12-22

- All 28 [simulator tests](source/HammaTests.mc) pass after the hold refresh was removed. The release build has no warnings.
- In the simulator the face showed `KEY` with no key, and `HRV -1D` / `42` with yesterday's value
  stored. Both fit between the heart and VO2 icons.
- Not yet verified: a real token exchange and HRV fetch. The simulator can't do it without a key.
