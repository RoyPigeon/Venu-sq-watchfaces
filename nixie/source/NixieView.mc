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

// Quadrante "Nixie": cifre luminose in stile nixie su metallo spazzolato.
//
//   cifre       HH • MM, con il punto al neon rosso che lampeggia ogni secondo
//   finestre    GI 29.10   /   ⚠ 03   /   ♥.072
//
// Animazioni (nei ~10 secondi dopo il risveglio il quadrante si aggiorna ogni
// FRAME_MS millisecondi):
// - al risveglio i catodi scorrono in sequenza come una slot machine, come fanno
//   gli orologi nixie veri per mantenere sani i catodi, e si fermano un tubo
//   alla volta da sinistra verso destra;
// - quando una cifra cambia, la vecchia si spegne e la nuova si accende in
//   dissolvenza (FADE_MS);
// - il guizzo: in un momento a caso dopo la slot machine, una cifra (a volte
//   due) accende per un istante il catodo sbagliato, come nei tubi veri.
//
// Lo sfondo (metallo, finestrelle delle cifre, bulbo del punto, finestre) è un'immagine fissa:
// ogni fotogramma disegna solo le parti accese.
class NixieView extends WatchUi.WatchFace {

    // --- Colori (valori "sicuri" per display a 64 colori) -------------------
    const C_HALO   = 0x550000;   // alone dei catodi accesi
    const C_BODY   = 0xFF5500;   // corpo della cifra
    const C_CORE   = 0xFFAA55;   // nucleo incandescente
    const C_DIM    = 0xAA5500;   // cifra a metà accensione
    const C_GLASS  = 0x000000;   // fondo delle finestre
    const C_RED_H  = 0x550000;   // punto al neon: alone
    const C_RED_B  = 0xAA0000;   //                corpo
    const C_RED_C  = 0xFF5555;   //                nucleo

    // --- Geometria (deve corrispondere allo sfondo) -------------------------
    const TUBE_W = 33;                  // larghezza di ogni finestrella
    const TUBE_X = [7, 44, 90, 127];    // bordo sinistro di ogni finestrella
    const DIGIT_CY = 115;
    const DOT_X = 83;
    const DOT_Y = 115;
    const PANEL_X = 166;
    const PANEL_W = 66;
    const PANEL_CY = [76, 115, 154];

    // --- Tempi, in millisecondi ---------------------------------------------
    const FRAME_MS = 100;     // un fotogramma ogni 100 ms = 10 al secondo
    const FADE_MS  = 300;     // dissolvenza al cambio di cifra
    const CYCLE_MS = 1700;    // durata della slot machine al risveglio
    const GLITCH_MS = 200;    // durata del guizzo

    const DAYS = ["DO", "LU", "MA", "ME", "GI", "VE", "SA"];

    var _bg;
    var _nixHalo;
    var _nixBody;
    var _nixCore;
    var _smHalo;
    var _smCore;

    var _awake = true;
    var _fast = false;           // true mentre gira il timer rapido
    var _timer = null;
    var _now = 0;

    var _cycleOn = false;        // slot machine in corso
    var _cycleStart = 0;
    var _elapsed = 0;

    var _lastSec = -1;           // per sapere a che punto del secondo siamo
    var _secStartMs = 0;

    var _glitchCount = 0;        // guizzi previsti per questo risveglio (1 o 2)
    var _glitchAt = [0, 0];      // ms dal risveglio
    var _glitchTube = [0, 0];    // quale cifra
    var _glitchStep = [1, 1];    // di quanto sbaglia (da 1 a 9)

    var _prevDigits = null;      // cifre del fotogramma precedente
    var _fadeFrom = ["", "", "", ""];
    var _fadeAt = [0, 0, 0, 0];

    function initialize() {
        WatchFace.initialize();
        startCycle();   // anche alla prima comparsa del quadrante
    }

    function onLayout(dc as Dc) as Void {
        _bg = WatchUi.loadResource(Rez.Drawables.Background);
        _nixHalo = WatchUi.loadResource(Rez.Fonts.NixHalo);
        _nixBody = WatchUi.loadResource(Rez.Fonts.NixBody);
        _nixCore = WatchUi.loadResource(Rez.Fonts.NixCore);
        _smHalo = WatchUi.loadResource(Rez.Fonts.SmHalo);
        _smCore = WatchUi.loadResource(Rez.Fonts.SmCore);
    }

    // ------------------------------------------------------------------------

    function onUpdate(dc as Dc) as Void {
        // niente antialiasing: i caratteri sono già disegnati pixel per pixel
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(false);
        }

        var t = System.getClockTime();
        _now = System.getTimer();

