// Stars: calcoli astronomici.
// - tempo siderale, coordinate alt/az e proiezione stereografica dello zenit;
// - pianeti con gli elementi orbitali approssimati del JPL (1800-2050);
// - Luna con il metodo a bassa precisione di Paul Schlyter.
// Tutte le coordinate sono riferite all'equinozio J2000, come il catalogo.
// Le quantità legate al tempo sono in doppia precisione (Double, suffisso d).
import Toybox.Lang;
import Toybox.Math;

module Sky {

    const RAD = 0.017453292519943295d;
    const DEG = 57.29577951308232d;
    const EPS = 0.40909280422232897d;      // obliquità dell'eclittica J2000, in radianti

    // Centro e raggio del cerchio del cielo: il cerchio è più grande dello schermo.
    const CX = 120;
    const CY = 120;
    const R = 172.0d;

    // a, e, I, L, longitudine del perielio, longitudine del nodo, poi le variazioni per secolo
    const EL_MERCURIO = [0.38709927d, 0.20563593d, 7.00497902d, 252.25032350d, 77.45779628d, 48.33076593d,
                         0.00000037d, 0.00001906d, -0.00594749d, 149472.67411175d, 0.16047689d, -0.12534081d];
    const EL_VENERE   = [0.72333566d, 0.00677672d, 3.39467605d, 181.97909950d, 131.60246718d, 76.67984255d,
                         0.00000390d, -0.00004107d, -0.00078890d, 58517.81538729d, 0.00268329d, -0.27769418d];
    const EL_TERRA    = [1.00000261d, 0.01671123d, -0.00001531d, 100.46457166d, 102.93768193d, 0.0d,
                         0.00000562d, -0.00004392d, -0.01294668d, 35999.37244981d, 0.32327364d, 0.0d];
    const EL_MARTE    = [1.52371034d, 0.09339410d, 1.84969142d, -4.55343205d, -23.94362959d, 49.55953891d,
                         0.00001847d, 0.00007882d, -0.00813131d, 19140.30268499d, 0.44441088d, -0.29257343d];
    const EL_GIOVE    = [5.20288700d, 0.04838624d, 1.30439695d, 34.39644051d, 14.72847983d, 100.47390909d,
                         -0.00011607d, -0.00013253d, -0.00183714d, 3034.74612775d, 0.21252668d, 0.20469106d];
    const EL_SATURNO  = [9.53667594d, 0.05386179d, 2.48599187d, 49.95424423d, 92.59887831d, 113.66242448d,
                         -0.00125060d, -0.00050991d, 0.00193609d, 1222.49362201d, -0.41897216d, -0.28867794d];

    // Riporta un angolo in gradi nell'intervallo 0..360.
    function norm360(x) {
        var n = Math.floor(x / 360.0d);
        return x - n * 360.0d;
    }

    // Giorni dal J2000 (2000-01-01 12:00 UTC) a partire dai secondi Unix.
    function daysJ2000(unixSecs) {
        return (unixSecs.toDouble() - 946728000.0d) / 86400.0d;
    }

    // Tempo siderale locale in gradi.
    function lst(d, lon) {
        return norm360(280.46061837d + 360.98564736629d * d + lon);
    }

    // Altezza e azimut (gradi, azimut da nord verso est).
    function altaz(ra, dec, lstDeg, lat) {
        var ha = norm360(lstDeg - ra) * RAD;
        var de = dec * RAD;
        var la = lat * RAD;
        var sd = Math.sin(de); var cd = Math.cos(de);
        var sl = Math.sin(la); var cl = Math.cos(la);
        var ch = Math.cos(ha);
        var s = sd * sl + cd * cl * ch;
        if (s > 1.0d) { s = 1.0d; }
        if (s < -1.0d) { s = -1.0d; }
        var alt = Math.asin(s);
        var az = Math.atan2(-Math.sin(ha) * cd, cl * sd - sl * cd * ch);
        return [alt * DEG, norm360(az * DEG)];
    }

    // Proiezione stereografica: zenit al centro, nord in alto, est a sinistra.
    function proj(alt, az) {
        var r = R * Math.tan((90.0d - alt) * RAD / 2.0d);
        var a = az * RAD;
        return [CX - r * Math.sin(a), CY - r * Math.cos(a)];
    }

    // Posizione eliocentrica eclittica di un pianeta.
    function helio(p, d) {
        var t = d / 36525.0d;
        var a = p[0] + p[6] * t;
        var e = p[1] + p[7] * t;
        var inc = (p[2] + p[8] * t) * RAD;
        var l = p[3] + p[9] * t;
        var wbar = p[4] + p[10] * t;
        var node = p[5] + p[11] * t;
        var m = norm360(l - wbar) * RAD;
        var w = (wbar - node) * RAD;
        node = node * RAD;
        var ea = m + e * Math.sin(m);
        for (var k = 0; k < 6; k++) {
            ea = ea - (ea - e * Math.sin(ea) - m) / (1.0d - e * Math.cos(ea));
        }
        var xp = a * (Math.cos(ea) - e);
        var yp = a * Math.sqrt(1.0d - e * e) * Math.sin(ea);
        var cw = Math.cos(w); var sw = Math.sin(w);
        var cn = Math.cos(node); var sn = Math.sin(node);
        var ci = Math.cos(inc); var si = Math.sin(inc);
        return [(cw * cn - sw * sn * ci) * xp + (-sw * cn - cw * sn * ci) * yp,
                (cw * sn + sw * cn * ci) * xp + (-sw * sn + cw * cn * ci) * yp,
                (sw * si) * xp + (cw * si) * yp];
    }

