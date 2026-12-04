import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

// Quadrante analogico quadrato "Binario", stile orologio di stazione d'epoca.
//
// Movimento "stop-to-go": la lancetta dei secondi compie il giro in 58,5 s,
// arriva sulle 12 e lì si ferma. Allo scoccare del minuto la lancetta dei
// minuti scatta in avanti e quella dei secondi riparte.
//
// Colonna destra: batteria (sopra), data (centro), notifiche (sotto).
class BinarioView extends WatchUi.WatchFace {

    // --- Tavolozza (valori "sicuri" per display a 64 colori) ---------------
    const C_BG       = 0xFFFFFF;  // bianco
    const C_TICK     = 0x000000;  // tacche
    const C_NUM      = 0x000000;  // numeri delle ore
    const C_HAND     = 0x000000;  // lancette di ore e minuti
    const C_SEC      = 0xAA0000;  // lancetta dei secondi
    const C_TEXT     = 0x000000;
    const C_DIM      = 0xAAAAAA;
    const C_WARN     = 0xAA0000;

    // Durata del giro dei secondi (il resto del minuto è la pausa sulle 12)
    const SWEEP_SECONDS = 58.5;

    // Aggiornamento rapido nei ~10 secondi dopo il risveglio:
    // un fotogramma ogni FRAME_MS millisecondi (100 = 10 fotogrammi al secondo).
    const FRAME_MS = 100;

    const DAYS = ["DOM", "LUN", "MAR", "MER", "GIO", "VEN", "SAB"];

    // --- Forme delle lancette ----------------------------------------------
    // Ogni punto è [u, v]: u = di traverso (negativo = sinistra),
    // v = lungo la lancetta (positivo = verso la punta, negativo = coda).
    // La lancetta è disegnata puntata verso le 12 e poi ruotata.

    // Ore: coda svasata, stelo sottile e punta a goccia.
    // La goccia è un cerchio (il corpo) più una punta con i fianchi
    // leggermente rientranti, disegnata a ventaglio dal centro del cerchio.
    const HOUR_TAIL  = [[-5.5, -28], [5.5, -28], [1.8, 0], [-1.8, 0]];   // coda svasata
    const HOUR_STEM  = [[-1.8, 0], [1.8, 0], [1.8, 52], [-1.8, 52]];
    const HOUR_BODY  = [[0, 57, 7.5]];                                // [u, v, raggio]
    const HOUR_TIP   = [[6.5, 60.8], [5.7, 62.2], [5, 63.9], [4.2, 65.9], [3.4, 68.2], [2.6, 70.7], [1.7, 73.5], [0.9, 76.6], [0, 80], [-0.9, 76.6], [-1.7, 73.5], [-2.6, 70.7], [-3.4, 68.2], [-4.2, 65.9], [-5, 63.9], [-5.7, 62.2], [-6.5, 60.8]];

    // Minuti: coda pronunciata, ispessimento al centro, lama che si
    // assottiglia fino ai trattini. Pezzi convessi disegnati dello stesso colore.
    const MIN_TAIL  = [[-8, -36], [8, -36], [4, -14], [-4, -14]];   // coda svasata
    const MIN_HUB   = [[-4, -14], [4, -14], [6.5, 0], [4, 14], [-4, 14], [-6.5, 0]];
    const MIN_BLADE = [[-4, 14], [4, 14], [2.8, 60], [1.5, 100], [0, 109],
                       [-1.5, 100], [-2.8, 60]];

    // Secondi: ago sottile con contrappeso.
    const SEC_NEEDLE = [[-0.8, -20], [0.8, -20], [0.8, 100], [-0.8, 100]];
    const SEC_TAIL   = [[-2.5, -12], [2.5, -12], [2.5, -26], [-2.5, -26]];

