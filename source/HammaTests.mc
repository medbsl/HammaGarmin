import Toybox.Complications;
import Toybox.Lang;
import Toybox.Test;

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

// Beat intervals in ms alternating 800/850: every successive difference is 50
function alternating(count as Number) as Array<Number> {
    var ibis = [] as Array<Number>;
    for (var i = 0; i < count; i++) { ibis.add(i % 2 == 0 ? 800 : 850); }
    return ibis;
}

(:test)
function rmssdOfSteadyAlternationIsTheDifference(logger as Logger) as Boolean {
    Test.assertEqual(rmssd(alternating(20)), 50);
    return true;
}

(:test)
function rmssdNeedsEightCleanPairs(logger as Logger) as Boolean {
    Test.assertEqual(rmssd(alternating(9)), 50);   // 8 differences: enough
    Test.assert(rmssd(alternating(8)) == null);    // only 7
    Test.assert(rmssd([] as Array<Number>) == null);
    return true;
}

(:test)
function rmssdSkipsMissedBeatsAndNoise(logger as Logger) as Boolean {
    var ibis = alternating(20);
    ibis.add(1650);   // a missed beat: twice the normal interval
    ibis.add(100);    // not a heartbeat
    ibis.addAll(alternating(4));
    Test.assertEqual(rmssd(ibis), 50);
    return true;
}

(:test)
function rmssdRoundsToWholeMilliseconds(logger as Logger) as Boolean {
    // 11 differences (30, -30, 40, -40, ...): sqrt((6 * 900 + 5 * 1600) / 11) = 34.9
    var ibis = [800, 830, 800, 840, 800, 830, 800, 840, 800, 830, 800, 840] as Array<Number>;
    Test.assertEqual(rmssd(ibis), 35);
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
function holdOnHeartOpensHeartRate(logger as Logger) as Boolean {
    var id = new HammaView().complicationAt(117, 340);
    Test.assertEqual(id.getType(), Complications.COMPLICATION_TYPE_HEART_RATE);
    return true;
}

(:test)
function holdOnVo2OpensVo2Max(logger as Logger) as Boolean {
    var id = new HammaView().complicationAt(337, 340);
    Test.assertEqual(id.getType(), Complications.COMPLICATION_TYPE_VO2MAX_RUN);
    return true;
}

(:test)
function holdOnDateStripOpensCalendar(logger as Logger) as Boolean {
    var id = new HammaView().complicationAt(227, 140);
    Test.assertEqual(id.getType(), Complications.COMPLICATION_TYPE_CALENDAR_EVENTS);
    return true;
}

(:test)
function holdOnBatteryOpensBattery(logger as Logger) as Boolean {
    var id = new HammaView().complicationAt(227, 402);
    Test.assertEqual(id.getType(), Complications.COMPLICATION_TYPE_BATTERY);
    return true;
}

(:test)
function holdOnTimeOpensNothing(logger as Logger) as Boolean {
    Test.assert(new HammaView().complicationAt(227, 222) == null);
    return true;
}
