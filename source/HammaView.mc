import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.WatchUi;
import Toybox.Weather;

// ISO 8601 week number (weeks start Monday; week 1 holds the year's first Thursday)
function isoWeek(year as Number, month as Number, day as Number) as Number {
    var days = daysFromCivil(year, month, day);
    var weekday = ((days + 3) % 7) + 1;          // Mon=1 .. Sun=7 (day 0 was a Thursday)
    var thursday = days - weekday + 4;           // the week belongs to its Thursday's year
    var y = year;
    if (thursday < daysFromCivil(year, 1, 1)) { y = year - 1; }
    else if (thursday >= daysFromCivil(year + 1, 1, 1)) { y = year + 1; }
    return (thursday - daysFromCivil(y, 1, 1)) / 7 + 1;
}

// Days since 1970-01-01 (proleptic Gregorian), for years >= 1
function daysFromCivil(year as Number, month as Number, day as Number) as Number {
    var y = (month <= 2) ? year - 1 : year;
    var era = y / 400;
    var yoe = y - era * 400;
    var doy = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1;
    var doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return era * 146097 + doe - 719468;
}

// Colour phase for a time of day: :sleep between bedtime and wake time, :day between
// sunrise and sunset, :evening otherwise. Times are seconds since midnight; any may be null.
function sunPhase(now as Number, sunrise as Number or Null, sunset as Number or Null,
                  bed as Number or Null, wake as Number or Null) as Symbol {
    if (bed != null && wake != null && inWindow(now, bed, wake)) { return :sleep; }
    if (sunrise != null && sunset != null && !inWindow(now, sunrise, sunset)) { return :evening; }
    return :day;
}

// Whether t is in [start, end); the window may cross midnight
function inWindow(t as Number, start as Number, end as Number) as Boolean {
    return (start <= end) ? (t >= start && t < end) : (t >= start || t < end);
}

// Layout is in pixels for the Forerunner 970's 454 x 454 screen.
class HammaView extends WatchUi.WatchFace {

    // [values, labels/icons/dividers] for each sunPhase
    const PHASE_COLORS = {
        :day     => [0xFFFFFF, 0x9C9C9C],   // white
        :evening => [0xFFAA00, 0x9C6800],   // amber
        :sleep   => [0xFF0000, 0x9C0000]    // red
    };
    // [progress, track] for the rim arcs, except during sleep hours (red like the rest)
    const STEPS_COLORS   = [0x3FA9F5, 0x26679A];   // blue
    const BATTERY_COLORS = [0x3DDC84, 0x258650];   // green
    const CX = 227;
    const CY = 227;
    const RIM = 214;           // radius of the two rim arcs

    const DAYS   = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
    const MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
                    "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];

    // Native Garmin complications this face reads
    var mNative as Array<Complications.Type> = [
        Complications.COMPLICATION_TYPE_HEART_RATE,
        Complications.COMPLICATION_TYPE_VO2MAX_RUN,
        Complications.COMPLICATION_TYPE_SUNRISE,
        Complications.COMPLICATION_TYPE_SUNSET
    ];
    var mValues as Dictionary<Complications.Type, Complications.Value or Null> = {};   // native type -> latest value

    // HRV comes from a third-party (Connect IQ) complication, e.g. Wellness Companion
    var mHrvId = null;
    var mHrvValue = null;

    // Touch-and-hold areas: [left, top, right, bottom, Garmin screen to open].
    // :hrv opens the app that supplies HRV (Garmin doesn't let faces open HRV Status).
    const HOLD_AREAS = [
        [167,  28, 287, 100, Complications.COMPLICATION_TYPE_STEPS],
        [ 50, 112, 144, 176, Complications.COMPLICATION_TYPE_FLOORS_CLIMBED],
        [145, 112, 309, 176, Complications.COMPLICATION_TYPE_CALENDAR_EVENTS],
        [310, 112, 410, 176, Complications.COMPLICATION_TYPE_CURRENT_WEATHER],
        [ 60, 290, 171, 366, Complications.COMPLICATION_TYPE_HEART_RATE],
        [172, 290, 282, 366, :hrv],
        [283, 290, 394, 366, Complications.COMPLICATION_TYPE_VO2MAX_RUN],
        [140, 380, 314, 425, Complications.COMPLICATION_TYPE_BATTERY]
    ];

