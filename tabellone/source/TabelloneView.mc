import Toybox.ActivityMonitor;
import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Quadrante "Tabellone": orologio a palette in stile cartellone di stazione.
//
//   riga 1  data           VEN 23 OTT
//   riga 2  ora            17 : 12 : 45
//   riga 3  stato          BAT 78% ✉ 3
//   riga 4  battito        ♥ 72BPM
//
// Animazioni (il quadrante si aggiorna al massimo una volta al secondo):
// - quando una paletta cambia (ore, minuti, data, stato) per un secondo la si
//   vede a metà ribaltamento: metà superiore nuova, metà inferiore vecchia e
//   la paletta che cade;
// - al risveglio dello schermo le palette girano su caratteri casuali per un
//   paio di secondi e si assestano una alla volta sul messaggio giusto.
class TabelloneView extends WatchUi.WatchFace {

    // --- Tavolozza (valori "sicuri" per display a 64 colori) ---------------
    const C_HOUSING = 0x000000;   // cassa del tabellone (si vede nella fessura)
    const C_FLAP    = 0x000000;   // palette
    const C_FRAME   = 0x555555;   // contorno delle palette
    const C_TEXT    = 0xFFFFAA;   // caratteri, giallo paglierino
    const C_FALL    = 0x000000;   // paletta che cade (vista di scorcio)
    const C_EDGE    = 0xAAAAAA;   // bordo della paletta che cade
    const C_HINGE   = 0x555555;   // perni laterali
    const C_WARN    = 0xFF5500;   // batteria scarica

    // --- Geometria ----------------------------------------------------------
    const BIG_W = 33;   const BIG_H = 60;    // palette dell'ora
    const SM_W  = 19;   const SM_H  = 27;    // palette di data e stato
    const GAP   = 2;                          // spazio tra palette vicine
    const COLON = 12;                         // spazio per i due punti
    const Y_DATE = 30;  const Y_TIME = 70;  const Y_STAT = 143;  const Y_HR = 180;

    // Primo indice di ogni riga nell'array dei ritardi dello scramble
    const D_DATE = 0;   const D_STAT = 12;  const D_HR = 24;  const D_TIME = 36;
    const D_SIZE = 42;

    // Numero di fotogrammi casuali al risveglio (1 fotogramma = 1 secondo).
    const SCRAMBLE_FRAMES = 2;

    const DAYS   = ["DOM", "LUN", "MAR", "MER", "GIO", "VEN", "SAB"];
    const MONTHS = ["GEN", "FEB", "MAR", "APR", "MAG", "GIU",
                    "LUG", "AGO", "SET", "OTT", "NOV", "DIC"];
    const DIGITS    = "0123456789";
    const SMALL_SET = "ABCDEFGHIKLMNOPRSTUVWXYZ0123456789";
    const ENVELOPE  = "@";   // segnaposto: la paletta disegna una busta
    const HEART     = "&";   // segnaposto: la paletta disegna un cuore

    var _bigFont;
    var _smallFont;
    var _w = 240;
    var _timeX = [0, 0, 0, 0, 0, 0];

    var _awake = true;
    var _wakeFrame = 0;                // 0 = nessuno scramble in corso
    var _delay = [];                   // fotogrammi casuali per ogni paletta

    var _prevDate = null;
    var _prevTime = null;
    var _prevStat = null;
    var _prevHr = null;

    function initialize() {
        WatchFace.initialize();
        startScramble();   // anche alla prima comparsa del quadrante
    }

    function onLayout(dc as Dc) as Void {
        _w = dc.getWidth();
        _bigFont = WatchUi.loadResource(Rez.Fonts.FlapBig);
        _smallFont = WatchUi.loadResource(Rez.Fonts.FlapSmall);

        // ore e minuti e secondi: tre coppie separate dai due punti
        var total = 6 * BIG_W + 3 * GAP + 2 * COLON;
        var x = (_w - total) / 2;
        for (var i = 0; i < 6; i += 1) {
            _timeX[i] = x;
            x += BIG_W;
            if (i == 1 || i == 3) {
                x += COLON;
            } else {
                x += GAP;
            }
        }
    }

