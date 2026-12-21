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
        if (Background.getTemporalEventRegisteredTime() == null) {
            Background.registerForTemporalEvent(new Time.Duration(30 * 60));   // HRV every 30 min
        }
        var view = new HammaView();
        return [view, new HammaDelegate(view)];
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
