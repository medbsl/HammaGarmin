import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

(:background)
class HammaApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
    }

    function onStop(state) {
    }

    function getInitialView() {
        bookHrv();
        var view = new HammaView();
        return [view, new HammaDelegate(view)];
    }

    // Until the first HRV reading exists, measure as soon as Garmin allows (5 minutes after the
    // last run). Otherwise make sure a :00/:30 run is booked: there may be none, an old
    // every-30-minutes booking from an earlier version, or a time that passed while the face was off.
    function bookHrv() as Void {
        var now = Time.now().value();
        if (Application.Storage.getValue("hrv") == null) {
            var last = Background.getLastTemporalEventTime();
            var soon = (last != null && last.value() + 5 * 60 > now) ? last.value() + 5 * 60 : now;
            try {
                Background.registerForTemporalEvent(new Time.Moment(soon));
                return;
            } catch (e) {
                // Garmin refused that time: book the next :00/:30 instead
            }
        }
        var booked = Background.getTemporalEventRegisteredTime();
        if (!(booked instanceof Time.Moment) || booked.value() < now) {
            var last = Background.getLastTemporalEventTime();
            var gap = (last != null) ? last.value() + 5 * 60 - now : 0;   // Garmin's 5 minutes
            try { bookNextSlot(gap > 0 ? gap : 0); } catch (e) { }       // never stop the face showing
        }
    }

    function getServiceDelegate() {
        return [new HammaHrvService()];
    }

    // HRV measured by HammaHrvService; a failed measurement keeps the last value
    function onBackgroundData(data) {
        if (data != null) {
            Application.Storage.setValue("hrv", data);
            WatchUi.requestUpdate();
        }
    }
}
