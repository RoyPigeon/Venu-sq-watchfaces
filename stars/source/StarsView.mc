// Stars: il cielo visibile in questo momento sopra chi indossa l'orologio.
// Il cielo si ricalcola una volta al minuto; ogni aggiornamento ridisegna
// la scena già calcolata. Al risveglio le stelle scintillano per due secondi.
import Toybox.Activity;
import Toybox.ActivityMonitor;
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

class StarsView extends WatchUi.WatchFace {

    // --- colori (palette a 64 colori del Venu Sq) ---
    const C_BLACK = 0x000000;
    const C_SKY = 0x000055;
    const C_LINE = 0x0055AA;
    const C_LABEL = 0x55AAFF;
    const C_DIM = 0xAAAAAA;
    const C_WHITE = 0xFFFFFF;
    const C_LED = 0xFFAA55;        // ora e colonna di sinistra
    const C_LED_DIM = 0xFFAA00;    // data
    const C_LED_OFF = 0x550000;    // segmenti spenti
    const C_HEART = 0xFF5555;
    const C_BOLT = 0xFFFF55;
    const C_MOON_LIT = 0xFFFFAA;
    const C_MOON_DARK = 0x555555;
    const STAR_COLORS = [0xAAAAFF, 0xFFFFFF, 0xFFFFAA, 0xFFAA55];
    const PLANET_NAMES = ["Mercurio", "Venere", "Marte", "Giove", "Saturno"];
    const PLANET_COLORS = [0xAAAAAA, 0xFFFFAA, 0xFF5500, 0xFFFFFF, 0xFFAA55];

    // --- parametri ---
    const MAX_STARS = 50;          // stelle mostrate al massimo
    const MAX_NAMES = 5;           // nomi di costellazione al massimo
    const MOON_R = 6;              // raggio della Luna in pixel
    const TWINKLE_FRAMES = 30;     // durata dello scintillio, in fotogrammi
    const FRAME_MS = 70;           // durata di un fotogramma
    const DEFAULT_LAT = 41.90d;    // Roma, finché l'orologio non conosce una posizione
    const DEFAULT_LON = 12.50d;

    // catalogo: [ra*100, dec*100, mag*100, colore] per stella, in ordine di luminosità
    var mCat;
    var mSegs;                     // [stella1, stella2, costellazione] per segmento
    var mNames;                    // nomi italiani delle costellazioni
    var mNStars;

    var fBig; var fBigO; var fSmall; var fSmallO; var fLabel; var fPlanet; var fCard;

    // scena calcolata
    var sN = 0;
    var sX; var sY; var sCol; var sSize;
    var lN = 0;
    var lPts;                      // x1, y1, x2, y2 per linea
    var pN = 0;
    var pX; var pY; var pCol;
    var moonOn = false;
    var moonX = 0; var moonY = 0; var moonK = 0.0d; var moonUx = 1.0d; var moonUy = 0.0d;
    var tN = 0;
    var tStr; var tX; var tY; var tCol; var tFont;
    var boxes; var bN = 0;         // riquadri occupati, per non sovrapporre le scritte

    var mLat; var mLon;
    var mSceneMinute = -1;
    var mAwake = true;
    var mTimer = null;
    var mTwinkle = 0;

    function initialize() {
        WatchFace.initialize();
        var sky = WatchUi.loadResource(Rez.JsonData.Sky);
        mCat = sky["s"];
        mSegs = sky["l"];
        mNames = sky["n"];
        mNStars = mCat.size() / 4;
        sX = new [MAX_STARS]; sY = new [MAX_STARS]; sCol = new [MAX_STARS]; sSize = new [MAX_STARS];
        lPts = new [4 * (mSegs.size() / 3)];
        pX = new [5]; pY = new [5]; pCol = new [5];
        tStr = new [10]; tX = new [10]; tY = new [10]; tCol = new [10]; tFont = new [10];
        boxes = new [4 * 32];
        var saved = Application.Storage.getValue("loc");
        if (saved != null) {
            mLat = saved[0]; mLon = saved[1];
        } else {
            mLat = DEFAULT_LAT; mLon = DEFAULT_LON;
        }
    }

