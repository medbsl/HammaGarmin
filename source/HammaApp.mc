import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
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

    function onSettingsChanged() as Void {
        Application.Storage.deleteValue("hrvNight");
        Application.Storage.deleteValue("hrvRefreshUntil");
        bookHrv();
        WatchUi.requestUpdate();
    }

    // Fetch the first summary as soon as Garmin allows. Keep the half-hour schedule after that.
    function bookHrv() as Void {
        if (Application.Properties.getValue("garminApiKey").equals("")) {
            Background.deleteTemporalEvent();
            return;
        }
        var now = Time.now().value();
        var last = Background.getLastTemporalEventTime();
        var gap = last != null ? last.value() + 5 * 60 - now : 0;
        if (gap < 0) { gap = 0; }
        if (cachedHrv(hrvDate(Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT))) == null) {
            try {
                Background.registerForTemporalEvent(new Time.Moment(now + gap));
                return;
            } catch (e) {
                // Fall back to the next half-hour.
            }
        }
        var booked = Background.getTemporalEventRegisteredTime();
        if (!(booked instanceof Time.Moment) || booked.value() < now) {
            try { bookNextSlot(gap); } catch (e) { }
        }
    }

    // Touch and hold to refresh, including when today's result is already cached.
    function refreshHrv() as Void {
        if (Application.Properties.getValue("garminApiKey").equals("")) { return; }
        var now = Time.now().value();
        var last = Background.getLastTemporalEventTime();
        var c = System.getClockTime();
        var wait = secondsToExtraRun(c.min, c.sec, (last != null) ? now - last.value() : null);
        if (wait == null) {
            wait = secondsToNextSlot(c.min, c.sec, 0);    // the coming :00/:30 run is the new one
        } else {
            try {
                Background.registerForTemporalEvent(new Time.Moment(now + wait));
            } catch (e) {
                return;
            }
        }
        Application.Storage.setValue("hrvRefreshUntil", now + wait + 2 * 60);
    }

    function getServiceDelegate() {
        return [new HammaHrvService()];
    }

    // A failed refresh keeps the last successful summary for the same day.
    function onBackgroundData(data) {
        Application.Storage.deleteValue("hrvRefreshUntil");
        if (data instanceof Array) {
            Application.Storage.setValue("hrvNight", data);
        }
        WatchUi.requestUpdate();
    }
}
