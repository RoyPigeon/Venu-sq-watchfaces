import Toybox.Application;
import Toybox.WatchUi;

// Punto di ingresso del quadrante "Nixie 2".
class Nixie2App extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [ new Nixie2View() ];
    }
}
