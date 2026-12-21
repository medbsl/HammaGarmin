import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class HammaApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
    }

    function onStop(state) {
    }

    function getInitialView() {
        var view = new HammaView();
        return [view, new HammaDelegate(view)];
    }
}