    var mLowPower = false;
    var mColor = 0xFFAA00;     // values, time, rim progress: set by setColors()
    var mDim   = 0x9C6800;     // labels, icons, dividers
    var mStepsColors as Array<Number> = [0, 0];      // [progress, track]
    var mBatteryColors as Array<Number> = [0, 0];

    var mTimeFont;
    var mValueFont;
    var mMidFont;
    var mLabelFont;

    function initialize() {
        WatchFace.initialize();
        Complications.registerComplicationChangeCallback(method(:onComplicationChanged));
        subscribeNative();
        findHrv();
    }

    function onLayout(dc) {
        mTimeFont  = WatchUi.loadResource(Rez.Fonts.TimeFont);
        mValueFont = WatchUi.loadResource(Rez.Fonts.ValueFont);
        mMidFont   = WatchUi.loadResource(Rez.Fonts.MidFont);
        mLabelFont = WatchUi.loadResource(Rez.Fonts.LabelFont);
    }

    function onShow() {
        if (mHrvId == null) {
            findHrv();         // picks it up if Wellness Companion was installed later
        }
    }

    // ---------- complications ----------

    function subscribeNative() {
        for (var i = 0; i < mNative.size(); i++) {
            try {
                var id = new Complications.Id(mNative[i]);
                Complications.subscribeToUpdates(id);
                var c = Complications.getComplication(id);
                mValues[mNative[i]] = c.value;
            } catch (e) {
                // not available on this firmware - leave empty
            }
        }
    }

    function findHrv() {
        try {
            var it = Complications.getComplications();
            var c = it.next();
            while (c != null) {
                if (c.getType() == Complications.COMPLICATION_TYPE_INVALID && isHrv(c)) {
                    mHrvId = c.complicationId;
                    mHrvValue = c.value;
                    Complications.subscribeToUpdates(mHrvId);
                    return;
                }
                c = it.next();
            }
        } catch (e) {
        }
    }

    function isHrv(c) {
        var labels = [c.longLabel, c.shortLabel];
        for (var i = 0; i < labels.size(); i++) {
            var l = labels[i];
            if (l instanceof String && l.toUpper().find("HRV") != null) {
                return true;
            }
        }
        return false;
    }

    // The complication to open for a touch-and-hold at x, y, or null
    function complicationAt(x, y) {
        for (var i = 0; i < HOLD_AREAS.size(); i++) {
            var a = HOLD_AREAS[i];
            if (x >= a[0] && x <= a[2] && y >= a[1] && y <= a[3]) {
                return (a[4] == :hrv) ? mHrvId : new Complications.Id(a[4]);
            }
        }
        return null;
    }

    function onComplicationChanged(id as Complications.Id) as Void {
        try {
            var c = Complications.getComplication(id);
            var t = c.getType();
            if (t == Complications.COMPLICATION_TYPE_INVALID) {
                if (isHrv(c)) {
                    mHrvValue = c.value;
                }
            } else {
                mValues[t] = c.value;
            }
        } catch (e) {
        }
        WatchUi.requestUpdate();
    }

    // ---------- drawing ----------

