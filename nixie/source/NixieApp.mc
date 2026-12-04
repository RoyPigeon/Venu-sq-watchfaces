import Toybox.Application;
import Toybox.WatchUi;

// Punto di ingresso del quadrante "Nixie".
class NixieApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [ new NixieView() ];
    }
}
