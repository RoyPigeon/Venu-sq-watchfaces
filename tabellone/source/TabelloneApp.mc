import Toybox.Application;
import Toybox.WatchUi;

// Punto di ingresso del quadrante "Tabellone".
class TabelloneApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [ new TabelloneView() ];
    }
}