    // ------------------------------------------------------------------------

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        var t = System.getClockTime();
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);

        // --- testi finali delle tre righe ---
        var dateStr = DAYS[(info.day_of_week as Number) - 1] + " "
                    + (info.day as Number).format("%02d") + " "
                    + MONTHS[(info.month as Number) - 1];

        var secStr = _awake ? t.sec.format("%02d") : "  ";
        var timeStr = t.hour.format("%02d") + t.min.format("%02d") + secStr;

        var batt = System.getSystemStats().battery.toNumber();
        if (batt > 100) { batt = 100; }
        var notif = System.getDeviceSettings().notificationCount;
        if (notif > 99) { notif = 99; }
        var statStr = "BAT" + batt.format("%3d") + "% " + ENVELOPE + notif.format("%2d");

        var hr = getHeartRate();
        var hrStr = HEART + (hr != null ? (hr as Number).format("%3d") : "---") + "BPM";

        var date = split(dateStr);
        var time = split(timeStr);
        var stat = split(statStr);
        var hrRow = split(hrStr);

        // --- sfondo ---
        dc.setColor(C_HOUSING, C_HOUSING);
        dc.clear();

        var flips = _awake;            // niente ribaltamenti a basso consumo
        var scramble = _awake && _wakeFrame > 0;

        // riga 1: data
        drawSmallRow(dc, date, _prevDate, Y_DATE, D_DATE, flips, scramble, null);

        // riga 2: ora (i secondi cambiano sempre, quindi non si ribaltano)
        for (var i = 0; i < 6; i += 1) {
            var top = time[i];
            var bot = time[i];
            var falling = false;
            if (scramble && _delay[D_TIME + i] >= _wakeFrame) {
                top = randomChar(DIGITS);
                bot = randomChar(DIGITS);
                falling = true;
            } else if (flips && i < 4 && _prevTime != null && !time[i].equals(_prevTime[i])) {
                bot = _prevTime[i];
                falling = true;
            }
            drawFlap(dc, _timeX[i], Y_TIME, BIG_W, BIG_H, _bigFont, top, bot, falling, C_TEXT);
        }
        drawColon(dc, _timeX[1] + BIG_W + COLON / 2);
        drawColon(dc, _timeX[3] + BIG_W + COLON / 2);

        // riga 3: stato (batteria in arancio se sotto il 20%)
        drawSmallRow(dc, stat, _prevStat, Y_STAT, D_STAT, flips, scramble,
                     batt < 20 ? C_WARN : C_TEXT);

        // riga 4: battito cardiaco
        drawSmallRow(dc, hrRow, _prevHr, Y_HR, D_HR, flips, scramble, null);

        // --- memoria per il prossimo fotogramma ---
        _prevDate = date;
        _prevTime = time;
        _prevStat = stat;
        _prevHr = hrRow;

        if (_wakeFrame > 0) {
            _wakeFrame += 1;
            if (_wakeFrame > SCRAMBLE_FRAMES) {
                _wakeFrame = 0;
            }
        }
    }

    // ------------------------------------------------------------------------
    // Righe e palette

    function drawSmallRow(dc as Dc, chars as Array, prev, y as Number, delayBase as Number,
                          flips as Boolean, scramble as Boolean, battColor) as Void {
        var n = chars.size();
        var x = (_w - (n * SM_W + (n - 1) * GAP)) / 2;
        var samePrev = prev != null && (prev as Array).size() == n;
        for (var i = 0; i < n; i += 1) {
            var top = chars[i] as String;
            var bot = top;
            var falling = false;
            if (scramble && _delay[delayBase + i] >= _wakeFrame) {
                top = randomChar(SMALL_SET);
                bot = randomChar(SMALL_SET);
                falling = true;
            } else if (flips && samePrev && !top.equals((prev as Array)[i])) {
                bot = (prev as Array)[i] as String;
                falling = true;
            }
            // nella riga di stato le cifre della batteria possono essere arancio
            var color = C_TEXT;
            if (battColor != null && i >= 3 && i <= 6) {
                color = battColor as Number;
            }
            drawFlap(dc, x, y, SM_W, SM_H, _smallFont, top, bot, falling, color);
            x += SM_W + GAP;
        }
    }

    // Una paletta: metà superiore con "top", metà inferiore con "bot".
    // Se falling, disegna anche la paletta che sta cadendo davanti a quella inferiore.
    function drawFlap(dc as Dc, x as Number, y as Number, w as Number, h as Number,
                      font, top as String, bot as String, falling as Boolean,
                      color as Number) as Void {
        var mid = y + h / 2;

        dc.setColor(C_FLAP, C_FLAP);
        dc.fillRoundedRectangle(x, y, w, h, 3);
        dc.setColor(C_FRAME, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(x, y, w, h, 3);

        // metà superiore
        dc.setClip(x, y, w, mid - y);
        drawGlyph(dc, x, y, w, h, font, top, color);
        // metà inferiore
        dc.setClip(x, mid, w, y + h - mid);
        drawGlyph(dc, x, y, w, h, font, bot, color);
        dc.clearClip();

        if (falling) {
            // paletta in caduta vista di scorcio: si allarga verso chi guarda
            var drop = h * 3 / 10;
            var pts = [[x, mid], [x + w, mid], [x + w + 2, mid + drop], [x - 2, mid + drop]];
            dc.setColor(C_FALL, C_FALL);
            dc.fillPolygon(pts);
            dc.setColor(C_EDGE, C_EDGE);
            dc.drawLine(x, mid, x - 2, mid + drop);
            dc.drawLine(x + w, mid, x + w + 2, mid + drop);
            dc.drawLine(x - 2, mid + drop, x + w + 2, mid + drop);
        }

        // fessura tra le due metà e perni laterali
        dc.setColor(C_FRAME, C_FRAME);
        dc.fillRectangle(x, mid - 1, w, 1);
        dc.setColor(C_HOUSING, C_HOUSING);
        dc.fillRectangle(x, mid, w, 1);
        dc.setColor(C_HINGE, C_HINGE);
        dc.fillRectangle(x - 1, mid - 2, 2, 4);
        dc.fillRectangle(x + w - 1, mid - 2, 2, 4);
    }

    function drawGlyph(dc as Dc, x as Number, y as Number, w as Number, h as Number,
                       font, ch as String, color as Number) as Void {
        if (ch.equals(" ")) {
            return;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (ch.equals(ENVELOPE)) {
            // busta disegnata
            var ew = w - 4;
            var eh = ew * 3 / 4;
            var ex = x + 2;
            var ey = y + (h - eh) / 2;
            dc.setPenWidth(2);
            dc.drawRectangle(ex, ey, ew, eh);
            dc.drawLine(ex, ey, ex + ew / 2, ey + eh / 2 + 1);
            dc.drawLine(ex + ew - 1, ey, ex + ew / 2, ey + eh / 2 + 1);
            dc.setPenWidth(1);
            return;
        }
        if (ch.equals(HEART)) {
            // cuore disegnato: due cerchi e un triangolo
            var r = (w - 6) / 4;
            var hx = x + w / 2;
            var hy = y + h / 2 - r / 2;
            dc.fillCircle(hx - r, hy, r);
            dc.fillCircle(hx + r, hy, r);
            dc.fillPolygon([[hx - 2 * r, hy + 1], [hx + 2 * r, hy + 1], [hx, hy + 3 * r]]);
            return;
        }
        dc.drawText(x + w / 2, y + h / 2, font, ch,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawColon(dc as Dc, cx as Number) as Void {
        dc.setColor(C_TEXT, C_TEXT);
        var cy = Y_TIME + BIG_H / 2;
        dc.fillRectangle(cx - 1, cy - 8, 3, 3);
        dc.fillRectangle(cx - 1, cy + 5, 3, 3);
    }

    // ------------------------------------------------------------------------
    // Utilità

    function split(s as String) as Array<String> {
        var out = new [s.length()];
        for (var i = 0; i < s.length(); i += 1) {
            out[i] = s.substring(i, i + 1);
        }
        return out as Array<String>;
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

    function randomChar(set as String) as String {
        var i = Math.rand() % set.length();
        return set.substring(i, i + 1) as String;
    }

    // ------------------------------------------------------------------------
    // Risveglio e basso consumo

    function onExitSleep() as Void {
        _awake = true;
        startScramble();
        WatchUi.requestUpdate();
    }

    function startScramble() as Void {
        // ogni paletta resta "impazzita" per 1 o 2 fotogrammi, a caso,
        // così il messaggio si assesta in modo irregolare come nella realtà
        _delay = new [D_SIZE];
        for (var i = 0; i < D_SIZE; i += 1) {
            _delay[i] = 1 + Math.rand() % SCRAMBLE_FRAMES;
        }
        _wakeFrame = 1;
    }

    function onEnterSleep() as Void {
        _awake = false;
        _wakeFrame = 0;
        WatchUi.requestUpdate();
    }
}
