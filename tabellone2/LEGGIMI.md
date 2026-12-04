# Tabellone 2: quadrante per Garmin Venu Sq

Un pannello LED a matrice di punti, verde chiaro su nero, con la stessa disposizione del Tabellone:

1. data (`LUN 02 NOV`);
2. ora, minuti e secondi in formato 24 ore, a punti grandi;
3. batteria e notifiche (`BAT 78% ✉ 3`); sotto il 20% le cifre della batteria diventano ambra;
4. battito cardiaco (`♥ 72BPM`); mostra `---` se il valore non è disponibile.

Ogni carattere è una matrice di 5×7 punti, disegnata da zero. I punti spenti restano appena visibili in verde scuro, così si intuisce la griglia del pannello. I due punti tra ore, minuti e secondi lampeggiano.

Questa versione sostituisce il primo Tabellone 2 (stesso identificativo): installandola, prende il suo posto sull'orologio.

## Animazioni

- **Cambio di carattere**: i punti del carattere vecchio si spengono e quelli del nuovo si accendono in ordine casuale, in `FLIP_MS` millisecondi.
- **Risveglio**: tutta la matrice si accende punto per punto a caso, poi si spengono i punti in più e restano i caratteri.
- **Aggiornamento rapido**: nei circa 10 secondi dopo il risveglio il quadrante si aggiorna 20 volte al secondo. Dopo torna al ritmo normale e i caratteri cambiano di colpo.
- **Basso consumo**: a polso abbassato i secondi spariscono e le animazioni sono sospese.

## Compilazione e installazione

Si fa come per gli altri quadranti. Apri la cartella `tabellone2` in VS Code, provala nel simulatore con `venusq`, poi esegui **Monkey C: Build for Device** e copia il file `.prg` nella cartella `GARMIN/APPS` dell'orologio, al posto del vecchio `tabellone2.prg`.

## Personalizzare

Tutto si trova in `source/Tabellone2View.mc`:

- **Colori**: `C_ON` (punti accesi) e `C_WARN` (batteria scarica). Il verde dei punti spenti è nell'immagine `resources/drawables/panel.png`.
- **Tempi**: `FRAME_MS`, `FLIP_MS`, `WAKE_STEP_MS`.
- **Posizioni**: `CELL_X` e `CELL_Y`. Corrispondono ai punti spenti disegnati nello sfondo, quindi vanno cambiati insieme all'immagine.

Il disegno dei caratteri compare in due posti, perché vengono usati in due modi: nel carattere a punti di `resources/fonts` (`dotbig` e `dotsmall`), per i caratteri fermi, e nella tabella `GLYPHS` del codice, per le transizioni punto per punto. Se cambi una lettera, va cambiata in entrambi.