    // Da eclittica (x, y, z) ad ascensione retta e declinazione in gradi.
    function eclToRaDec(x, y, z) {
        var ye = y * Math.cos(EPS) - z * Math.sin(EPS);
        var ze = y * Math.sin(EPS) + z * Math.cos(EPS);
        return [norm360(Math.atan2(ye, x) * DEG), Math.atan2(ze, Math.sqrt(x * x + ye * ye)) * DEG];
    }

    // Ascensione retta e declinazione geocentriche di un pianeta (0..4: Mercurio..Saturno).
    function planet(i, d) {
        var els = [EL_MERCURIO, EL_VENERE, EL_MARTE, EL_GIOVE, EL_SATURNO];
        var p = helio(els[i], d);
        var t = helio(EL_TERRA, d);
        return eclToRaDec(p[0] - t[0], p[1] - t[1], p[2] - t[2]);
    }

    // Sole: [ra, dec, longitudine eclittica].
    function sun(d) {
        var t = helio(EL_TERRA, d);
        var rd = eclToRaDec(-t[0], -t[1], -t[2]);
        return [rd[0], rd[1], norm360(Math.atan2(-t[1], -t[0]) * DEG)];
    }

    // Luna: [ra, dec, frazione illuminata 0..1].
    function moon(d0) {
        var d = d0 + 1.5d;                       // il metodo conta i giorni dal 1999-12-31 0h
        var n = (125.1228d - 0.0529538083d * d) * RAD;
        var inc = 5.1454d * RAD;
        var w = (318.0634d + 0.1643573223d * d) * RAD;
        var a = 60.2666d;
        var e = 0.054900d;
        var m = norm360(115.3654d + 13.0649929509d * d) * RAD;
        var ea = m + e * Math.sin(m) * (1.0d + e * Math.cos(m));
        for (var k = 0; k < 4; k++) {
            ea = ea - (ea - e * Math.sin(ea) - m) / (1.0d - e * Math.cos(ea));
        }
        var xv = a * (Math.cos(ea) - e);
        var yv = a * Math.sqrt(1.0d - e * e) * Math.sin(ea);
        var v = Math.atan2(yv, xv);
        var r = Math.sqrt(xv * xv + yv * yv);
        var xh = r * (Math.cos(n) * Math.cos(v + w) - Math.sin(n) * Math.sin(v + w) * Math.cos(inc));
        var yh = r * (Math.sin(n) * Math.cos(v + w) + Math.cos(n) * Math.sin(v + w) * Math.cos(inc));
        var zh = r * (Math.sin(v + w) * Math.sin(inc));
        var lon = Math.atan2(yh, xh);
        var lat = Math.atan2(zh, Math.sqrt(xh * xh + yh * yh));
        // perturbazioni principali
        var ms = norm360(356.0470d + 0.9856002585d * d) * RAD;
        var ls = ms + (282.9404d + 0.0000470935d * d) * RAD;
        var lm = n + w + m;
        var dd = lm - ls;
        var f = lm - n;
        lon = lon + RAD * (-1.274d * Math.sin(m - 2 * dd) + 0.658d * Math.sin(2 * dd) - 0.186d * Math.sin(ms)
                - 0.059d * Math.sin(2 * m - 2 * dd) - 0.057d * Math.sin(m - 2 * dd + ms) + 0.053d * Math.sin(m + 2 * dd)
                + 0.046d * Math.sin(2 * dd - ms) + 0.041d * Math.sin(m - ms) - 0.035d * Math.sin(dd)
                - 0.031d * Math.sin(m + ms) - 0.015d * Math.sin(2 * f - 2 * dd) + 0.011d * Math.sin(m - 4 * dd));
        lat = lat + RAD * (-0.173d * Math.sin(f - 2 * dd) - 0.055d * Math.sin(m - f - 2 * dd)
                - 0.046d * Math.sin(m + f - 2 * dd) + 0.033d * Math.sin(f + 2 * dd) + 0.017d * Math.sin(2 * m + f));
        // equinozio della data -> J2000
        lon = lon - (1.396971d * d0 / 36525.0d) * RAD;
        var rd = eclToRaDec(Math.cos(lat) * Math.cos(lon), Math.cos(lat) * Math.sin(lon), Math.sin(lat));
        var elong = norm360(lon * DEG - sun(d0)[2]);
        return [rd[0], rd[1], (1.0d - Math.cos(elong * RAD)) / 2.0d];
    }
}
