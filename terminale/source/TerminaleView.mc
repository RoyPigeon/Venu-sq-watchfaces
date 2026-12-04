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

// Quadrante "Terminale": lo schermo di un vecchio computer a 8 bit.
// Fondo blu pieno, cornice e testo lilla chiaro, carattere 8x8 originale.
//
//   riga 1  data           LUN 02 NOV
//   riga 2  ora            10:31:45   (più alta; il cursore lampeggia sull'ultima cifra)
//   riga 3  batteria e     B.078% ✉ 03
//           notifiche
//   riga 4  battito        ♥ 072BPM
//
// Al risveglio lo schermo si svuota e i dati vengono "battuti" un carattere
// alla volta, con il cursore pieno che precede ogni carattere.
//
// Nel carattere piccolo '{' è il cuore e '}' la busta.
class TerminaleView extends WatchUi.WatchFace {

    // --- Colori (valori "sicuri" per display a 64 colori) -------------------
    const C_BORDER = 0xAAAAFF;   // cornice esterna
    const C_BG     = 0x0000AA;   // schermo blu pieno
    const C_FG     = 0xAAAAFF;   // testo e cursore

    // --- Geometria ----------------------------------------------------------
    const BORDER = 12;                      // spessore della cornice
    const X0 = 24;                          // margine sinistro del testo
    const ROW_Y = [40, 80, 144, 184];       // cima di ogni riga
    const SM_W = 16;  const SM_H = 16;      // casella del carattere piccolo
    const BIG_W = 24; const BIG_H = 32;     // casella del carattere dell'ora

    // --- Tempi, in millisecondi ---------------------------------------------
    const FRAME_MS  = 50;     // un fotogramma ogni 50 ms = 20 al secondo (minimo Garmin)
    const PRE_MS    = 600;    // schermo vuoto con il cursore, prima di battere
    const PRE_BLINK = 150;    // lampeggio del cursore in quell'attesa
    const KEY_MS    = 50;     // tempo tra un tasto e l'altro...
    const SLOW_MS   = 100;    // ...e ogni tanto una piccola esitazione

    const DAYS   = ["DOM", "LUN", "MAR", "MER", "GIO", "VEN", "SAB"];
    const MONTHS = ["GEN", "FEB", "MAR", "APR", "MAG", "GIU",
                    "LUG", "AGO", "SET", "OTT", "NOV", "DIC"];
    const HEART    = "{";
    const ENVELOPE = "}";

    var _small;
    var _big;

    var _awake = true;
    var _fast = false;           // true mentre gira il timer rapido
    var _timer = null;
    var _now = 0;

    var _lastSec = -1;           // per sapere a che punto del secondo siamo
    var _secStartMs = 0;

    var _typeOn = false;         // battitura in corso
    var _typeStart = 0;
    var _typeAt = [];            // istante di ogni tasto, dall'inizio della battitura

    function initialize() {
        WatchFace.initialize();
        startTyping();   // anche alla prima comparsa del quadrante
    }

    function onLayout(dc as Dc) as Void {
        _small = WatchUi.loadResource(Rez.Fonts.TermSmall);
        _big = WatchUi.loadResource(Rez.Fonts.TermBig);
    }

    // ------------------------------------------------------------------------

    function onUpdate(dc as Dc) as Void {
        // niente antialiasing: il carattere è fatto di blocchi di pixel
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(false);
        }

        var t = System.getClockTime();
        _now = System.getTimer();
        if (t.sec != _lastSec) {
            _lastSec = t.sec;
            _secStartMs = _now;
        }

        // --- testi delle quattro righe, con gli zeri di riempimento ---
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dateStr = DAYS[(info.day_of_week as Number) - 1] + " "
                    + (info.day as Number).format("%02d") + " "
                    + MONTHS[(info.month as Number) - 1];

        var hour = t.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        var timeStr = hour.format("%02d") + ":" + t.min.format("%02d");
        if (_awake) {
            timeStr += ":" + t.sec.format("%02d");
        }

        var batt = System.getSystemStats().battery.toNumber();
        if (batt > 100) { batt = 100; }
        if (batt < 0) { batt = 0; }
        var notif = System.getDeviceSettings().notificationCount;
        if (notif > 99) { notif = 99; }
        var battStr = "B." + batt.format("%03d") + "% " + ENVELOPE + " " + notif.format("%02d");