        // a che punto del secondo siamo (serve al lampeggio del punto)
        if (t.sec != _lastSec) {
            _lastSec = t.sec;
            _secStartMs = _now;
        }

        // slot machine del risveglio
        var cycling = false;
        if (_awake && _cycleOn) {
            _elapsed = _now - _cycleStart;
            if (_elapsed < CYCLE_MS) {
                cycling = true;
            } else {
                _cycleOn = false;
            }
        }

        // --- ore e minuti, nel formato 12 o 24 ore dell'orologio ---
        var hour = t.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        var hhmm = hour.format("%02d") + t.min.format("%02d");

        dc.drawBitmap(0, 0, _bg);

        // --- tubi ---
        for (var i = 0; i < 4; i += 1) {
            var ch = hhmm.substring(i, i + 1) as String;

            if (cycling && _elapsed < settleTime(i)) {
                // catodi in sequenza, sfasati da un tubo all'altro
                drawNixie(dc, i, cycleDigit(i * 3), 2);
                _fadeFrom[i] = "";
                continue;
            }

            var wrong = glitchDigit(i, ch);
            if (wrong != null) {
                // catodo sbagliato acceso, quello giusto traspare appena
                drawNixie(dc, i, ch, 0);
                drawNixie(dc, i, wrong as String, 2);
                continue;
            }

            if (_fast && _prevDigits != null && !ch.equals(_prevDigits[i])) {
                _fadeFrom[i] = _prevDigits[i];
                _fadeAt[i] = _now;
            }

            var phase = 1.0;
            if (_fast && !(_fadeFrom[i] as String).equals("")) {
                phase = (_now - _fadeAt[i]) / FADE_MS.toFloat();
            }
            if (phase < 0.5) {
                // la vecchia cifra si spegne, la nuova comincia ad accendersi
                drawNixie(dc, i, _fadeFrom[i] as String, 1);
                drawNixie(dc, i, ch, 0);
            } else if (phase < 1.0) {
                drawNixie(dc, i, ch, 1);
            } else {
                _fadeFrom[i] = "";
                drawNixie(dc, i, ch, 2);
            }
        }
        _prevDigits = [hhmm.substring(0, 1), hhmm.substring(1, 2),
                       hhmm.substring(2, 3), hhmm.substring(3, 4)];

