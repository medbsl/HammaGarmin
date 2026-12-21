# Amber Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redraw HRV Face in the amber, sectioned style of the reference photo, with HRV in the middle slot under the date.

**Architecture:** One view class (`HrvFaceView.mc`) draws everything with `dc` calls; icons are drawn with primitives. Three custom BMFont fonts are generated from an OFL TTF by a Pillow script and loaded in `onLayout`. Pure date logic (ISO week) is a module-level function so it can be unit-tested.

**Tech Stack:** Monkey C, Connect IQ SDK 9.3.1, device fr970 (454×454 AMOLED, API 4.2+), Python 3 + Pillow (font tool only).

**Spec:** `docs/superpowers/specs/2026-12-21-amber-redesign-design.md`

## Global Constraints
- Device: fr970 only; watch-face memory limit 131072 bytes.
- One amber colour for content; a dimmer amber for dividers / arc track.
- Font characters: `0-9 A-Z : % ° - .` and space only (English only).
- No copying of the reference face's font or icons.
- Not a git repo: no commit steps.

## Review Focus
- HRV missing (Wellness Companion not installed / no value yet): middle slot shows `HRV` label and `--`, never crashes.
- Weather unavailable (no phone): right cell shows `--°` with a neutral cloud icon.
- Step goal 0 or null: arc shows empty track, number still shows steps.
- 12-hour clock setting: time shows `05:38`-style hour without leading-zero surprises (keep current `timeStr`).
- ISO week edge days: 1 Jan 2027 (Fri) → week 53; 31 Dec 2024 (Tue) → week 1; 21 Dec 2026 → week 52.

---

### Task 1: Fonts

**Files:**
- Create: `tools/make_fonts.py`, `tools/fonts/<Font>.ttf`, `resources/fonts/fonts.xml`, `resources/fonts/*.fnt`, `resources/fonts/*.png`, `resources/fonts/OFL.txt`

**Interfaces:**
- Produces: resource ids `Rez.Fonts.TimeFont` (big digits + `:`), `Rez.Fonts.ValueFont` (medium), `Rez.Fonts.LabelFont` (small).

- [ ] Download Russo One and Exo 2 (Bold) TTFs from google/fonts; render "05:38 21 MON 94%" with each to a preview PNG; pick the closer one to the photo.
- [ ] `make_fonts.py <ttf> <outdir>` writes BMFont text `.fnt` + 8-bit grayscale `.png` (format as SDK sample `samples/Analog/.../blackdiamond.fnt`) for: TimeFont ~120px (chars `0123456789:`), ValueFont ~44px and LabelFont ~22px (full char set from Global Constraints).
- [ ] Verify: `monkeyc -d fr970 -f monkey.jungle -o bin/HrvFace.prg -y developer_key` builds with no errors.

### Task 2: ISO week number

**Files:**
- Modify: `source/HrvFaceView.mc` (add module-level function)
- Create: `source/HrvFaceTests.mc` (`(:test)` functions)

**Interfaces:**
- Produces: `function isoWeek(year as Number, month as Number, day as Number) as Number`

- [ ] Write tests: `isoWeek(2026,12,21)==52`, `isoWeek(2027,1,1)==53`, `isoWeek(2024,12,31)==1`, `isoWeek(2026,1,1)==1`.
- [ ] Run with `monkeyc ... --unit-test` then `monkeydo bin/HrvFace.prg fr970 -t`; expect failures before implementing.
- [ ] Implement via day-of-year and weekday (Mon=1..Sun=7): `week = (doy - wd + 10) / 7`, with 0 → last week of previous year and 53 → 1 if the year doesn't have 53 weeks.
- [ ] Tests pass.

### Task 3: New layout

**Files:**
- Modify: `source/HrvFaceView.mc` (`onLayout`, `onUpdate`, drawing helpers, `drawLowPower` colour), `source/HrvFaceDelegate.mc` (tap uses `mHrvLeft/Right/Top/Bottom`)

**Interfaces:**
- Consumes: `Rez.Fonts.*` (Task 1), `isoWeek` (Task 2).
- Produces: `mHrvLeft, mHrvRight, mHrvTop, mHrvBottom` (Number) read by the delegate.

- [ ] Draw, top to bottom, per spec layout: dotted step arc + marker dot, `0%`/`100%`, footprint icon + steps; divider; floors (stairs icon), 3-day strip with today boxed, weather icon + temp; week / time / seconds; divider with date; HR | HRV | Body Battery with vertical separators; divider; battery icon + %; solid battery arc + marker dot.
- [ ] Remove now-unused sleep score, training status and calendar subscriptions.
- [ ] Verify in simulator (`monkeydo bin/HrvFace.prg fr970`), screenshot, compare against the photo; check Review Focus cases via simulator settings where possible; check memory in simulator stays well under 128 KB.

### Task 4: README

- [ ] Update the feature list and HRV tap note; mention the font and `tools/make_fonts.py`.
