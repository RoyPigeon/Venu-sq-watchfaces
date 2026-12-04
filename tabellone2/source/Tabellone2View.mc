import Toybox.ActivityMonitor;
import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

// Quadrante "Tabellone 2": pannello LED a matrice di punti, verde su nero.
// Stessa disposizione del Tabellone:
//
//   riga 1  data           LUN 02 NOV
//   riga 2  ora            08 : 50 : 45
//   riga 3  stato          BAT 78% ✉ 3
//   riga 4  battito        ♥ 72BPM
//
// Ogni carattere è una matrice di 5x7 punti. I punti spenti sono nell'immagine
// di sfondo; i caratteri fermi si disegnano con un carattere a punti (un solo
// comando per lettera); solo le caselle che stanno cambiando si disegnano
// punto per punto.
//
// Animazioni (nei ~10 secondi dopo il risveglio il quadrante si aggiorna ogni
// FRAME_MS millisecondi):
// - cambio di carattere: i punti vecchi si spengono e i nuovi si accendono in
//   ordine casuale (FLIP_MS);
// - risveglio: tutta la matrice si accende punto per punto a caso, poi si
//   spengono i punti in più e restano i caratteri (WAKE_STEPS x WAKE_STEP_MS).
class Tabellone2View extends WatchUi.WatchFace {

    // --- Colori -------------------------------------------------------------
    const C_ON   = 0xAAFFAA;   // punti accesi, verde chiaro
    const C_WARN = 0xFFAA00;   // batteria scarica

    // --- Geometria delle caselle (origine del primo punto di ogni casella) --
    //  0-9   data      10-15 ora (punti grandi)    16-26 stato    27-33 battito
    const CELL_X = [19, 40, 61, 82, 103, 124, 145, 166, 187, 208,
                    8, 43, 88, 123, 168, 203,
                    8, 29, 50, 71, 92, 113, 134, 155, 176, 197, 218,
                    50, 71, 92, 113, 134, 155, 176];
    const CELL_Y = [34, 34, 34, 34, 34, 34, 34, 34, 34, 34,
                    80, 80, 80, 80, 80, 80,
                    147, 147, 147, 147, 147, 147, 147, 147, 147, 147, 147,
                    184, 184, 184, 184, 184, 184, 184];
    const N_CELLS = 34;
    const BIG_FIRST = 10;  const BIG_LAST = 15;
    const BIG_PITCH = 6;   const BIG_DOT = 4;
    const SM_PITCH = 3;    const SM_DOT = 2;
    const COLON_X = [78, 158];
    const COLON_Y = [92, 104];

    // --- Tempi, in millisecondi ---------------------------------------------
    const FRAME_MS     = 50;    // 20 fotogrammi al secondo (minimo Garmin)
    const FLIP_MS      = 300;   // cambio di un carattere
    const WAKE_STEP_MS = 60;    // un gradino del risveglio
    const WAKE_STEPS   = 10;    // 5 per accendere, 5 per spegnere i punti in più

    const DAYS   = ["DOM", "LUN", "MAR", "MER", "GIO", "VEN", "SAB"];
    const MONTHS = ["GEN", "FEB", "MAR", "APR", "MAG", "GIU",
                    "LUG", "AGO", "SET", "OTT", "NOV", "DIC"];

    // --- Carattere 5x7: per ogni carattere 7 righe, bit 4 = colonna di sinistra.
    // '&' è il cuore, '@' la busta. Stesso disegno del carattere a punti.
    const CHARS = "0123456789ABCDEFGILMNOPRSTUV%-&@ ";
    const GLYPHS = [
        [14, 17, 19, 21, 25, 17, 14], [4, 12, 4, 4, 4, 4, 14],
        [14, 17, 1, 2, 4, 8, 31],     [14, 17, 1, 6, 1, 17, 14],
        [2, 6, 10, 18, 31, 2, 2],     [31, 16, 30, 1, 1, 17, 14],
        [6, 8, 16, 30, 17, 17, 14],   [31, 1, 2, 4, 8, 8, 8],
        [14, 17, 17, 14, 17, 17, 14], [14, 17, 17, 15, 1, 2, 12],
        [14, 17, 17, 31, 17, 17, 17], [30, 17, 17, 30, 17, 17, 30],
        [14, 17, 16, 16, 16, 17, 14], [28, 18, 17, 17, 17, 18, 28],
        [31, 16, 16, 30, 16, 16, 31], [31, 16, 16, 30, 16, 16, 16],
        [14, 17, 16, 23, 17, 17, 15], [14, 4, 4, 4, 4, 4, 14],
        [16, 16, 16, 16, 16, 16, 31], [17, 27, 21, 21, 17, 17, 17],
        [17, 25, 21, 19, 17, 17, 17], [14, 17, 17, 17, 17, 17, 14],
        [30, 17, 17, 30, 16, 16, 16], [30, 17, 17, 30, 20, 18, 17],
        [15, 16, 16, 14, 1, 1, 30],   [31, 4, 4, 4, 4, 4, 4],
        [17, 17, 17, 17, 17, 17, 14], [17, 17, 17, 17, 17, 10, 4],
        [24, 25, 2, 4, 8, 19, 3],     [0, 0, 0, 31, 0, 0, 0],
        [0, 10, 31, 31, 14, 4, 0],    [0, 31, 27, 21, 17, 31, 0],
        [0, 0, 0, 0, 0, 0, 0]
    ];

