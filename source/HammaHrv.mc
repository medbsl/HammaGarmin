import Toybox.Background;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Sensor;
import Toybox.System;

// HRV as rMSSD in ms from heartbeat intervals in ms, or null with fewer than 10 clean pairs.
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
    if (n < 10) { return null; }
    return (Math.sqrt(sum.toFloat() / n) + 0.5).toNumber();
}

// Runs every 30 minutes (registered by HammaApp): listens to the wrist heart sensor for
// about 24 seconds and hands the HRV it measured (or null) back to the watch face.
// Each attempt is logged; on the watch, create GARMIN/APPS/LOGS/HAMMAGARMIN.TXT to keep it.
(:background)
class HammaHrvService extends System.ServiceDelegate {

    const BATCHES = 6;         // 6 x 4 s, inside the 30 s a background run may take

    var mIbis as Array<Number> = [];
    var mBatches = 0;

    function initialize() {
        ServiceDelegate.initialize();
    }

    // Logs "measuring" first: if the sensor never sends data, the system stops this run at 30 s
    // before it can log a result, so a "measuring" line with no result after it means no data.
    function onTemporalEvent() as Void {
        log("measuring");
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
        if (hr != null && hr.heartBeatIntervals != null) {
            mIbis.addAll(hr.heartBeatIntervals);
        }
        mBatches++;
        if (mBatches >= BATCHES) {
            Sensor.unregisterSensorDataListener();
            var hrv = rmssd(mIbis);
            log(mIbis.size() + " beats, HRV " + hrv);
            Background.exit(hrv);
        }
    }

    function log(msg as String) as Void {
        var t = System.getClockTime();
        System.println(t.hour.format("%02d") + ":" + t.min.format("%02d") + " " + msg);
    }
}
