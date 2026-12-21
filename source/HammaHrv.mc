import Toybox.Background;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Time;

// HRV as rMSSD in ms from heartbeat intervals in ms, or null with fewer than 8 clean pairs.
// A pair is skipped if a beat is outside 300-2000 ms (30-200 bpm) or the second differs
// from the first by more than 20% (a missed or extra beat).
(:background)
function rmssd(ibis as Array<Number>) as Number or Null {
    var sum = 0;
    var n = 0;
    for (var i = 1; i < ibis.size(); i++) {
        var a = ibis[i - 1];
        var b = ibis[i];
        if (a < 300 || a > 2000 || b < 300 || b > 2000 || (b - a).abs() * 5 > a) { continue; }
        sum += (b - a) * (b - a);
        n++;
    }
    if (n < 8) { return null; }
    return (Math.sqrt(sum.toFloat() / n) + 0.5).toNumber();
}

// Seconds from mm:ss to the next :00 or :30 that is at least minWait seconds away
// (Garmin needs 5 minutes between background runs).
(:background)
function secondsToNextSlot(min as Number, sec as Number, minWait as Number) as Number {
    var wait = 30 * 60 - ((min % 30) * 60 + sec);
    return wait < minWait ? wait + 30 * 60 : wait;
}

// Books the next HRV run at the next :00 or :30 at least minWait seconds away; returns hh:mm.
// Garmin keeps one booking at a time, so every run books the one after it.
(:background)
function bookNextSlot(minWait as Number) as String {
    var c = System.getClockTime();
    var wait = secondsToNextSlot(c.min, c.sec, minWait);
    Background.registerForTemporalEvent(Time.now().add(new Time.Duration(wait)));
    var at = (c.hour * 60 + c.min + (c.sec + wait) / 60) % (24 * 60);
    return (at / 60).format("%02d") + ":" + (at % 60).format("%02d");
}

// Runs at every :00 and :30 (booked by bookNextSlot, first by HammaApp): listens to the wrist
// heart sensor for about 24 seconds and hands the HRV it measured (or null) back to the face.
// Each attempt is logged; on the watch, create GARMIN/APPS/LOGS/HAMMAGARMIN.TXT to keep it.
(:background)
class HammaHrvService extends System.ServiceDelegate {

    const BATCHES = 6;         // 6 x 4 s, inside the 30 s a background run may take

    var mIbis as Array<Number> = [];
    var mCounts as Array<Number> = [];   // beats in each 4 s batch, for the log

    function initialize() {
        ServiceDelegate.initialize();
    }

    // Books the next run first, so a run that gets no data still keeps the schedule going.
    // Logs "measuring" before listening: if the sensor never sends data, the system stops this
    // run at 30 s before it can log a result, so "measuring" with no result means no data.
    function onTemporalEvent() as Void {
        var next = "?";
        try { next = bookNextSlot(5 * 60); } catch (e) { log("booking error: " + e.getErrorMessage()); }
        log("measuring, next at " + next);
        try {
            Sensor.registerSensorDataListener(method(:onBeats), {
                :period => 4,
                :heartBeatIntervals => { :enabled => true }
            });
        } catch (e) {
            log("sensor error: " + e.getErrorMessage());
            Background.exit(null);
        }
    }

    function onBeats(data as Sensor.SensorData) as Void {
        var hr = data.heartRateData;
        var ibis = (hr != null && hr.heartBeatIntervals != null) ? hr.heartBeatIntervals : [] as Array<Number>;
        mIbis.addAll(ibis);
        mCounts.add(ibis.size());
        if (mCounts.size() >= BATCHES) {
            Sensor.unregisterSensorDataListener();
            var hrv = rmssd(mIbis);
            log(mIbis.size() + " beats " + mCounts + ", HRV " + hrv);
            Background.exit(hrv);
        }
    }

    function log(msg as String) as Void {
        var t = System.getClockTime();
        System.println(t.hour.format("%02d") + ":" + t.min.format("%02d") + " " + msg);
    }
}