    var _panel;
    var _big;
    var _small;

    var _awake = true;
    var _fast = false;           // true mentre gira il timer rapido
    var _timer = null;
    var _now = 0;
    var _lastSec = -1;
    var _secStartMs = 0;

    var _perm = new [35];        // ordine casuale dei punti di una casella
    var _wakeOn = false;
    var _wakeStart = 0;

    var _prev = null;            // testo del fotogramma precedente
    var _flipFrom = new [34];    // carattere vecchio delle caselle che cambiano
    var _flipAt = new [34];

    function initialize() {
        WatchFace.initialize();
        shuffle();
    }

    function onLayout(dc as Dc) as Void {
        _panel = WatchUi.loadResource(Rez.Drawables.Panel);
        _big = WatchUi.loadResource(Rez.Fonts.DotBig);
        _small = WatchUi.loadResource(Rez.Fonts.DotSmall);
    }

    // ------------------------------------------------------------------------

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(false);
        }
        var t = System.getClockTime();
        _now = System.getTimer();
        if (t.sec != _lastSec) {
            _lastSec = t.sec;
            _secStartMs = _now;
        }

        // --- testo di tutte le caselle, nell'ordine di CELL_X ---
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dateStr = DAYS[(info.day_of_week as Number) - 1] + " "
                    + (info.day as Number).format("%02d") + " "
                    + MONTHS[(info.month as Number) - 1];
        var timeStr = t.hour.format("%02d") + t.min.format("%02d")
                    + (_awake ? t.sec.format("%02d") : "  ");
        var batt = System.getSystemStats().battery.toNumber();
        if (batt > 100) { batt = 100; }
        if (batt < 0) { batt = 0; }
        var notif = System.getDeviceSettings().notificationCount;
        if (notif > 99) { notif = 99; }
        var statStr = "BAT" + batt.format("%3d") + "% @" + notif.format("%2d");
        var hr = getHeartRate();
        var hrStr = "&" + (hr != null ? (hr as Number).format("%3d") : "---") + "BPM";
        var text = dateStr + timeStr + statStr + hrStr;

        // --- risveglio in corso? ---
        var wakeStep = -1;
        if (_awake && _fast && _wakeOn) {
            wakeStep = (_now - _wakeStart) / WAKE_STEP_MS;
            if (wakeStep >= WAKE_STEPS) {
                _wakeOn = false;
                wakeStep = -1;
            }
        }

        dc.drawBitmap(0, 0, _panel);

        for (var k = 0; k < N_CELLS; k += 1) {
            var ch = text.substring(k, k + 1) as String;
            var color = (batt < 20 && k >= 19 && k <= 22) ? C_WARN : C_ON;

            if (wakeStep >= 0) {
                drawWake(dc, k, ch, wakeStep, color);
                continue;
            }

            // inizio di un cambio: si ricorda il carattere vecchio
            if (_fast && _prev != null) {
                var old = (_prev as String).substring(k, k + 1) as String;
                if (!old.equals(ch)) {
                    _flipFrom[k] = old;
                    _flipAt[k] = _now;
                }
            }

            if (_fast && _flipFrom[k] != null) {
                var phase = (_now - (_flipAt[k] as Number)) / FLIP_MS.toFloat();
                if (phase < 1.0) {
                    drawFlip(dc, k, _flipFrom[k] as String, ch, phase, color);
                    continue;
                }
                _flipFrom[k] = null;
            }

            if (!ch.equals(" ")) {
                dc.setColor(color, Graphics.COLOR_TRANSPARENT);
                dc.drawText(CELL_X[k], CELL_Y[k], isBig(k) ? _big : _small, ch, Graphics.TEXT_JUSTIFY_LEFT);
            }
        }
        _prev = text;

        // --- due punti: accesi nella prima metà di ogni secondo ---
        var colonOn = true;
        if (_awake) {
            colonOn = _fast ? (_now - _secStartMs) < 500 : t.sec % 2 == 0;
        }
        if (colonOn && wakeStep < 0) {
            dc.setColor(C_ON, Graphics.COLOR_TRANSPARENT);
            for (var i = 0; i < 2; i += 1) {
                for (var j = 0; j < 2; j += 1) {
                    dc.fillRoundedRectangle(COLON_X[i], COLON_Y[j], BIG_DOT, BIG_DOT, 1);
                }
            }
        }
    }

    // ------------------------------------------------------------------------
    // Punti

    function isBig(k as Number) as Boolean {
        return k >= BIG_FIRST && k <= BIG_LAST;
    }

    // Righe del carattere (7 maschere di 5 bit).
    function glyph(ch as String) as Array<Number> {
        var i = CHARS.find(ch);
        if (i == null) {
            i = CHARS.length() - 1;   // spazio
        }
        return GLYPHS[i] as Array<Number>;
    }

    // Posizione del punto d (0..34) della casella k nell'ordine casuale.
    function rank(k as Number, d as Number) as Number {
        return ((_perm[d] as Number) + k * 7) % 35;
    }

    function drawDot(dc as Dc, k as Number, c as Number, r as Number) as Void {
        if (isBig(k)) {
            dc.fillRoundedRectangle(CELL_X[k] + c * BIG_PITCH, CELL_Y[k] + r * BIG_PITCH, BIG_DOT, BIG_DOT, 1);
        } else {
            dc.fillRectangle(CELL_X[k] + c * SM_PITCH, CELL_Y[k] + r * SM_PITCH, SM_DOT, SM_DOT);
        }
    }

    // Cambio di carattere: i punti già "passati" mostrano il nuovo carattere,
    // gli altri ancora il vecchio.
    function drawFlip(dc as Dc, k as Number, oldCh as String, newCh as String,
                      phase as Float, color as Number) as Void {
        var a = glyph(oldCh);
        var b = glyph(newCh);
        var done = (phase * 35).toNumber();
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        for (var r = 0; r < 7; r += 1) {
            for (var c = 0; c < 5; c += 1) {
                var bit = 4 - c;
                var g = rank(k, r * 5 + c) < done ? b : a;
                if (((g[r] >> bit) & 1) == 1) {
                    drawDot(dc, k, c, r);
                }
            }
        }
    }

    // Risveglio: nei primi 5 gradini si accendono 7 punti a caso per gradino,
    // nei successivi 5 si spengono quelli che non fanno parte del carattere.
    function drawWake(dc as Dc, k as Number, ch as String, step as Number, color as Number) as Void {
        var g = glyph(ch);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        for (var r = 0; r < 7; r += 1) {
            for (var c = 0; c < 5; c += 1) {
                var rk = rank(k, r * 5 + c);
                var lit;
                if (step < 5) {
                    lit = rk < (step + 1) * 7;
                } else {
                    lit = ((g[r] >> (4 - c)) & 1) == 1 || rk < 35 - (step - 4) * 7;
                }
                if (lit) {
                    drawDot(dc, k, c, r);
                }
            }
        }
    }

    // Nuovo ordine casuale dei 35 punti (mescolamento di Fisher-Yates).
    function shuffle() as Void {
        for (var i = 0; i < 35; i += 1) {
            _perm[i] = i;
        }
        for (var n = 34; n > 0; n -= 1) {
            var j = Math.rand() % (n + 1);
            var tmp = _perm[n];
            _perm[n] = _perm[j];
            _perm[j] = tmp;
        }
    }

    // ------------------------------------------------------------------------
    // Dati

    // Battito: prima il valore in tempo reale, poi l'ultimo campione registrato.
    function getHeartRate() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            var it = ActivityMonitor.getHeartRateHistory(1, true);
            var sample = it.next();
            if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                return sample.heartRate;
            }
        }
        return null;
    }

    // ------------------------------------------------------------------------
    // Risveglio, basso consumo e aggiornamento rapido

    function onExitSleep() as Void {
        _awake = true;
        shuffle();
        _wakeStart = System.getTimer();
        _wakeOn = true;
        startTimer();
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _awake = false;
        _wakeOn = false;
        stopTimer();
        WatchUi.requestUpdate();
    }

    // Garmin permette i timer ai quadranti solo dopo il risveglio,
    // finché l'orologio non torna a basso consumo.
    function startTimer() as Void {
        if (_timer == null) {
            _timer = new Timer.Timer();
        }
        _timer.stop();
        _timer.start(method(:onTick), FRAME_MS, true);
        _fast = true;
    }

    function stopTimer() as Void {
        if (_timer != null) {
            _timer.stop();
        }
        _fast = false;
    }

    function onTick() as Void {
        WatchUi.requestUpdate();
    }
}
