import Toybox.Application;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Run: monkeyc ... --unit-test, then monkeydo bin/Hamma.prg fr970 -t

(:test)
function isoWeekMidDecember(logger as Logger) as Boolean {
    Test.assertEqual(isoWeek(2026, 12, 21), 52);
    return true;
}

(:test)
function isoWeekNewYearInLastYearsWeek53(logger as Logger) as Boolean {
    Test.assertEqual(isoWeek(2027, 1, 1), 53);   // Friday
    return true;
}

(:test)
function isoWeekLateDecemberInNextYearsWeek1(logger as Logger) as Boolean {
    Test.assertEqual(isoWeek(2024, 12, 31), 1);  // Tuesday
    return true;
}

(:test)
function isoWeekNewYearThursdayIsWeek1(logger as Logger) as Boolean {
    Test.assertEqual(isoWeek(2026, 1, 1), 1);    // Thursday
    return true;
}

// Times are seconds since midnight: sunrise 08:00, sunset 16:30, bed 23:00, wake 06:30
const RISE = 8 * 3600;
const SET = 16 * 3600 + 1800;
const BED = 23 * 3600;
const WAKE = 6 * 3600 + 1800;

(:test)
function sunPhaseMiddayIsDay(logger as Logger) as Boolean {
    Test.assertEqual(sunPhase(12 * 3600, RISE, SET, BED, WAKE), :day);
    return true;
}

(:test)
function sunPhaseAfterSunsetIsEvening(logger as Logger) as Boolean {
    Test.assertEqual(sunPhase(20 * 3600, RISE, SET, BED, WAKE), :evening);
    return true;
}

(:test)
function sunPhaseAwakeBeforeSunriseIsEvening(logger as Logger) as Boolean {
    Test.assertEqual(sunPhase(7 * 3600, RISE, SET, BED, WAKE), :evening);
    return true;
}

(:test)
function sunPhaseAfterBedtimeIsSleep(logger as Logger) as Boolean {
    Test.assertEqual(sunPhase(23 * 3600 + 600, RISE, SET, BED, WAKE), :sleep);
    return true;
}

(:test)
function sunPhaseAfterMidnightIsSleep(logger as Logger) as Boolean {
    Test.assertEqual(sunPhase(3 * 3600, RISE, SET, BED, WAKE), :sleep);
    return true;
}

(:test)
function sunPhaseWithoutSunTimesIsDayUnlessAsleep(logger as Logger) as Boolean {
    Test.assertEqual(sunPhase(20 * 3600, null, null, BED, WAKE), :day);
    Test.assertEqual(sunPhase(3 * 3600, null, null, BED, WAKE), :sleep);
    return true;
}

(:test)
function sunPhaseWithoutSleepTimesHasNoSleep(logger as Logger) as Boolean {
    Test.assertEqual(sunPhase(3 * 3600, RISE, SET, null, null), :evening);
    return true;
}

(:test)
function hrvShowsMissingKeyInsteadOfOldSpotMeasurement(logger as Logger) as Boolean {
    Application.Storage.setValue("hrv", 63);
    var view = new HammaView();
    var display = view.hrvDisplay(Gregorian.info(Time.now(), Time.FORMAT_SHORT));
    Application.Storage.deleteValue("hrv");
    Test.assertEqual(display[1], "KEY");
    return true;
}

(:test)
function hrvUsesLastNightForToday(logger as Logger) as Boolean {
    var data = {"hrvSummaries" => [
        {"calendarDate" => "2026-12-20", "lastNightAvg" => 21},
        {"calendarDate" => "2026-12-21", "lastNightAvg" => 47, "weeklyAvg" => 53, "lastNight5MinHigh" => 98}
    ]};
    Test.assertEqual(lastNightHrv(data, "2026-12-21"), 47);
    Test.assert(lastNightHrv(data, "2026-12-22") == null);
    return true;
}