        // --- punto al neon: acceso nella prima metà di ogni secondo ---
        var dotOn = true;
        if (_awake) {
            if (_fast) {
                dotOn = (_now - _secStartMs) < 500;
            } else {
                dotOn = t.sec % 2 == 0;   // senza timer rapido: un secondo sì, uno no
            }
        }
        if (dotOn) {
            dc.setColor(C_RED_H, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(DOT_X, DOT_Y, 5);
            dc.setColor(C_RED_B, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(DOT_X, DOT_Y, 3);
            dc.setColor(C_RED_C, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(DOT_X - 1, DOT_Y - 1, 1);
        }

        // --- finestre a destra ---
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dateStr = DAYS[(info.day_of_week as Number) - 1] + " "
                    + (info.day as Number).format("%02d") + "."
                    + (info.month as Number).format("%02d");

        var notif = System.getDeviceSettings().notificationCount;
        if (notif > 99) { notif = 99; }
        var notifStr = notif.format("%02d");

        var hr = getHeartRate();
        var hrStr = hr != null ? (hr as Number).format("%03d") : "---";

        if (cycling) {
            // anche le cifre delle finestre girano, e si fermano riga per riga
            if (_elapsed < 900)  { dateStr = scrambleDigits(dateStr, 1); }
            if (_elapsed < 1200) { notifStr = scrambleDigits(notifStr, 5); }
            if (_elapsed < 1500) { hrStr = scrambleDigits(hrStr, 7); }
        }

        // riga 1: data, centrata
        var w = dc.getTextWidthInPixels(dateStr, _smCore);
        drawGlowText(dc, dateStr, PANEL_X + (PANEL_W - w) / 2, PANEL_CY[0]);

        // riga 2: triangolo di pericolo e due cifre
        w = dc.getTextWidthInPixels(notifStr, _smCore);
        var x = PANEL_X + (PANEL_W - (16 + 4 + w)) / 2;
        drawWarning(dc, x, PANEL_CY[1]);
        drawGlowText(dc, notifStr, x + 20, PANEL_CY[1]);

        // riga 3: cuore, punto e tre cifre
        var s = "." + hrStr;
        w = dc.getTextWidthInPixels(s, _smCore);
        x = PANEL_X + (PANEL_W - (13 + 2 + w)) / 2;
        drawHeart(dc, x, PANEL_CY[2]);
        drawGlowText(dc, s, x + 15, PANEL_CY[2]);
    }

    // ------------------------------------------------------------------------
    // Tubi

    // level: 2 = acceso, 1 = a metà (si accende o si spegne), 0 = appena visibile
    function drawNixie(dc as Dc, i as Number, ch as String, level as Number) as Void {
        var x = TUBE_X[i] as Number;
        var cx = x + TUBE_W / 2;
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        if (level == 2) {
            dc.setColor(C_HALO, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, DIGIT_CY, _nixHalo, ch, just);
            dc.setColor(C_BODY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, DIGIT_CY, _nixBody, ch, just);
            dc.setColor(C_CORE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, DIGIT_CY, _nixCore, ch, just);
        } else if (level == 1) {
            dc.setColor(C_HALO, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, DIGIT_CY, _nixHalo, ch, just);
            dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, DIGIT_CY, _nixBody, ch, just);
        } else {
            dc.setColor(C_HALO, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, DIGIT_CY, _nixBody, ch, just);
        }
    }

    // Se la cifra i è nel mezzo di un guizzo, restituisce la cifra sbagliata.
    function glitchDigit(i as Number, ch as String) {
        if (!_awake || !_fast) {
            return null;
        }
        var since = _now - _cycleStart;
        for (var k = 0; k < _glitchCount; k += 1) {
            var at = _glitchAt[k] as Number;
            if (_glitchTube[k] == i && since >= at && since < at + GLITCH_MS) {
                var n = ((ch.toNumber() as Number) + (_glitchStep[k] as Number)) % 10;
                return n.format("%d");
            }
        }
        return null;
    }

    // Prepara i guizzi di questo risveglio: dopo la slot machine e prima che
    // l'orologio torni a basso consumo (circa 10 secondi).
    function scheduleGlitches() as Void {
        _glitchCount = 1 + Math.rand() % 2;
        for (var k = 0; k < 2; k += 1) {
            _glitchAt[k] = CYCLE_MS + 800 + Math.rand() % 5000;
            _glitchTube[k] = Math.rand() % 4;
            _glitchStep[k] = 1 + Math.rand() % 9;
        }
    }

    // Istante in cui il tubo i smette di girare: da sinistra verso destra.
    function settleTime(i as Number) as Number {
        return 600 + i * 300;
    }

    // Cifra della slot machine: avanza di uno a ogni fotogramma.
    function cycleDigit(offset as Number) as String {
        var n = (_elapsed / FRAME_MS + offset) % 10;
        return n.format("%d");
    }

    // Sostituisce le cifre di una stringa con cifre che scorrono.
    function scrambleDigits(s as String, offset as Number) as String {
        var out = "";
        for (var i = 0; i < s.length(); i += 1) {
            var c = s.substring(i, i + 1) as String;
            if ("0123456789".find(c) != null) {
                c = cycleDigit(offset + i * 3);
            }
            out += c;
        }
        return out;
    }

    // ------------------------------------------------------------------------
    // Finestre

    // Testo luminoso: alone scuro e nucleo arancione. x è il bordo sinistro.
    function drawGlowText(dc as Dc, s as String, x as Number, cy as Number) as Void {
        var just = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(C_HALO, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, cy, _smHalo, s, just);
        dc.setColor(C_BODY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, cy, _smCore, s, just);
    }

    // Triangolo di pericolo con punto esclamativo, largo 16. x è il bordo sinistro.
    function drawWarning(dc as Dc, x as Number, cy as Number) as Void {
        dc.setColor(C_HALO, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + 7, cy - 8], [x + 15, cy + 7], [x - 1, cy + 7]]);
        dc.setColor(C_BODY, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + 7, cy - 6], [x + 14, cy + 6], [x, cy + 6]]);
        dc.setColor(C_GLASS, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + 7, cy - 3], [x + 11, cy + 4], [x + 3, cy + 4]]);
        dc.setColor(C_BODY, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + 6, cy - 2, 2, 4);
        dc.fillRectangle(x + 6, cy + 3, 2, 2);
    }

    // Cuore luminoso, largo 13. x è il bordo sinistro.
    function drawHeart(dc as Dc, x as Number, cy as Number) as Void {
        for (var k = 1; k >= 0; k -= 1) {
            dc.setColor(k == 1 ? C_HALO : C_BODY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + 3, cy - 2, 3 + k);
            dc.fillCircle(x + 9, cy - 2, 3 + k);
            dc.fillPolygon([[x - k, cy - 1], [x + 12 + k, cy - 1], [x + 6, cy + 6 + k]]);
        }
    }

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

    function startCycle() as Void {
        _cycleStart = System.getTimer();
        _cycleOn = true;
    }

    function onExitSleep() as Void {
        _awake = true;
        startCycle();
        scheduleGlitches();
        startTimer();
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _awake = false;
        _cycleOn = false;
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