    function onLayout(dc) {
        fBig = WatchUi.loadResource(Rez.Fonts.SegBig);
        fBigO = WatchUi.loadResource(Rez.Fonts.SegBigO);
        fSmall = WatchUi.loadResource(Rez.Fonts.SegSmall);
        fSmallO = WatchUi.loadResource(Rez.Fonts.SegSmallO);
        fLabel = WatchUi.loadResource(Rez.Fonts.Label);
        fPlanet = WatchUi.loadResource(Rez.Fonts.Planet);
        fCard = WatchUi.loadResource(Rez.Fonts.Cardinal);
    }

    function onShow() {
        startTwinkle();
    }

    function onHide() {
        stopTimer();
    }

    function onExitSleep() {
        mAwake = true;
        startTwinkle();
    }

    function onEnterSleep() {
        mAwake = false;
        stopTimer();
        mTwinkle = 0;
        WatchUi.requestUpdate();
    }

    // --- scintillio al risveglio ---
    function startTwinkle() {
        mTwinkle = TWINKLE_FRAMES;
        stopTimer();
        mTimer = new Timer.Timer();
        mTimer.start(method(:onTick), FRAME_MS, true);
    }

    function stopTimer() {
        if (mTimer != null) {
            mTimer.stop();
            mTimer = null;
        }
    }

    function onTick() as Void {
        if (mTwinkle > 0) {
            mTwinkle -= 1;
        }
        if (mTwinkle == 0) {
            stopTimer();
        }
        WatchUi.requestUpdate();
    }