(:test)
function hrvNeedsAValidOvernightAverage(logger as Logger) as Boolean {
    var day = "2026-12-21";
    Test.assert(lastNightHrv(null, day) == null);
    Test.assert(lastNightHrv({"hrvSummaries" => []}, day) == null);
    Test.assert(lastNightHrv({"hrvSummaries" => [{"calendarDate" => day, "weeklyAvg" => 53}]}, day) == null);
    Test.assert(lastNightHrv({"hrvSummaries" => [{"calendarDate" => day, "lastNightAvg" => 0}]}, day) == null);
    return true;
}

(:test)
function hrvUsesYesterdayOnlyUntilTodaySyncs(logger as Logger) as Boolean {
    var today = "2026-12-21";
    var yesterday = "2026-12-20";
    var rows = [{"calendarDate" => yesterday, "lastNightAvg" => 42}];
    var data = {"hrvSummaries" => rows};
    var reading = hrvReading(data, today, yesterday);
    Test.assertEqual(reading[0], yesterday);
    Test.assertEqual(reading[1], 42);
    rows.add({"calendarDate" => today, "lastNightAvg" => 47});
    reading = hrvReading(data, today, yesterday);
    Test.assertEqual(reading[0], today);
    Test.assertEqual(reading[1], 47);
    Test.assert(hrvReading(data, "2026-12-23", "2026-12-22") == null);
    return true;
}

(:test)
function hrvCacheStaysVisibleThroughNextDay(logger as Logger) as Boolean {
    Application.Storage.deleteValue("hrvNight");    // a newer stored value would block the old dates below
    Application.Storage.deleteValue("hrvRefreshUntil");
    var view = new HammaView();
    var app = Application.getApp() as HammaApp;
    var day = Gregorian.utcInfo(new Time.Moment(1735689600), Time.FORMAT_SHORT); // Jan 1
    var nextDay = Gregorian.utcInfo(new Time.Moment(1735776000), Time.FORMAT_SHORT);
    app.onBackgroundData(["2024-12-31", 42]);
    app.onBackgroundData(null);
    var fallback = view.hrvDisplay(day);
    var expired = view.hrvDisplay(nextDay);
    var synced = cachedHrv("2025-01-01");
    Application.Storage.setValue("hrvRefreshUntil", Time.now().value() + 300);
    var pending = view.hrvDisplay(day);
    app.onBackgroundData(["2025-01-01", 47]);
    app.onBackgroundData(["2024-12-31", 42]);  // partial response on manual refresh
    app.onBackgroundData(null);
    var current = view.hrvDisplay(day);
    Application.Storage.deleteValue("hrvNight");
    Test.assertEqual(fallback[0], "HRV -1D");
    Test.assertEqual(fallback[1], "42");
    Test.assertEqual(pending[1], "...");     // a long press shows "..." until the result
    Test.assert(!expired[1].equals("42"));
    Test.assert(synced == null);   // a fallback must not suppress today's retries
    Test.assertEqual(current[0], "HRV");
    Test.assertEqual(current[1], "47");
    return true;
}

(:test)
function hrvPreviousDateHandlesLeapYear(logger as Logger) as Boolean {
    var day = Gregorian.utcInfo(new Time.Moment(1709251200), Time.FORMAT_SHORT); // March 1
    Test.assertEqual(previousHrvDate(day), "2024-02-29");
    return true;
}

(:test)
function hrvDateUsesGarminFormat(logger as Logger) as Boolean {
    var day = Gregorian.utcInfo(new Time.Moment(1735776000), Time.FORMAT_SHORT);
    Test.assertEqual(hrvDate(day), "2025-01-02");
    return true;
}

(:test)
function nextSlotIsTheNextHalfHour(logger as Logger) as Boolean {
    Test.assertEqual(secondsToNextSlot(10, 0, 0), 20 * 60);      // 08:10 -> 08:30
    Test.assertEqual(secondsToNextSlot(40, 30, 0), 19 * 60 + 30); // 08:40:30 -> 09:00
    return true;
}

