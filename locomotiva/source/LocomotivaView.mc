import Toybox.ActivityMonitor;
import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;
import Toybox.Weather;

// Quadrante "Locomotiva": una diesel a muso di bulldog in livrea mimetica
// avanza nel deserto, in stile sala giochi.
//
//   in alto     B.078%    granata con il numero di notifiche    ♥072
//   a destra    ore e minuti come mostrine di ottone, punto rosso nella ghiera
//   in basso    binario in prospettiva e data
//
// Livelli, dal fondo: sfondo, traversine e rotaia lontana, locomotiva,
// rotaia vicina, sipario retinato a sinistra, HUD, mostrine, data,
// retinatura dell'accensione.
//
// Animazioni (nei ~10 secondi dopo il risveglio il quadrante si aggiorna ogni
// FRAME_MS millisecondi):
// - a ogni traversina che passa sotto il carrello la locomotiva si alza di un
//   pixel e ricade: binario e sobbalzo hanno lo stesso ritmo (TIE_MS);
// - il punto rosso lampeggia mezzo secondo acceso e mezzo spento;
// - al risveglio lo schermo si accende dal nero a gradini, come un cabinato.
//
// Ambientazione secondo l'altezza del Sole nel luogo dell'ultima posizione nota:
// giorno sopra i 6°, tramonto (o alba) tra +6° e -6°, notte sotto i -6°.
// Si ricontrolla una volta al minuto; in memoria c'è solo lo sfondo del momento.
class LocomotivaView extends WatchUi.WatchFace {

    // --- Colori (valori "sicuri" per display a 64 colori) -------------------
    const C_RAIL     = 0xAAAAAA;
    const C_RAIL_D   = 0x555555;
    const C_TIE      = 0xAA5500;   // traversine: faccia superiore
    const C_TIE_SIDE = 0x550000;   //             fianco
    const C_WHITE    = 0xFFFFFF;
    const C_HR       = 0xFF5500;   // battito
    const C_RED_B    = 0xAA0000;   // punto rosso
    const C_RED_C    = 0xFF5555;

    // --- Geometria ----------------------------------------------------------
    const LOCO_X = 0;   const LOCO_Y = 58;
    const HH_X = 148;   const HH_Y = 62;    // ore
    const MM_X = 148;   const MM_Y = 126;   // minuti
    const BRASS_STEP = 38;                  // distanza tra le due cifre
    const DOT_X = 231;  const DOT_Y = 116;  // punto rosso e ghiera
    const HUD_Y = 7;
    const GREN_X = 114;                     // granata delle notifiche
    const DATE_Y = 220;
    const CURTAIN_W = 60;
    const N_TIES = 12;

    // --- Tempi, in millisecondi ---------------------------------------------
    const FRAME_MS = 50;      // un fotogramma ogni 50 ms = 20 al secondo (minimo Garmin)
    const TIE_MS   = 600;     // una traversina (e un sobbalzo) ogni 600 ms
    const FADE_MS  = 100;     // durata di ogni gradino dell'accensione

    // --- Giorno, tramonto, notte --------------------------------------------
    const SUN_DAY = 6.0;      // sopra: giorno
    const SUN_NIGHT = -6.0;   // sotto: notte; in mezzo: tramonto o alba
    const DEFAULT_LAT = 41.90d;   // Roma, finché l'orologio non conosce una posizione
    const DEFAULT_LON = 12.50d;

    const DAYS   = ["DOM", "LUN", "MAR", "MER", "GIO", "VEN", "SAB"];
    const MONTHS = ["GEN", "FEB", "MAR", "APR", "MAG", "GIU",
                    "LUG", "AGO", "SET", "OTT", "NOV", "DIC"];

    var _bg; var _loco; var _ring; var _grenade; var _curtain;
    var _fade = [null, null, null];
    var _brass = new [10];
    var _bigLine; var _bigFill;

    var _awake = true;
    var _fast = false;           // true mentre gira il timer rapido
    var _timer = null;
    var _now = 0;
    var _lastSec = -1;
    var _secStartMs = 0;
    var _fadeOn = false;         // accensione dal nero in corso
    var _fadeStart = 0;
    var _phase = -1;             // 0 giorno, 1 tramonto o alba, 2 notte
    var _lastMin = -1;
    var _lat; var _lon;

