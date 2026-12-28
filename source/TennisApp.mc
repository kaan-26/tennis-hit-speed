import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class TennisApp extends Application.AppBase {
    var session = null;    // the session being played, if any

    function initialize() {
        AppBase.initialize();
    }

    function onStop(state as Dictionary?) as Void {    // app closed, so save the session
        if (session != null) { session.save(); }
    }

    function getInitialView() {    // first screen you see
        return [Menus.home(), new HomeDelegate()];
    }
}

function getApp() as TennisApp {
    return Application.getApp() as TennisApp;
}
