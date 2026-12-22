import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

(:background)
function hrvDate(day as Gregorian.Info) as String {
    return day.year + "-" + day.month.format("%02d") + "-" + day.day.format("%02d");
}

// Subtract a calendar day without crossing a local daylight saving change.
(:background)
function previousHrvDate(day as Gregorian.Info) as String {
    var date = Gregorian.moment({:year => day.year, :month => day.month, :day => day.day});
    var previous = date.subtract(new Time.Duration(Gregorian.SECONDS_PER_DAY));
    return hrvDate(Gregorian.utcInfo(previous, Time.FORMAT_SHORT));
}

// Garmin dates the overnight summary by the local day the user woke up.
(:background)
function lastNightHrv(data, date as String) as Number or Null {
    if (!(data instanceof Dictionary) || !(data["hrvSummaries"] instanceof Array)) { return null; }
    var summaries = data["hrvSummaries"] as Array;
    for (var i = 0; i < summaries.size(); i++) {
        var row = summaries[i];
        if (row instanceof Dictionary && date.equals(row["calendarDate"])) {
            var avg = row["lastNightAvg"];
            if (avg instanceof Number && avg > 0) { return avg; }
        }
    }
    return null;
}

// Keep the actual date so yesterday's fallback cannot stop today's sync.
(:background)
function hrvReading(data, today as String, yesterday as String) as Array or Null {
    var avg = lastNightHrv(data, today);
    if (avg != null) { return [today, avg]; }
    avg = lastNightHrv(data, yesterday);
    return avg != null ? [yesterday, avg] : null;
}

(:background)
function cachedHrv(date as String) as Number or Null {
    var entry = Application.Storage.getValue("hrvNight");
    return entry instanceof Array && date.equals(entry[0]) ? entry[1] : null;
}

(:background)
function refreshingHrv() as Boolean {
    var due = Application.Storage.getValue("hrvRefreshUntil");
    return due instanceof Number && Time.now().value() < due;
}

// Seconds from mm:ss to the next :00 or :30 that is at least minWait seconds away
// (Garmin needs 5 minutes between background runs).
(:background)
function secondsToNextSlot(min as Number, sec as Number, minWait as Number) as Number {
    var wait = 30 * 60 - ((min % 30) * 60 + sec);
    return wait < minWait ? wait + 30 * 60 : wait;
}

// Seconds from mm:ss until an extra HRV run (touch and hold) can start: 5 minutes after the last
// run (sinceLast seconds ago, null if none). Null when the next :00/:30 run would then be less
// than 5 minutes away: that run refreshes HRV, so no :00/:30 run is ever skipped.
(:background)
function secondsToExtraRun(min as Number, sec as Number, sinceLast as Number or Null) as Number or Null {
    var wait = (sinceLast != null && sinceLast < 5 * 60) ? 5 * 60 - sinceLast : 0;
    return secondsToNextSlot(min, sec, 0) - wait < 5 * 60 ? null : wait;
}

// Books the next HRV run at the next :00 or :30 at least minWait seconds away.
// Garmin keeps one booking at a time, so every run books the one after it.
(:background)
function bookNextSlot(minWait as Number) as Void {
    var c = System.getClockTime();
    var wait = secondsToNextSlot(c.min, c.sec, minWait);
    Background.registerForTemporalEvent(Time.now().add(new Time.Duration(wait)));
}

// Garmin Connect Personal API. Only the date and last night's average go back to the face.
(:background)
class HammaHrvService extends System.ServiceDelegate {

    const BASE = "https://personal.connectapi.garmin.com";
    var mDate as String = "";
    var mYesterday as String = "";

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var key = Application.Properties.getValue("garminApiKey") as String;
        if (key.length() == 0) {
            Background.exit(null);
            return;
        }
        try { bookNextSlot(5 * 60); } catch (e) { System.println("HRV scheduling failed"); }

        var day = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        mDate = hrvDate(day);
        if (cachedHrv(mDate) != null && !refreshingHrv()) {
            Background.exit(null);
            return;
        }
        mYesterday = previousHrvDate(day);
        Communications.makeWebRequest(BASE + "/personalapitoken-service/personal-api/personal-api-key/token", null, {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {"Authorization" => "ApiKey " + key},
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN
        }, method(:onToken));
    }

    function onToken(code as Number, token as Communications.ContentType or Null) as Void {
        if (code != 200 || !(token instanceof String) || token.length() == 0) {
            System.println("HRV token request failed: " + code);
            Background.exit(null);
            return;
        }
        // The daily endpoint omits the full night's individual readings.
        Communications.makeWebRequest(BASE + "/hrv-service/hrv/daily/" + mYesterday + "/" + mDate, null, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => {"Authorization" => "Bearer " + token},
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        }, method(:onSummary));
    }

    function onSummary(code as Number, data as Communications.ContentType or Null) as Void {
        var reading = code == 200 ? hrvReading(data, mDate, mYesterday) : null;
        if (reading == null) { System.println("HRV summary unavailable: " + code); }
        Background.exit(reading);
    }
}