    function initialize() {
        WatchFace.initialize();
        var saved = Application.Storage.getValue("loc");
        if (saved != null) {
            _lat = saved[0]; _lon = saved[1];
        } else {
            _lat = DEFAULT_LAT; _lon = DEFAULT_LON;
        }
    }

    function onLayout(dc as Dc) as Void {
        updatePhase();
        _ring = WatchUi.loadResource(Rez.Drawables.Ring);
        _grenade = WatchUi.loadResource(Rez.Drawables.Grenade);
        _curtain = WatchUi.loadResource(Rez.Drawables.Curtain);
        _fade[0] = WatchUi.loadResource(Rez.Drawables.Fade1);
        _fade[1] = WatchUi.loadResource(Rez.Drawables.Fade2);
        _fade[2] = WatchUi.loadResource(Rez.Drawables.Fade3);
        var ids = [Rez.Drawables.Brass0, Rez.Drawables.Brass1, Rez.Drawables.Brass2,
                   Rez.Drawables.Brass3, Rez.Drawables.Brass4, Rez.Drawables.Brass5,
                   Rez.Drawables.Brass6, Rez.Drawables.Brass7, Rez.Drawables.Brass8,
                   Rez.Drawables.Brass9];
        for (var i = 0; i < 10; i += 1) {
            _brass[i] = WatchUi.loadResource(ids[i]);
        }
        _bigLine = WatchUi.loadResource(Rez.Fonts.BigLine);
        _bigFill = WatchUi.loadResource(Rez.Fonts.BigFill);
    }