    // --- posizione: l'ultima nota all'orologio (meteo o attività) ---
    function updateLocation() {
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
            if (loc[0] != mLat || loc[1] != mLon) {
                mLat = loc[0].toDouble(); mLon = loc[1].toDouble();
                Application.Storage.setValue("loc", [mLat, mLon]);
            }
        }
    }

    // --- scritte senza sovrapposizioni ---
    function isFree(x0, y0, x1, y1) {
        if (x0 < 2 || x1 > 238 || y0 < 2 || y1 > 206) { return false; }
        if (x0 < 62 && y1 > 50 && y0 < 156) { return false; }     // colonna di sinistra
        for (var i = 0; i < bN; i++) {
            var k = 4 * i;
            if (!(x1 < boxes[k] || x0 > boxes[k + 2] || y1 < boxes[k + 1] || y0 > boxes[k + 3])) {
                return false;
            }
        }
        return true;
    }

    function takeBox(x0, y0, x1, y1) {
        if (bN < 32) {
            var k = 4 * bN;
            boxes[k] = x0; boxes[k + 1] = y0; boxes[k + 2] = x1; boxes[k + 3] = y1;
            bN += 1;
        }
    }

    // Prova le posizioni in ordine e tiene la prima libera.
    function placeLabel(dc, s, x, y, col, font, tries) {
        if (tN >= 10) { return; }
        var w = dc.getTextWidthInPixels(s, font);
        var h = dc.getFontHeight(font);
        for (var i = 0; i < tries.size(); i += 2) {
            var cx = x + tries[i];
            var cy = y + tries[i + 1];
            var x0 = cx - w / 2 - 1; var y0 = cy - h / 2 - 1;
            var x1 = cx + w / 2 + 1; var y1 = cy + h / 2 + 1;
            if (isFree(x0, y0, x1, y1)) {
                takeBox(x0, y0, x1, y1);
                tStr[tN] = s; tX[tN] = cx; tY[tN] = cy; tCol[tN] = col; tFont[tN] = font;
                tN += 1;
                return;
            }
        }
    }

    // --- calcolo del cielo (una volta al minuto) ---
    function buildScene(dc, unixSecs) {
        updateLocation();
        var d = Sky.daysJ2000(unixSecs);
        var lst = Sky.lst(d, mLon);
        sN = 0; lN = 0; pN = 0; tN = 0; bN = 0; moonOn = false;
        var i; var j; var k; var c; var e; var n; var aa; var p; var rd;

        // le stelle più luminose che cadono sullo schermo (il catalogo è già in ordine)
        var shown = new [mNStars];
        for (i = 0; i < mNStars && sN < MAX_STARS; i++) {
            k = 4 * i;
            aa = Sky.altaz(mCat[k] / 100.0d, mCat[k + 1] / 100.0d, lst, mLat);
            if (aa[0] <= 0) { continue; }
            p = Sky.proj(aa[0], aa[1]);
            if (p[0] < 0 || p[0] >= 240 || p[1] < 0 || p[1] >= 240) { continue; }
            sX[sN] = (p[0] + 0.5).toNumber(); sY[sN] = (p[1] + 0.5).toNumber();
            sCol[sN] = STAR_COLORS[mCat[k + 3]];
            var mag = mCat[k + 2];
            sSize[sN] = mag < 100 ? 2 : (mag < 200 ? 1 : 0);
            shown[i] = sN;
            sN += 1;
        }

        // linee delle costellazioni, solo tra stelle mostrate; intanto raccolgo i dati per i nomi
        var nC = mNames.size();
        var cnt = new [nC]; var sumX = new [nC]; var minY = new [nC]; var maxY = new [nC];
        for (c = 0; c < nC; c++) { cnt[c] = 0; sumX[c] = 0; minY[c] = 999; maxY[c] = -999; }
        var seen = {};
        for (j = 0; j < mSegs.size(); j += 3) {
            var a = shown[mSegs[j]];
            var b = shown[mSegs[j + 1]];
            if (a == null || b == null) { continue; }
            var q = 4 * lN;
            lPts[q] = sX[a]; lPts[q + 1] = sY[a]; lPts[q + 2] = sX[b]; lPts[q + 3] = sY[b];
            lN += 1;
            var cid = mSegs[j + 2];
            var ends = [a, b];
            for (e = 0; e < 2; e++) {
                var s = ends[e];
                var key = cid * 100 + s;
                if (seen.hasKey(key)) { continue; }
                seen.put(key, true);
                cnt[cid] += 1; sumX[cid] += sX[s];
                if (sY[s] < minY[cid]) { minY[cid] = sY[s]; }
                if (sY[s] > maxY[cid]) { maxY[cid] = sY[s]; }
            }
        }

        // pianeti
        for (i = 0; i < 5; i++) {
            rd = Sky.planet(i, d);
            aa = Sky.altaz(rd[0], rd[1], lst, mLat);
            if (aa[0] <= 0) { continue; }
            p = Sky.proj(aa[0], aa[1]);
            if (p[0] < 0 || p[0] >= 240 || p[1] < 0 || p[1] >= 240) { continue; }
            pX[pN] = (p[0] + 0.5).toNumber(); pY[pN] = (p[1] + 0.5).toNumber(); pCol[pN] = i;
            takeBox(pX[pN] - 3, pY[pN] - 3, pX[pN] + 3, pY[pN] + 3);
            pN += 1;
        }

        // Luna, con la parte illuminata rivolta verso il Sole
        var mo = Sky.moon(d);
        var ma = Sky.altaz(mo[0], mo[1], lst, mLat);
        if (ma[0] > 0) {
            p = Sky.proj(ma[0], ma[1]);
            if (p[0] >= 0 && p[0] < 240 && p[1] >= 0 && p[1] < 240) {
                moonOn = true;
                moonX = (p[0] + 0.5).toNumber(); moonY = (p[1] + 0.5).toNumber(); moonK = mo[2];
                var su = Sky.sun(d);
                var sa = Sky.altaz(su[0], su[1], lst, mLat);
                var sp = Sky.proj(sa[0] < -60 ? -60.0d : sa[0], sa[1]);
                var ux = sp[0] - p[0]; var uy = sp[1] - p[1];
                var len = Math.sqrt(ux * ux + uy * uy);
                if (len > 0.001) { moonUx = ux / len; moonUy = uy / len; } else { moonUx = 1.0d; moonUy = 0.0d; }
                takeBox(moonX - 8, moonY - 8, moonX + 8, moonY + 8);
            }
        }

        // nomi: prima i pianeti, poi le costellazioni con più stelle mostrate
        for (i = 0; i < pN; i++) {
            placeLabel(dc, PLANET_NAMES[pCol[i]], pX[i], pY[i], PLANET_COLORS[pCol[i]], fPlanet,
                       [0, -9, 0, 10, 22, 0, -22, 0, 14, -9, -14, 9]);
        }
        for (n = 0; n < MAX_NAMES; n++) {
            var best = -1;
            for (c = 0; c < nC; c++) {
                if (cnt[c] > 0 && (best < 0 || cnt[c] > cnt[best])) { best = c; }
            }
            if (best < 0) { break; }
            var x = sumX[best] / cnt[best];
            var y = maxY[best] + 8;
            placeLabel(dc, mNames[best], x, y, C_LABEL, fLabel,
                       [0, 0, 0, -(maxY[best] - minY[best]) - 16, 0, 8, 0, -8, 20, 0, -20, 0]);
            cnt[best] = 0;
        }
    }

    // --- disegno ---
    function onUpdate(dc) {
        if (dc has :setAntiAlias) { dc.setAntiAlias(false); }
        var now = Time.now().value();
        var minute = now / 60;
        if (minute != mSceneMinute) {
            buildScene(dc, now);
            mSceneMinute = minute;
        }

        dc.setColor(C_SKY, C_SKY);
        dc.clear();
        var i;

        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        for (i = 0; i < lN; i++) {
            var q = 4 * i;
            dc.drawLine(lPts[q], lPts[q + 1], lPts[q + 2], lPts[q + 3]);
        }

        // stelle, dalle più deboli alle più luminose; al risveglio alcune scintillano
        for (i = sN - 1; i >= 0; i--) {
            var size = sSize[i];
            var col = sCol[i];
            if (mTwinkle > 0) {
                var r = Math.rand() % 100;
                if (r < 18) { size += 1; col = C_WHITE; }
                else if (r < 28) { continue; }
            }
            drawStar(dc, sX[i], sY[i], size, col);
        }

        for (i = 0; i < pN; i++) {
            dc.setColor(C_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(pX[i], pY[i], 3);
            dc.setColor(PLANET_COLORS[pCol[i]], Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(pX[i], pY[i], 2);
        }
        if (moonOn) { drawMoon(dc); }

        for (i = 0; i < tN; i++) {
            outlinedText(dc, tX[i], tY[i], tFont[i], tStr[i], tCol[i], C_SKY, 1);
        }

        // punti cardinali sul bordo dello schermo
        outlinedText(dc, 120, 8, fCard, "N", C_DIM, C_BLACK, 2);
        outlinedText(dc, 8, 120, fCard, "E", C_DIM, C_BLACK, 2);
        outlinedText(dc, 120, 192, fCard, "S", C_DIM, C_BLACK, 2);
        outlinedText(dc, 232, 120, fCard, "O", C_DIM, C_BLACK, 2);

        drawStatus(dc);
        drawClock(dc);
    }

    function drawStar(dc, x, y, size, col) {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        if (size >= 2) {
            dc.fillCircle(x, y, 2);
            dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawPoint(x - 3, y); dc.drawPoint(x + 3, y); dc.drawPoint(x, y - 3); dc.drawPoint(x, y + 3);
            if (size >= 3) {
                dc.drawPoint(x - 4, y); dc.drawPoint(x + 4, y); dc.drawPoint(x, y - 4); dc.drawPoint(x, y + 4);
            }
        } else if (size == 1) {
            dc.fillCircle(x, y, 1);
        } else {
            dc.fillRectangle(x, y, 2, 2);
        }
    }

    // Luna pixel per pixel: è illuminata la parte oltre il terminatore, dal lato del Sole.
    function drawMoon(dc) {
        var r = MOON_R;
        var t = 1.0d - 2.0d * moonK;
        for (var j = -r; j <= r; j++) {
            for (var i = -r; i <= r; i++) {
                if (i * i + j * j > r * r + r / 2) { continue; }
                var u = i * moonUx + j * moonUy;
                var v = -i * moonUy + j * moonUx;
                var e2 = r * r - v * v;
                var edge = e2 > 0 ? Math.sqrt(e2) : 0.0d;
                dc.setColor(u > t * edge ? C_MOON_LIT : C_MOON_DARK, Graphics.COLOR_TRANSPARENT);
                dc.drawPoint(moonX + i, moonY + j);
            }
        }
    }

    // Testo centrato con un bordo di spessore 1 o 2 pixel.
    function outlinedText(dc, x, y, font, s, col, edge, w) {
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(edge, Graphics.COLOR_TRANSPARENT);
        for (var dy = -w; dy <= w; dy++) {
            for (var dx = -w; dx <= w; dx++) {
                if ((dx == 0 && dy == 0) || (w == 2 && dx * dx + dy * dy > 5)) { continue; }
                dc.drawText(x + dx, y + dy, font, s, just);
            }
        }
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, s, just);
    }

    // Cifre a 7 segmenti: i caratteri hanno un pixel di margine, quindi si disegnano a (x-1, y-1).
    function seg(dc, x, y, s, big, col) {
        dc.setColor(C_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - 1, y - 1, big ? fBigO : fSmallO, s, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - 1, y - 1, big ? fBig : fSmall, s, Graphics.TEXT_JUSTIFY_LEFT);
    }

    function segOff(dc, x, y, s, big) {
        dc.setColor(C_LED_OFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - 1, y - 1, big ? fBig : fSmall, s, Graphics.TEXT_JUSTIFY_LEFT);
    }

    function eights(s) {
        var n = s.length();
        if (s.find("%") != null) { n -= 1; }
        var r = "";
        for (var i = 0; i < n; i++) { r += "8"; }
        return r;
    }

    // Colonna di sinistra: notifiche, battito, batteria.
    function drawStatus(dc) {
        var notif = System.getDeviceSettings().notificationCount.format("%d");
        var hr = heartRate();
        var hrs = hr == null ? "--" : hr.format("%d");
        var batt = System.getSystemStats().battery.toNumber().format("%d") + "%";
        var vals = [notif, hrs, batt];
        var ys = [57, 95, 132];
        for (var i = 0; i < 3; i++) {
            segOff(dc, 23, ys[i], eights(vals[i]), false);
            seg(dc, 23, ys[i], vals[i], false, C_LED);
        }
        // busta
        dc.setColor(C_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(6, 62, 13, 9);
        dc.drawLine(6, 62, 12, 67); dc.drawLine(12, 67, 18, 62);
        // cuore
        dc.setColor(C_HEART, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(9, 103, 3); dc.fillCircle(14, 103, 3);
        dc.fillPolygon([[6, 104], [17, 104], [11, 110]]);
        // fulmine
        dc.setColor(C_BOLT, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[13, 135], [8, 142], [12, 142], [10, 147], [17, 139], [13, 139], [15, 135]]);
    }

    function heartRate() {
        var info = Activity.getActivityInfo();
        if (info != null) {
            var chr = info.currentHeartRate;
            if (chr != null) { return chr; }
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            var it = ActivityMonitor.getHeartRateHistory(1, true);
            var smp = it.next();
            if (smp != null) {
                var v = smp.heartRate;
                if (v != null && v != ActivityMonitor.INVALID_HR_SAMPLE) { return v; }
            }
        }
        return null;
    }

    // In basso: ora e data sulla stessa riga. A polso abbassato i secondi restano spenti.
    function drawClock(dc) {
        var ct = System.getClockTime();
        var g = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var t = ct.hour.format("%02d") + ":" + ct.min.format("%02d") + ":";
        if (mAwake) { t += ct.sec.format("%02d"); }
        var dstr = (g.day as Number).format("%02d") + "-" + (g.month as Number).format("%02d") + "-" + ((g.year as Number) % 100).format("%02d");
        segOff(dc, 6, 212, "88:88:88", true);
        segOff(dc, 125, 212, "88-88-88", true);
        seg(dc, 6, 212, t, true, C_LED);
        seg(dc, 125, 212, dstr, true, C_LED_DIM);
    }
}