    function onUpdate(dc) {
        var clock = System.getClockTime();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        setColors(clock);
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        var info = ActivityMonitor.getInfo();
        var today = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var battery = System.getSystemStats().battery;

        // Top: steps toward today's goal
        var stepFrac = 0.0;
        if (info != null && info.steps != null && info.stepGoal != null && info.stepGoal > 0) {
            stepFrac = info.steps.toFloat() / info.stepGoal;
        }
        drawRimArc(dc, 130, -80, stepFrac, mStepsColors);
        drawFootprints(dc, CX, 50);
        text(dc, CX, 84, mValueFont, fmt(steps()));

        // Floors | yesterday, today, tomorrow | weather
        drawStairs(dc, 92, 128);
        text(dc, 92, 156, mValueFont, fmt(info != null ? info.floorsClimbed : null));
        drawDays(dc, today);
        var cc = null;
        try { cc = Weather.getCurrentConditions(); } catch (e) { }
        drawWeatherIcon(dc, 362, 128, cc != null ? cc.condition : null);
        var temp = weatherStr(cc);
        text(dc, 362, 156, mValueFont, temp != null ? temp : "--");

        // Week | time | seconds
        label(dc, 50, 214, mMidFont, isoWeek(today.year, today.month, today.day).toString());
        label(dc, 50, 234, mLabelFont, "WEEK");
        text(dc, CX, 222, mTimeFont, timeStr(clock));
        if (!mLowPower) {      // always-on only redraws once a minute
            label(dc, 404, 214, mMidFont, clock.sec.format("%02d"));
            label(dc, 404, 234, mLabelFont, "SEC");
        }

        // Date set into a divider
        var dateStr = today.day.toString() + " " + MONTHS[today.month - 1];
        var half = dc.getTextWidthInPixels(dateStr, mMidFont) / 2 + 10;
        hline(dc, CX - 160, CX - half, 280);
        hline(dc, CX + half, CX + 160, 280);
        text(dc, CX, 280, mMidFont, dateStr);

        // Heart rate | HRV | VO2 Max
        var lx = CX - 110;
        var rx = CX + 110;
        drawHeart(dc, lx, 308);
        text(dc, lx, 342, mValueFont, fmt(heartRate()));
        label(dc, CX, 308, mMidFont, "HRV");
        var hrv = Application.Storage.getValue("hrv");    // measured by HammaHrvService
        text(dc, CX, 342, mValueFont, fmt(hrv != null ? hrv : mHrvValue));
        drawLungs(dc, rx, 308);
        text(dc, rx, 342, mValueFont, fmt(mValues[Complications.COMPLICATION_TYPE_VO2MAX_RUN]));

        // Battery: icon + percent, then the bottom rim arc
        var batStr = battery.format("%d") + "%";
        var left = CX - (37 + dc.getTextWidthInPixels(batStr, mMidFont)) / 2;
        drawBatteryIcon(dc, left, 402, battery);
        dc.drawText(left + 37, 402, mMidFont, batStr,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        drawRimArc(dc, 235, 70, battery / 100.0, mBatteryColors);
    }

    // White by day, amber after sunset, red between bedtime and wake time (from the Garmin
    // user profile); the rim arcs are blue and green except then. Always-on mode uses half
    // brightness to stay under Garmin's 10% limit.
    function setColors(clock) {
        var bed = null;
        var wake = null;
        var profile = UserProfile.getProfile();
        if (profile.sleepTime != null && profile.wakeTime != null) {
            bed = profile.sleepTime.value();
            wake = profile.wakeTime.value();
        }
        var now = clock.hour * 3600 + clock.min * 60 + clock.sec;
        var phase = sunPhase(now, mValues[Complications.COMPLICATION_TYPE_SUNRISE],
            mValues[Complications.COMPLICATION_TYPE_SUNSET], bed, wake);
        var colors = PHASE_COLORS[phase] as Array<Number>;
        var steps = (phase == :sleep ? colors : STEPS_COLORS) as Array<Number>;
        var battery = (phase == :sleep ? colors : BATTERY_COLORS) as Array<Number>;
        mColor = lit(colors[0]);
        mDim = lit(colors[1]);
        mStepsColors = [lit(steps[0]), lit(steps[1])];
        mBatteryColors = [lit(battery[0]), lit(battery[1])];
    }

    function lit(color as Number) as Number {
        return mLowPower ? (color >> 1) & 0x7F7F7F : color;
    }

    // Yesterday, today (boxed) and tomorrow: day number over weekday
    function drawDays(dc, today) {
        var now = Time.now();
        var oneDay = new Time.Duration(Gregorian.SECONDS_PER_DAY);
        var prev = Gregorian.info(now.subtract(oneDay), Time.FORMAT_SHORT);
        var next = Gregorian.info(now.add(oneDay), Time.FORMAT_SHORT);

        label(dc, CX - 50, 138, mMidFont, prev.day.toString());
        label(dc, CX - 50, 158, mLabelFont, DAYS[prev.day_of_week - 1]);
        label(dc, CX + 50, 138, mMidFont, next.day.toString());
        label(dc, CX + 50, 158, mLabelFont, DAYS[next.day_of_week - 1]);
        text(dc, CX, 136, mValueFont, today.day.toString());
        text(dc, CX, 158, mLabelFont, DAYS[today.day_of_week - 1]);

        dc.setPenWidth(3);
        dc.drawRoundedRectangle(CX - 26, 115, 52, 56, 7);
        dc.setPenWidth(1);
    }

    // Arc along the rim: a thin track over the whole sweep, thick up to frac, then a ring marker.
    // sweep < 0 runs clockwise. Degrees: 0 = 3 o'clock, counter-clockwise positive.
    function drawRimArc(dc, start, sweep, frac, colors as Array<Number>) {
        if (frac < 0.0) { frac = 0.0; }
        if (frac > 1.0) { frac = 1.0; }
        var dir = sweep < 0 ? Graphics.ARC_CLOCKWISE : Graphics.ARC_COUNTER_CLOCKWISE;
        var end = start + sweep * frac;
        dc.setColor(colors[1], Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawArc(CX, CY, RIM, dir, start, start + sweep);
        dc.setColor(colors[0], Graphics.COLOR_TRANSPARENT);
        if ((end - start).abs() >= 1) {
            dc.setPenWidth(7);
            dc.drawArc(CX, CY, RIM, dir, start, end);
        }
        dc.setPenWidth(1);
        var m = rimPoint(end);
        dc.fillCircle(m[0], m[1], 7);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(m[0], m[1], 3);
    }

    function rimPoint(deg) as Array<Numeric> {
        var a = Math.toRadians(deg);
        return [CX + RIM * Math.cos(a), CY - RIM * Math.sin(a)];
    }

    function text(dc, x, y, font, s) {
        dc.setColor(mColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Same as text(), in the dim colour
    function label(dc, x, y, font, s) {
        dc.setColor(mDim, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function hline(dc, x1, x2, y) {
        dc.setColor(mDim, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(x1, y, x2, y);
        dc.setPenWidth(1);
    }

    // ---------- icons (centred on x, y unless noted) ----------

    function drawFootprints(dc, x, y) {
        dc.setColor(mDim, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - 5, y - 1, 4, 7);
        dc.fillCircle(x - 5, y + 9, 3);
        dc.fillEllipse(x + 5, y - 6, 4, 7);
        dc.fillCircle(x + 5, y + 4, 3);
    }

    function drawStairs(dc, x, y) {
        dc.setColor(mDim, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x - 11, y + 10], [x - 11, y + 4], [x - 4, y + 4], [x - 4, y - 3],
                        [x + 3, y - 3], [x + 3, y - 10], [x + 11, y - 10], [x + 11, y + 10]]);
    }

    function drawHeart(dc, x, y) {
        dc.setColor(mDim, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - 6, y - 4, 6);
        dc.fillCircle(x + 6, y - 4, 6);
        dc.fillPolygon([[x - 12, y - 2], [x + 12, y - 2], [x, y + 11]]);
    }

    // Two lobes either side of a windpipe (VO2 Max)
    function drawLungs(dc, x, y) {
        dc.setColor(mDim, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - 7, y + 2, 5, 9);
        dc.fillEllipse(x + 7, y + 2, 5, 9);
        dc.setPenWidth(3);
        dc.drawLine(x, y - 11, x, y - 1);
        dc.setPenWidth(1);
    }

    // x is the left edge
    function drawBatteryIcon(dc, x, y, pct) {
        dc.setColor(mColor, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(x, y - 7, 26, 14, 3);
        dc.setPenWidth(1);
        dc.fillRectangle(x + 26, y - 3, 3, 6);
        var fill = (20 * pct / 100).toNumber();
        if (fill > 0) { dc.fillRectangle(x + 3, y - 4, fill, 8); }
    }

    function drawCloud(dc, x, y) {
        dc.fillCircle(x - 6, y + 2, 6);
        dc.fillCircle(x + 1, y - 3, 8);
        dc.fillCircle(x + 8, y + 2, 6);
        dc.fillRectangle(x - 6, y + 2, 14, 6);
    }

    function drawWeatherIcon(dc, x, y, cond) {
        dc.setColor(mDim, Graphics.COLOR_TRANSPARENT);
        var kind = weatherKind(cond);
        if (kind == :sun) {
            dc.fillCircle(x, y, 6);
            dc.setPenWidth(2);
            for (var i = 0; i < 8; i++) {
                var a = i * Math.PI / 4;
                dc.drawLine(x + 9 * Math.cos(a), y - 9 * Math.sin(a), x + 13 * Math.cos(a), y - 13 * Math.sin(a));
            }
            dc.setPenWidth(1);
        } else if (kind == :rain) {
            drawCloud(dc, x, y - 4);
            dc.setPenWidth(2);
            for (var dx = -6; dx <= 6; dx += 6) { dc.drawLine(x + dx, y + 8, x + dx - 3, y + 14); }
            dc.setPenWidth(1);
        } else if (kind == :snow) {
            drawCloud(dc, x, y - 4);
            for (var dx = -6; dx <= 6; dx += 6) { dc.fillCircle(x + dx, y + 11, 2); }
        } else {
            drawCloud(dc, x, y);
        }
    }

    function weatherKind(cond) {
        if (cond == null) { return :cloud; }
        var sun = [Weather.CONDITION_CLEAR, Weather.CONDITION_MOSTLY_CLEAR,
                   Weather.CONDITION_PARTLY_CLEAR, Weather.CONDITION_FAIR];
        var snow = [Weather.CONDITION_SNOW, Weather.CONDITION_LIGHT_SNOW, Weather.CONDITION_HEAVY_SNOW,
                    Weather.CONDITION_RAIN_SNOW, Weather.CONDITION_LIGHT_RAIN_SNOW,
                    Weather.CONDITION_HEAVY_RAIN_SNOW, Weather.CONDITION_WINTRY_MIX,
                    Weather.CONDITION_CHANCE_OF_SNOW, Weather.CONDITION_CHANCE_OF_RAIN_SNOW,
                    Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW, Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN_SNOW,
                    Weather.CONDITION_FLURRIES, Weather.CONDITION_ICE_SNOW, Weather.CONDITION_SLEET,
                    Weather.CONDITION_HAIL];
        var rain = [Weather.CONDITION_RAIN, Weather.CONDITION_LIGHT_RAIN, Weather.CONDITION_HEAVY_RAIN,
                    Weather.CONDITION_DRIZZLE, Weather.CONDITION_SHOWERS, Weather.CONDITION_LIGHT_SHOWERS,
                    Weather.CONDITION_HEAVY_SHOWERS, Weather.CONDITION_SCATTERED_SHOWERS,
                    Weather.CONDITION_CHANCE_OF_SHOWERS, Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN,
                    Weather.CONDITION_FREEZING_RAIN, Weather.CONDITION_THUNDERSTORMS,
                    Weather.CONDITION_SCATTERED_THUNDERSTORMS, Weather.CONDITION_CHANCE_OF_THUNDERSTORMS,
                    Weather.CONDITION_UNKNOWN_PRECIPITATION];
        if (sun.indexOf(cond) >= 0) { return :sun; }
        if (snow.indexOf(cond) >= 0) { return :snow; }
        if (rain.indexOf(cond) >= 0) { return :rain; }
        return :cloud;
    }

    function onEnterSleep() {
        mLowPower = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() {
        mLowPower = false;
        if (mHrvId == null) { findHrv(); }
        WatchUi.requestUpdate();
    }

    // ---------- data helpers ----------

    function timeStr(clock) {
        var hour = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }
        return hour.format("%02d") + ":" + clock.min.format("%02d");
    }

    function heartRate() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        return mValues[Complications.COMPLICATION_TYPE_HEART_RATE];
    }

    function steps() {
        var info = ActivityMonitor.getInfo();
        return (info != null) ? info.steps : null;
    }

    function weatherStr(cc) {
        if (cc != null && cc.temperature != null) {
            var t = cc.temperature;
            if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) {
                t = t * 9 / 5 + 32;
            }
            return t.format("%d") + "°";
        }
        return null;
    }

    function fmt(v) {
        if (v == null) { return "--"; }
        if (v instanceof Float || v instanceof Double) { return v.format("%d"); }
        return v.toString();
    }
}
