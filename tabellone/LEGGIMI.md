# Tabellone: quadrante a palette per Garmin Venu Sq

Orologio a palette in stile cartellone di stazione, con quattro righe:

1. data (`VEN 23 OTT`)
2. ora, minuti e secondi in formato 24 ore
3. batteria e notifiche
4. battito cardiaco (`♥ 72 BPM` su sette palette: cuore, tre cifre, BPM); mostra `---` se il valore non è disponibile

## Animazioni

- **Scatto**: quando cambia una paletta di ore, minuti, data o stato, per un secondo la vedi a metà ribaltamento. La metà superiore è già nuova, quella inferiore è ancora vecchia e la paletta sta cadendo. I secondi cambiano ogni secondo e quindi non si ribaltano.
- **Risveglio**: quando lo schermo si riaccende, le palette girano su caratteri casuali per circa due secondi. Poi si assestano una alla volta sul messaggio giusto.
- **Basso consumo**: a polso abbassato le palette dei secondi restano vuote e le animazioni sono sospese, perché l'orologio aggiorna lo schermo solo una volta al minuto.

## Compilazione e installazione

Si fa come per Binario:

1. In VS Code, con l'estensione Monkey C, apri la cartella `tabellone`.
2. Per provarlo, scegli *Esegui → Esegui senza debug* e seleziona `venusq`.
3. Per installarlo, esegui **Monkey C: Build for Device** e copia `tabellone.prg` nella cartella `GARMIN/APPS` dell'orologio.

Nel simulatore, il menu *Settings → Low Power Mode* attiva e disattiva il basso consumo. All'uscita dal basso consumo vedi lo scramble del risveglio.

## Personalizzare

Tutto si trova in `source/TabelloneView.mc`:

- **Colori**: le costanti `C_...` all'inizio del file.
- **Durata dello scramble**: `SCRAMBLE_FRAMES`, in secondi.
- **Dimensioni e posizioni delle palette**: `BIG_W`, `BIG_H`, `SM_W`, `SM_H`, `Y_DATE`, `Y_TIME`, `Y_STAT` e `Y_HR`.
- **Caratteri**: sono in `resources/fonts` e derivano da osifont (vedi `CREDITI.md`).
