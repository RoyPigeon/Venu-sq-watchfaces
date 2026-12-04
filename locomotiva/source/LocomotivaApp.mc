import Toybox.Application;
import Toybox.WatchUi;

// Punto di ingresso del quadrante "Locomotiva".
class LocomotivaApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [ new LocomotivaView() ];
    }
}
