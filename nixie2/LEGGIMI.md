# Nixie 2: quadrante per Garmin Venu Sq

Quattro tubi nixie su fondo nero, per ore e minuti. Ogni tubo ha il contorno chiaro, il peduncolo in cima, la griglia del catodo appena accennata dietro la cifra e lo zoccolo con i piedini. Tra il secondo e il terzo zoccolo c'è un punto al neon rosso che lampeggia ogni secondo.

A destra ci sono quattro righe:

1. **data**: `GI 29.10`;
2. **notifiche**: un triangolo di pericolo e due cifre;
3. **battito**: cuore, punto e tre cifre; mostra `---` se il valore non è disponibile;
4. **batteria**: fulmine dell'alta tensione e tre cifre, per esempio `078`.

L'ora segue l'impostazione 12/24 ore dell'orologio.

È un progetto separato da Nixie, con un identificativo diverso: sull'orologio puoi tenerli installati tutti e due.

## Animazioni

- **Risveglio**: i catodi scorrono come una slot machine e i tubi si fermano uno alla volta, da sinistra a destra. Anche le cifre a destra girano e si fermano riga per riga.
- **Cambio di cifra**: la cifra vecchia si spegne e la nuova si accende in dissolvenza.
- **Guizzo**: a ogni risveglio, dopo la slot machine e in un momento a caso, una cifra (a volte due) accende per un istante il catodo sbagliato, mentre quella giusta traspare appena.
- **Aggiornamento rapido**: nei circa 10 secondi dopo il risveglio il quadrante si aggiorna 20 volte al secondo. Dopo torna al ritmo normale: il punto lampeggia un secondo sì e uno no e le cifre cambiano senza dissolvenza né guizzi.
- **Basso consumo**: a polso abbassato il punto resta acceso fisso e le animazioni sono sospese.

## Compilazione e installazione

Si fa come per gli altri quadranti. Apri la cartella `nixie2` in VS Code, provala nel simulatore con `venusq`, poi esegui **Monkey C: Build for Device** e copia il file `.prg` nella cartella `GARMIN/APPS` dell'orologio. Dagli un nome diverso da quello di Nixie, per esempio `nixie2.prg`, così non sovrascrivi l'altro.

Nel simulatore, il menu *Settings → Low Power Mode* attiva e disattiva il basso consumo. All'uscita dal basso consumo vedi la slot machine e, qualche secondo dopo, il guizzo.

## Personalizzare

Tutto si trova in `source/Nixie2View.mc`:

- **Colori**: `C_GLASS` per il contorno dei tubi, `C_GRID` per la griglia, `C_HALO`, `C_BODY` e `C_CORE` per le cifre, `C_RED_...` per il punto.
- **Tubi**: la forma è in `drawTube`; la griglia è il primo blocco, con il passo `y += 3` e `xx += 3`.
- **Tempi**: `FRAME_MS`, `STEP_MS`, `FADE_MS`, `CYCLE_MS`, `GLITCH_MS`; i guizzi si decidono in `scheduleGlitches`.

Non c'è un'immagine di sfondo: tubi, griglia e zoccoli vengono disegnati una sola volta, all'avvio, in un'immagine in memoria a 4 grigi. I caratteri sono in `resources/fonts` e derivano da osifont (vedi `CREDITI.md`); ogni carattere è diviso in strati con la stessa geometria, quindi vanno sostituiti tutti insieme.
