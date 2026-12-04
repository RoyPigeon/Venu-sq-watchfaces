import Toybox.Application;
import Toybox.WatchUi;

// Punto di ingresso del quadrante "Terminale".
class TerminaleApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [ new TerminaleView() ];
    }
}
