# Terminale: quadrante per Garmin Venu Sq

Lo schermo di un vecchio computer a 8 bit: fondo blu pieno, cornice e testo lilla chiaro, carattere 8×8 disegnato da zero.

1. **data**: `LUN 02 NOV`;
2. **ora**: `10:31:45`, più alta delle altre righe, con il cursore che lampeggia sull'ultima cifra dei secondi;
3. **batteria e notifiche**: `B.078% ✉ 03`;
4. **battito**: `♥ 072BPM`; mostra `---` se il valore non è disponibile.

Tutti i numeri hanno gli zeri di riempimento: `B.005%`, `✉ 00`, `♥ 068BPM`. L'ora segue l'impostazione 12/24 ore dell'orologio.

## Animazioni

- **Risveglio**: lo schermo si svuota e il cursore lampeggia un attimo in alto a sinistra. Poi i dati vengono "battuti" un carattere alla volta, riga dopo riga, con il cursore pieno che precede ogni carattere e qualche piccola esitazione, come chi scrive a mano.
- **Cursore**: a schermo completo, l'ultima cifra dei secondi lampeggia in negativo, accesa nella prima metà di ogni secondo.
- **Aggiornamento rapido**: nei circa 10 secondi dopo il risveglio il quadrante si aggiorna 20 volte al secondo. Dopo torna al ritmo normale e il cursore lampeggia un secondo sì e uno no.
- **Basso consumo**: a polso abbassato restano ore e minuti, con il cursore fermo subito dopo, come un terminale in attesa.

## Compilazione e installazione

Si fa come per gli altri quadranti. Apri la cartella `terminale` in VS Code, provala nel simulatore con `venusq`, poi esegui **Monkey C: Build for Device** e copia `terminale.prg` nella cartella `GARMIN/APPS` dell'orologio.

Nel simulatore, il menu *Settings → Low Power Mode* attiva e disattiva il basso consumo. All'uscita dal basso consumo vedi la battitura.

## Personalizzare

Tutto si trova in `source/TerminaleView.mc`:

- **Colori**: `C_BORDER`, `C_BG` e `C_FG`.
- **Battitura**: `PRE_MS` (attesa iniziale), `KEY_MS` (tempo tra un tasto e l'altro), `SLOW_MS` (esitazioni).
- **Posizioni**: `BORDER`, `X0` e `ROW_Y`.

I caratteri sono in `resources/fonts`: ogni carattere occupa una casella fissa, 16×16 pixel nelle righe piccole e 24×32 nell'ora. Nel carattere piccolo `{` è il cuore e `}` la busta.
