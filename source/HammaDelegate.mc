import Toybox.Complications;
import Toybox.Lang;
import Toybox.WatchUi;

// Touch and hold an item to open its Garmin screen (HRV opens Wellness Companion).
class HammaDelegate extends WatchUi.WatchFaceDelegate {

    var mView;

    function initialize(view) {
        WatchFaceDelegate.initialize();
        mView = view;
    }

    function onPress(clickEvent) {
        var xy = clickEvent.getCoordinates();
        try {
            var id = mView.complicationAt(xy[0], xy[1]);
            if (id != null) {
                Complications.exitTo(id);
                return true;
            }
        } catch (e) {
            // screen not available on this watch - do nothing
        }
        return false;
    }
}