    var _cx = 120;
    var _cy = 120;
    var _half = 114;     // semilato del percorso delle tacche
    var _awake = true;   // false in modalità a basso consumo
    var _numFont;        // carattere per i numeri delle ore (da osifont)
    var _dateFont;       // carattere piccolo per la data (da osifont)
    var _timer = null;   // timer dell'aggiornamento rapido
    var _lastSec = -1;   // ultimo secondo visto
    var _secStartMs = 0; // System.getTimer() all'inizio di quel secondo

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _cx = dc.getWidth() / 2;
        _cy = dc.getHeight() / 2;
        _half = (dc.getWidth() < dc.getHeight() ? dc.getWidth() : dc.getHeight()) / 2 - 6;
        _numFont = WatchUi.loadResource(Rez.Fonts.Numerals);
        _dateFont = WatchUi.loadResource(Rez.Fonts.DateFont);
    }

    function onUpdate(dc as Dc) as Void {
        // testi e tacche senza antialiasing, per evitare l'alone attorno ai caratteri
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(false);
        }

        var t = System.getClockTime();

        dc.setColor(C_BG, C_BG);
        dc.clear();

        drawTrack(dc);
        drawNumerals(dc);
        drawInfoColumn(dc);

        // lancette con antialiasing, per bordi morbidi
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        // Ore: avanzano in modo continuo con i minuti.
        var hourAngle = ((t.hour % 12) + t.min / 60.0) * 30.0;
        // Minuti: scattano una volta al minuto, come negli orologi di stazione.
        var minAngle = t.min * 6.0;

        drawShape(dc, hourAngle, HOUR_TAIL, C_HAND);
        drawShape(dc, hourAngle, HOUR_STEM, C_HAND);
        drawCircles(dc, hourAngle, HOUR_BODY, C_HAND);
        drawFan(dc, hourAngle, 0.0, 57.0, HOUR_TIP, C_HAND);
        drawShape(dc, minAngle, MIN_TAIL, C_HAND);
        drawShape(dc, minAngle, MIN_HUB, C_HAND);
        drawShape(dc, minAngle, MIN_BLADE, C_HAND);

        if (_awake) {
            // frazione di secondo trascorsa, per il movimento fluido
            var nowMs = System.getTimer();
            if (t.sec != _lastSec) {
                _lastSec = t.sec;
                _secStartMs = nowMs;
            }
            var frac = (nowMs - _secStartMs) / 1000.0;
            if (frac > 0.999) {
                frac = 0.999;
            }
            var secAngle = (t.sec + frac) * 360.0 / SWEEP_SECONDS;
            if (secAngle > 360.0) {
                secAngle = 360.0;   // in attesa sulle 12
            }
            drawShape(dc, secAngle, SEC_NEEDLE, C_SEC);
            drawShape(dc, secAngle, SEC_TAIL, C_SEC);
            drawCap(dc, C_SEC);
        } else {
            drawCap(dc, C_HAND);
        }
    }

    // ------------------------------------------------------------------------
    // Utilità geometriche

    // Proietta un angolo (gradi, orario dalle 12) su un quadrato di semilato h.
    function squarePoint(angleDeg as Float, h as Float) as Array<Numeric> {
        var a = Math.toRadians(angleDeg);
        var sa = Math.sin(a);
        var ca = Math.cos(a);
        var asa = sa < 0 ? -sa : sa;
        var aca = ca < 0 ? -ca : ca;
        var m = asa > aca ? asa : aca;
        return [_cx + sa * h / m, _cy - ca * h / m];
    }

    // Disegna un poligono definito in coordinate [u, v] ruotato di angleDeg.
    function drawShape(dc as Dc, angleDeg as Float, shape as Array, color as Number) as Void {
        var a = Math.toRadians(angleDeg);
        var sa = Math.sin(a);
        var ca = Math.cos(a);
        var pts = new [shape.size()];
        for (var i = 0; i < shape.size(); i += 1) {
            var p = shape[i] as Array<Numeric>;
            var u = p[0].toFloat();
            var v = p[1].toFloat();
            pts[i] = [_cx + v * sa + u * ca, _cy - v * ca + u * sa];
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
    }

    // Disegna una forma anche non convessa come ventaglio di triangoli
    // attorno al punto (pu, pv), così ogni pezzo è sempre convesso.
    function drawFan(dc as Dc, angleDeg as Float, pu as Float, pv as Float,
                     outline as Array, color as Number) as Void {
        var n = outline.size();
        for (var i = 0; i < n; i += 1) {
            var a = outline[i];
            var b = outline[(i + 1) % n];
            drawShape(dc, angleDeg, [[pu, pv], a, b], color);
        }
    }

    // Disegna cerchi definiti come [u, v, raggio], ruotati di angleDeg.
    function drawCircles(dc as Dc, angleDeg as Float, circles as Array, color as Number) as Void {
        var a = Math.toRadians(angleDeg);
        var sa = Math.sin(a);
        var ca = Math.cos(a);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < circles.size(); i += 1) {
            var c = circles[i] as Array<Numeric>;
            var u = c[0].toFloat();
            var v = c[1].toFloat();
            dc.fillCircle(_cx + v * sa + u * ca, _cy - v * ca + u * sa, c[2]);
        }
    }

    // ------------------------------------------------------------------------
    // Tacche e numeri

    function drawTrack(dc as Dc) as Void {
        dc.setColor(C_TICK, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 60; i += 1) {
            var ang = i * 6.0;
            if (i % 5 == 0) {
                var p1 = squarePoint(ang, _half.toFloat());
                var p2 = squarePoint(ang, _half - 7.0);
                dc.setPenWidth(3);
                dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
            } else {
                var p = squarePoint(ang, _half - 2.0);
                dc.fillCircle(p[0], p[1], 1.5);
            }
        }
        dc.setPenWidth(1);
    }

    function drawNumerals(dc as Dc) as Void {
        dc.setColor(C_NUM, Graphics.COLOR_TRANSPARENT);
        for (var h = 1; h <= 12; h += 1) {
            var p = squarePoint(h * 30.0, _half - 22.0);
            dc.drawText(p[0], p[1], _numFont, h.format("%d"),
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // ------------------------------------------------------------------------
    // Colonna informativa a destra

    function drawInfoColumn(dc as Dc) as Void {
        var x = _cx + 53;   // centro della colonna

        // --- Data (centro) ---
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dateStr = DAYS[(info.day_of_week as Number) - 1] + " " + (info.day as Number).format("%d");
        var bw = 46;
        var bh = 20;
        dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(x - bw / 2, _cy - bh / 2, bw, bh, 4);
        dc.setPenWidth(1);
        dc.drawText(x, _cy, _dateFont, dateStr,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // --- Batteria (sopra) ---
        var batt = System.getSystemStats().battery;
        var by = _cy - 30;
        var ix = x - 22;
        dc.setColor(batt < 20 ? C_WARN : C_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(ix, by - 5, 16, 10);
        dc.fillRectangle(ix + 16, by - 2, 2, 4);
        var fillW = ((batt / 100.0) * 12).toNumber();
        if (fillW < 1) { fillW = 1; }
        dc.fillRectangle(ix + 2, by - 3, fillW, 6);
        dc.drawText(ix + 22, by, Graphics.FONT_XTINY, batt.format("%d") + "%",
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // --- Notifiche (sotto) ---
        var n = System.getDeviceSettings().notificationCount;
        var ny = _cy + 30;
        dc.setColor(n > 0 ? C_TEXT : C_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(ix, ny - 5, 16, 11);
        dc.drawLine(ix, ny - 5, ix + 8, ny + 1);
        dc.drawLine(ix + 15, ny - 5, ix + 7, ny + 1);
        dc.drawText(ix + 22, ny, Graphics.FONT_XTINY, n.format("%d"),
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ------------------------------------------------------------------------

    function drawCap(dc as Dc, color as Number) as Void {
        dc.setColor(C_HAND, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, _cy, 9);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, _cy, 3.5);
    }

    // Modalità a basso consumo: Garmin aggiorna il quadrante solo una volta
    // al minuto, quindi la lancetta dei secondi viene nascosta.

    function onExitSleep() as Void {
        _awake = true;
        startTimer();
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _awake = false;
        stopTimer();
        WatchUi.requestUpdate();
    }

    // ------------------------------------------------------------------------
    // Aggiornamento rapido: Garmin permette i timer ai quadranti solo dopo il
    // risveglio, finché l'orologio non torna a basso consumo.

    function startTimer() as Void {
        if (_timer == null) {
            _timer = new Timer.Timer();
        }
        _timer.stop();
        _timer.start(method(:onTick), FRAME_MS, true);
    }

    function stopTimer() as Void {
        if (_timer != null) {
            _timer.stop();
        }
    }

    function onTick() as Void {
        WatchUi.requestUpdate();
    }
}