(:test)
function nextSlotRightOnTheSlotIsHalfAnHourLater(logger as Logger) as Boolean {
    Test.assertEqual(secondsToNextSlot(0, 0, 0), 30 * 60);       // a run at 09:00 books 09:30
    Test.assertEqual(secondsToNextSlot(30, 20, 0), 29 * 60 + 40); // a run starting 09:30:20 books 10:00
    return true;
}

(:test)
function nextSlotKeepsTheGapGarminNeeds(logger as Logger) as Boolean {
    // a run at 08:57 can't book 09:00 (Garmin needs 5 minutes between runs), so 09:30
    Test.assertEqual(secondsToNextSlot(57, 0, 5 * 60), 33 * 60);
    Test.assertEqual(secondsToNextSlot(25, 0, 5 * 60), 5 * 60);  // exactly 5 minutes is allowed
    return true;
}

(:test)
function nextSlotWithoutARecentRunCanBeClose(logger as Logger) as Boolean {
    // the face starting at 08:57 with no run in the last 5 minutes still gets 09:00
    Test.assertEqual(secondsToNextSlot(57, 0, 0), 3 * 60);
    return true;
}

(:test)
function extraRunStartsRightAway(logger as Logger) as Boolean {
    // holding HRV at 08:10, last run at 08:00
    Test.assertEqual(secondsToExtraRun(10, 0, 10 * 60), 0);
    Test.assertEqual(secondsToExtraRun(10, 0, null), 0);     // never measured
    return true;
}

(:test)
function extraRunWaitsFiveMinutesAfterTheLastRun(logger as Logger) as Boolean {
    // holding HRV at 08:02, right after the 08:00 run: it runs at 08:05
    Test.assertEqual(secondsToExtraRun(2, 0, 2 * 60), 3 * 60);
    return true;
}

(:test)
function extraRunCloseToASlotIsLeftToTheSlot(logger as Logger) as Boolean {
    // 08:26: an extra run would push 08:30 out, so the 08:30 run is the new measurement
    Test.assert(secondsToExtraRun(26, 0, 26 * 60) == null);
    // 08:28, an extra run at 08:27: the next could only run at 08:32, past 08:30
    Test.assert(secondsToExtraRun(28, 0, 60) == null);
    return true;
}

(:test)
function extraRunSixMinutesBeforeASlotStillRuns(logger as Logger) as Boolean {
    // 08:24: 08:30 is still 6 minutes after it
    Test.assertEqual(secondsToExtraRun(24, 0, 24 * 60), 0);
    return true;
}

(:test)
function holdOnHrvRefreshes(logger as Logger) as Boolean {
    Test.assert(new HammaView().holdAt(227, 330) == :hrv);
    return true;
}

(:test)
function holdOnHeartOpensHeartRate(logger as Logger) as Boolean {
    var id = new HammaView().holdAt(117, 340);
    Test.assertEqual(id.getType(), Complications.COMPLICATION_TYPE_HEART_RATE);
    return true;
}

(:test)
function holdOnVo2OpensVo2Max(logger as Logger) as Boolean {
    var id = new HammaView().holdAt(337, 340);
    Test.assertEqual(id.getType(), Complications.COMPLICATION_TYPE_VO2MAX_RUN);
    return true;
}

(:test)
function holdOnDateStripOpensCalendar(logger as Logger) as Boolean {
    var id = new HammaView().holdAt(227, 140);
    Test.assertEqual(id.getType(), Complications.COMPLICATION_TYPE_CALENDAR_EVENTS);
    return true;
}

(:test)
function holdOnBatteryOpensBattery(logger as Logger) as Boolean {
    var id = new HammaView().holdAt(227, 402);
    Test.assertEqual(id.getType(), Complications.COMPLICATION_TYPE_BATTERY);
    return true;
}

(:test)
function holdOnTimeOpensNothing(logger as Logger) as Boolean {
    Test.assert(new HammaView().holdAt(227, 222) == null);
    return true;
}