        var hr = getHeartRate();
        var hrStr = HEART + " " + (hr != null ? (hr as Number).format("%03d") : "---") + "BPM";

        var rows = [dateStr, timeStr, battStr, hrStr];

        // --- cornice e schermo ---
        dc.setColor(C_BORDER, C_BORDER);
        dc.clear();
        dc.setColor(C_BG, C_BG);
        dc.fillRectangle(BORDER, BORDER, dc.getWidth() - 2 * BORDER, dc.getHeight() - 2 * BORDER);

        // --- battitura del risveglio ---
        // (solo con l'aggiornamento rapido: a un fotogramma al secondo
        // la battitura sarebbe una serie di scatti)
        if (_awake && _typeOn && _fast) {
            var elapsed = _now - _typeStart;
            var total = 0;
            for (var j = 0; j < 4; j += 1) {
                total += (rows[j] as String).length();
            }
            if (elapsed < PRE_MS) {
                // schermo vuoto, il cursore lampeggia in attesa
                drawTyped(dc, rows, 0, (elapsed / PRE_BLINK) % 2 == 0);
                return;
            }
            var keys = 0;
            while (keys < total && keys < _typeAt.size() && (_typeAt[keys] as Number) <= elapsed - PRE_MS) {
                keys += 1;
            }
            if (keys < total) {
                drawTyped(dc, rows, keys, true);
                return;
            }
            _typeOn = false;
        }

        // --- schermo completo ---
        for (var r = 0; r < 4; r += 1) {
            drawRow(dc, rows[r] as String, r);
        }

        if (_awake) {
            // cursore lampeggiante sull'ultima cifra dei secondi:
            // acceso nella prima metà di ogni secondo
            var on = _fast ? (_now - _secStartMs) < 500 : t.sec % 2 == 0;
            if (on) {
                var k = timeStr.length() - 1;
                drawCursor(dc, 1, k, timeStr.substring(k, k + 1));
            }
        } else {
            // a basso consumo: ore e minuti, e il cursore fermo subito dopo
            drawCursor(dc, 1, timeStr.length(), null);
        }
    }

    // ------------------------------------------------------------------------
    // Testo e cursore

    // Una riga intera; la riga 1 (l'ora) usa il carattere grande.
    function drawRow(dc as Dc, s as String, r as Number) as Void {
        dc.setColor(C_FG, Graphics.COLOR_TRANSPARENT);
        dc.drawText(X0, ROW_Y[r], r == 1 ? _big : _small, s, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Cursore pieno nella casella k della riga r. Se ch non è null, il
    // carattere resta visibile in negativo dentro il cursore.
    function drawCursor(dc as Dc, r as Number, k as Number, ch) as Void {
        var w = r == 1 ? BIG_W : SM_W;
        var h = r == 1 ? BIG_H : SM_H;
        var x = X0 + k * w;
        var y = ROW_Y[r] as Number;
        dc.setColor(C_FG, C_FG);
        dc.fillRectangle(x, y, w, h);
        if (ch != null) {
            dc.setColor(C_BG, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, r == 1 ? _big : _small, ch as String, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // Schermo durante la battitura: i primi "keys" caratteri, riga dopo riga,
    // e il cursore pieno sulla casella successiva.
    function drawTyped(dc as Dc, rows as Array, keys as Number, cursorOn as Boolean) as Void {
        var left = keys;
        for (var r = 0; r < 4; r += 1) {
            var s = rows[r] as String;
            var n = s.length();
            if (left < n) {
                if (left > 0) {
                    drawRow(dc, s.substring(0, left), r);
                }
                if (cursorOn) {
                    drawCursor(dc, r, left, null);
                }
                return;
            }
            drawRow(dc, s, r);
            left -= n;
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

    // Prepara la battitura: un tasto ogni KEY_MS, con qualche esitazione.
    function startTyping() as Void {
        _typeAt = new [48];
        var t = 0;
        for (var k = 0; k < 48; k += 1) {
            t += (Math.rand() % 4 == 0) ? SLOW_MS : KEY_MS;
            _typeAt[k] = t;
        }
        _typeStart = System.getTimer();
        _typeOn = true;
    }

    function onExitSleep() as Void {
        _awake = true;
        startTyping();
        startTimer();
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _awake = false;
        _typeOn = false;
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
