# Nixie: quadrante per Garmin Venu Sq

Quattro grandi cifre luminose in stile nixie per ore e minuti, ognuna nella sua finestrella nera incassata in una piastra di metallo spazzolato, come gli indicatori di un pannello di macchina. Tra le ore e i minuti c'è un punto al neon rosso che lampeggia ogni secondo.

A destra ci sono tre finestre:

1. **data**: `GI 29.10`;
2. **notifiche**: un triangolo di pericolo e due cifre;
3. **battito**: cuore, punto e tre cifre; mostra `---` se il valore non è disponibile.

L'ora segue l'impostazione 12/24 ore dell'orologio.

## Animazioni

- **Risveglio**: le cifre scorrono in sequenza come una slot machine, poi si fermano una alla volta da sinistra a destra. Anche le cifre delle finestre girano e si fermano riga per riga. Gli orologi nixie veri fanno qualcosa di simile per mantenere sani i catodi.
- **Cambio di cifra**: la cifra vecchia si spegne e la nuova si accende in dissolvenza.
- **Guizzo**: a ogni risveglio, dopo la slot machine e in un momento a caso, una cifra (a volte due) accende per un istante il catodo sbagliato, mentre quella giusta traspare appena. Poi torna normale.
- **Aggiornamento rapido**: nei circa 10 secondi dopo il risveglio il quadrante si aggiorna 10 volte al secondo. Dopo torna al ritmo normale: il punto lampeggia un secondo sì e uno no e le cifre cambiano senza dissolvenza né guizzi.
- **Basso consumo**: a polso abbassato il punto resta acceso fisso e le animazioni sono sospese.

## Compilazione e installazione

Si fa come per Binario e Tabellone. Apri la cartella `nixie` in VS Code, provala nel simulatore con `venusq`, poi esegui **Monkey C: Build for Device** e copia `nixie.prg` nella cartella `GARMIN/APPS` dell'orologio.

Nel simulatore, il menu *Settings → Low Power Mode* attiva e disattiva il basso consumo. All'uscita dal basso consumo vedi la slot machine.

## Personalizzare

Tutto si trova in `source/NixieView.mc`:

- **Colori del bagliore**: `C_HALO`, `C_BODY` e `C_CORE` per le cifre, `C_RED_...` per il punto.
- **Tempi**: `FRAME_MS`, `FADE_MS`, `CYCLE_MS`, `GLITCH_MS`. Quando e quanti guizzi avvengono si decide in `scheduleGlitches`. L'ordine con cui si fermano le cifre è in `settleTime`.

Lo sfondo è l'immagine `resources/drawables/background.png`, con soli quattro grigi per occupare poca memoria. I caratteri delle cifre e delle finestre sono in `resources/fonts` e derivano da osifont (vedi `CREDITI.md`). Ogni carattere è diviso in strati (alone, corpo, nucleo) con la stessa geometria: per questo vanno sempre sostituiti tutti insieme.
