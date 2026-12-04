import Toybox.Application;
import Toybox.WatchUi;

// Punto di ingresso del quadrante "Binario".
class BinarioApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [ new BinarioView() ];
    }
}