    // ------------------------------------------------------------------------

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(false);
        }
        var t = System.getClockTime();
        _now = System.getTimer();
        if (t.min != _lastMin) {
            _lastMin = t.min;
            updatePhase();
        }
        if (t.sec != _lastSec) {
            _lastSec = t.sec;
            _secStartMs = _now;
        }

        // --- ritmo del binario: fase della traversina e sobbalzo, insieme ---
        var ph = 0.25;
        if (_awake) {
            if (_fast) {
                var m = ((_now % TIE_MS) + TIE_MS) % TIE_MS;
                ph = m / TIE_MS.toFloat();
            } else {
                // a un fotogramma al secondo: mezza traversina e un sobbalzo per volta
                ph = (t.sec % 2 == 0) ? 0.25 : 0.75;
            }
        }
        var bob = ph < 0.5 ? 1 : 0;         // su mentre la traversina passa sotto il carrello
        var tiePhase = 1.0 - ph;            // le traversine scorrono verso sinistra

        // --- scena ---
        dc.drawBitmap(0, 0, _bg);
        drawTrackBack(dc, tiePhase);
        dc.drawBitmap(LOCO_X, LOCO_Y - bob, _loco);
        drawNearRail(dc);
        for (var y = 0; y < 240; y += 8) {
            dc.drawBitmap(0, y, _curtain);
        }

        // --- HUD su una riga: batteria, granata con le notifiche, battito ---
        var batt = System.getSystemStats().battery.toNumber();
        if (batt > 100) { batt = 100; }
        if (batt < 0) { batt = 0; }
        drawArcade(dc, "B." + batt.format("%03d") + "%", 6, HUD_Y, C_WHITE);

        var notif = System.getDeviceSettings().notificationCount;
        if (notif > 99) { notif = 99; }
        dc.drawBitmap(GREN_X, HUD_Y, _grenade);
        drawArcade(dc, notif.format("%02d"), GREN_X + 13, HUD_Y, C_WHITE);

        var hr = getHeartRate();
        drawArcade(dc, "{" + (hr != null ? (hr as Number).format("%03d") : "---"), 170, HUD_Y, C_HR);

        // --- ore e minuti a mostrina, punto rosso nella ghiera ---
        var hour = t.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        drawBrass(dc, hour, HH_X, HH_Y);
        dc.drawBitmap(DOT_X - 9, DOT_Y - 9, _ring);
        var dotOn = true;
        if (_awake) {
            dotOn = _fast ? (_now - _secStartMs) < 500 : t.sec % 2 == 0;
        }
        if (dotOn) {
            dc.setColor(C_RED_B, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(DOT_X, DOT_Y, 3);
            dc.setColor(C_RED_C, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(DOT_X - 1, DOT_Y - 1, 1);
        }
        drawBrass(dc, t.min, MM_X, MM_Y);

        // --- data ---
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dateStr = DAYS[(info.day_of_week as Number) - 1] + " "
                    + (info.day as Number).format("%02d") + " "
                    + MONTHS[(info.month as Number) - 1];
        drawArcade(dc, dateStr, (240 - dateStr.length() * 16) / 2, DATE_Y, C_WHITE);

        // --- accensione dal nero: 4 gradini ---
        if (_awake && _fast && _fadeOn) {
            var step = (_now - _fadeStart) / FADE_MS;
            if (step <= 0) {
                dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
                dc.clear();
            } else if (step <= 3) {
                var tile = _fade[step - 1];
                for (var yy = 0; yy < 240; yy += 32) {
                    for (var xx = 0; xx < 240; xx += 32) {
                        dc.drawBitmap(xx, yy, tile);
                    }
                }
            } else {
                _fadeOn = false;
            }
        }
    }

    // ------------------------------------------------------------------------
    // Giorno, tramonto, notte

    // Sceglie l'ambientazione e, se cambia, carica sfondo e locomotiva giusti
    // dopo aver liberato i precedenti.
    function updatePhase() as Void {
        updateLocation();
        var alt = sunAltitude(_lat, _lon);
        var ph = alt >= SUN_DAY ? 0 : (alt >= SUN_NIGHT ? 1 : 2);
        if (ph == _phase && _bg != null) {
            return;
        }
        _phase = ph;
        _bg = null;
        _loco = null;
        if (ph == 0) {
            _bg = WatchUi.loadResource(Rez.Drawables.Background);
            _loco = WatchUi.loadResource(Rez.Drawables.Loco);
        } else if (ph == 1) {
            _bg = WatchUi.loadResource(Rez.Drawables.BackgroundDusk);
            _loco = WatchUi.loadResource(Rez.Drawables.LocoDusk);
        } else {
            _bg = WatchUi.loadResource(Rez.Drawables.BackgroundNight);
            _loco = WatchUi.loadResource(Rez.Drawables.LocoNight);
        }
    }

    // Altezza del Sole in gradi (formula approssimata, errore sotto il mezzo grado).
    function sunAltitude(lat, lon) {
        var rad = 0.017453292519943295d;
        var d = (Time.now().value().toDouble() - 946728000.0d) / 86400.0d;   // giorni dal J2000
        var g = (357.529d + 0.98560028d * d) * rad;
        var q = 280.459d + 0.98564736d * d;
        var l = (q + 1.915d * Math.sin(g) + 0.020d * Math.sin(2 * g)) * rad;
        var e = (23.439d - 0.00000036d * d) * rad;
        var ra = Math.atan2(Math.cos(e) * Math.sin(l), Math.cos(l));
        var dec = Math.asin(Math.sin(e) * Math.sin(l));
        var gmst = 280.46061837d + 360.98564736629d * d;
        var ha = (gmst + lon) * rad - ra;
        var la = lat * rad;
        var s = Math.sin(la) * Math.sin(dec) + Math.cos(la) * Math.cos(dec) * Math.cos(ha);
        return Math.asin(s) / rad;
    }

    // Ultima posizione nota all'orologio: dal meteo o da un'attività con GPS.
    function updateLocation() as Void {
        // Prima il meteo, che il telefono aggiorna spesso con la posizione attuale;
        // poi l'ultima attività con GPS, che può essere vecchia.
        var loc = null;
        if (Toybox has :Weather) {
            var cond = Weather.getCurrentConditions();
            if (cond != null) {
                var wl = cond.observationLocationPosition;
                if (wl != null) { loc = wl.toDegrees(); }
            }
        }
        if (loc == null) {
            var info = Activity.getActivityInfo();
            if (info != null) {
                var cl = info.currentLocation;
                if (cl != null) { loc = cl.toDegrees(); }
            }
        }
        if (loc != null && loc[0] != null && loc[0].abs() <= 90 && loc[1].abs() <= 180
                && !(loc[0] == 0 && loc[1] == 0)) {
            if (loc[0] != _lat || loc[1] != _lon) {
                _lat = loc[0].toDouble(); _lon = loc[1].toDouble();
                Application.Storage.setValue("loc", [_lat, _lon]);
            }
        }
    }

    // ------------------------------------------------------------------------
    // Binario in prospettiva (misure prese dalla foto di riferimento)

    function yNear(x as Float) as Float {
        return 192.8 + 0.115 * (x - 133.0);   // sotto le ruote che vediamo
    }

    function yFar(x as Float) as Float {
        return 187.4 + 0.080 * (x - 133.0);   // dietro la cassa, spunta davanti al muso
    }

    // Posizione della traversina u: più fitte a sinistra, più larghe a destra.
    function tieX(u as Float) as Float {
        if (u <= 0.0) {
            return -20.0;
        }
        return 262.0 * Math.pow(u / N_TIES, 1.35) - 14.0;
    }

    // Sporgenze delle traversine e rotaia lontana: dietro la locomotiva.
    function drawTrackBack(dc as Dc, phase as Float) as Void {
        for (var n = -1; n <= N_TIES; n += 1) {
            var x = tieX(n + phase);
            if (x < -8.0 || x > 248.0) {
                continue;
            }
            var sc = 0.6 + 0.6 * (x > 0.0 ? x : 0.0) / 240.0;
            var len = 6.0 * sc + 2.0;
            var th = 3.0 * sc + 1.0;
            // sporgenza sotto la rotaia vicina, verso chi guarda
            var y0 = yNear(x) + 2.0;
            dc.setColor(C_TIE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x, y0], [x + th, y0], [x + th + len * 0.5, y0 + len], [x + len * 0.5, y0 + len]]);
            dc.setColor(C_TIE_SIDE, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(x + len * 0.5, y0 + len, x + th + len * 0.5, y0 + len);
            // sporgenza sopra la rotaia lontana
            var y1 = yFar(x) - 1.0;
            dc.setColor(C_TIE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x, y1], [x + th * 0.8, y1], [x + th * 0.8 - 2.0, y1 - 3.0 * sc], [x - 2.0, y1 - 3.0 * sc]]);
        }
        dc.setColor(C_RAIL, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, yFar(0.0), 239, yFar(239.0));
        dc.setColor(C_RAIL_D, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, yFar(0.0) + 1, 239, yFar(239.0) + 1);
    }

    // Rotaia vicina: dopo la locomotiva, lungo il bordo inferiore delle ruote.
    function drawNearRail(dc as Dc) as Void {
        dc.setColor(C_RAIL, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, yNear(0.0), 239, yNear(239.0));
        dc.setColor(C_RAIL_D, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, yNear(0.0) + 1, 239, yNear(239.0) + 1);
    }

    // ------------------------------------------------------------------------
    // HUD, mostrine e testi

    // Testo arcade: contorno nero (spostato di un pixel) e riempimento colorato.
    function drawArcade(dc as Dc, s as String, x as Number, y as Number, color as Number) as Void {
        var just = Graphics.TEXT_JUSTIFY_LEFT;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - 1, y - 1, _bigLine, s, just);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _bigFill, s, just);
    }

    // Due cifre a mostrina di ottone (immagini con spessore e riflessi).
    function drawBrass(dc as Dc, value as Number, x as Number, y as Number) as Void {
        dc.drawBitmap(x - 1, y - 1, _brass[value / 10]);
        dc.drawBitmap(x + BRASS_STEP - 1, y - 1, _brass[value % 10]);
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

    function onExitSleep() as Void {
        _awake = true;
        _fadeStart = System.getTimer();
        _fadeOn = true;
        startTimer();
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _awake = false;
        _fadeOn = false;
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
