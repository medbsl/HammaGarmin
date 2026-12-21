# HRV Face – amber redesign

## Intent
Restyle HRV Face (Forerunner 970, 454×454 AMOLED) to the look of a reference photo:
one amber colour, a square-style font, and sections split by thin lines.
HRV stays on the face and sits directly under the date line.

## Layout (top to bottom)
```
          · · · · · · · · · ●
     0%        👣 1240        100%      dotted arc = steps vs. daily goal, number = steps
  ───────────────────────────────────
   ⌐ 3  │ 20  [21]  22 │ ☁ 11°         floors · yesterday/today(boxed)/tomorrow · weather
        │ SUN  MON  TUE│
   52        05:38         00          ISO week number · time · seconds
   WEEK                    SEC
  ─────────── 21 DEC ───────────        date set into the divider
    ♥ 75   │   HRV 48   │  BB 62       heart rate · HRV · Body Battery
  ───────────────────────────────────
            ▭ 94%
     ╰──────────────────●              solid arc = battery
```

## Decisions made with the user
- HRV takes the middle slot of the row under the date (option B).
- Font: a free, open-licence (OFL) square-style font converted to watch bitmap fonts (option 2).

## Proposals the user didn't object to
- Row slots: heart rate | HRV | VO2 Max (running). (Changed from Body Battery after review: its icon read as a second battery.)
- Removed: sleep score, training status, next calendar event.
- Tapping the HRV slot still opens Wellness Companion.
- Always-on mode: same minimal time + HRV as today, recoloured dim amber, still shifting for burn-in.

## Approaches considered (font)
1. Built-in Roboto: no extra build step, but round and soft, so it doesn't look like the reference.
2. **Chosen:** an OFL font (Russo One or Exo 2, whichever looks closer once rendered) converted with a
   small Python/Pillow script into three BMFont sizes: big time digits, medium values, small labels.
   Costs a font build step and some of the 128 KB watch-face memory.

## Goals
- Looks like the reference: amber on black, square digits, dividers, two rim arcs.
- HRV is easy to read and tap.
- Fits the 128 KB memory limit with headroom.

## Non-goals
- Copying the reference face's own font or icons. Icons are drawn in code (heart, footprints,
  stairs, weather, battery).
- Languages other than English (fonts only contain A–Z, digits and a few symbols).
- Settings or colour themes.

## Constraints
- Seconds only update while the face is fully awake (a few seconds after a wrist raise); in
  always-on mode the minimal layout is shown instead. This is a platform limit on AMOLED.
- Custom fonts take the colour set with `dc.setColor`, so one font file serves all colours.
- Data sources: steps, step goal and floors from `ActivityMonitor.getInfo()`; weather from
  `Weather.getCurrentConditions()`; HR and Body Battery as today; HRV from the Wellness Companion
  complication as today; week number computed in code (ISO 8601).

## Left to the builder
- Exact positions and font pixel sizes, tuned in the simulator against the reference.
- Amber shades (main text vs. dimmer dividers and arc dots).
- Which weather conditions get which icon (a small set: sun, cloud, rain, snow).

## Files
- `source/HrvFaceView.mc`: new drawing code.
- `source/HrvFaceDelegate.mc`: tap area becomes the HRV slot (x and y).
- `resources/fonts/`: generated `.fnt` + `.png`, font definitions, OFL licence text.
- `tools/make_fonts.py`: regenerates the fonts from the TTF.
- `README.md`: updated description of what the face shows.
