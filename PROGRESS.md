# Hamma watch face progress

Updated 2026-12-21 · Forerunner 970 (`fr970`) · Connect IQ SDK 9.3.1

## Resume here

**Next step — verify HRV on the physical watch.** The owner wants the centre field to match
**HRV Status → Last Night Avg** in milliseconds. The implementation is on `main` in
[`51effac`](https://github.com/medbsl/HammaGarmin/commit/51effac13d01617f6b3de77339e5b4192eef6c32).
Live Garmin authentication, sync and the on-watch comparison are still unverified.

1. Follow the [USB installation](README.md#copy-it-to-the-watch) and [HRV setup](README.md#hrv).
   Use `bin/HammaGarmin.prg`. The copy at the repository root predates the HRV change.
2. Have the owner enter their personal key locally through [Setup HRV.command](tools/Setup%20HRV.command).
   The generated `bin/HammaGarmin.SET` contains the readable key. Keep it off Git and out of chat.
3. After a night with HRV data, sync Garmin Connect, hold **HRV** on Hamma and allow for the
   five-minute background limit. Compare the number with **Last Night Avg** for the same day.
4. If the field stays at `--`, check the settings filename, key expiry and sync first. For a fresh
   diagnostic log, create `GARMIN/APPS/LOGS/HAMMAGARMIN.TXT` on the watch, then refresh again.
   Record the failing stage and response code here. The two local `HAMMAGARMIN.TXT` files
   relate to the previous build.

## What changed

- The original 24-second wrist samples often failed and could leave an old value on screen.
  The new face uses Garmin’s synced overnight summary exclusively. It ignores the old `hrv`
  cache, Wellness Companion, the seven-day average and the five-minute high.
- The [Connect IQ complications API](https://developer.garmin.com/connect-iq/api-docs/Toybox/Complications.html)
  has no native HRV Status field. [HammaHrv.mc](source/HammaHrv.mc) exchanges the personal key
  for a token and reads `hrvSummaries[].lastNightAvg` for today’s local `calendarDate` from the
  [Garmin Connect Personal API](https://developer.garmin.com/gc-developer-program/personal/swagger-docs/).
- [HammaApp.mc](source/HammaApp.mc) schedules retries on the hour and half hour. Once today's
  result is cached in `hrvNight`, only a long press requests another fetch that day.
  [HammaView.mc](source/HammaView.mc) shows `...` during a manual refresh and `--` when
  today's value is missing. A failed refresh keeps today's valid result until local midnight.

## Verification at 51effac

- Signed release build succeeded. See the [build and test commands](README.md#build).
  All 30 [simulator tests](source/HammaTests.mc) passed. On this Mac, `monkeydo` exited
  with code 1 even when the summary reported `PASSED (passed=30, failed=0, errors=0)`.
- The Mac setup helper produced an SDK-compatible settings file with a dummy key.
  A local server verified both request paths and authorization headers. The simulator rejected
  the local HTTP response and did not complete the HTTPS test. Sample responses supplied
  directly to the callbacks produced 47 ms for last night with a 53 ms weekly average.
- The previous in-progress wrist measurement changes are backed up locally in
  `bin/claude-before-hrv-status.patch` against `2a22655`. The backup is outside Git.
