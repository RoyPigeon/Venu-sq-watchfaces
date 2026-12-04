import Toybox.Application;
import Toybox.WatchUi;

// Punto di ingresso del quadrante "Tabellone 2".
class Tabellone2App extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [ new Tabellone2View() ];
    }
}
