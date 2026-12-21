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
