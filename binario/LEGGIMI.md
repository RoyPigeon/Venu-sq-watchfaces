# Binario: quadrante per Garmin Venu Sq

Quadrante analogico quadrato con movimento "stop-to-go". La lancetta dei secondi fa il giro in 58,5 secondi e si ferma sulle 12. Allo scoccare del minuto la lancetta dei minuti scatta e i secondi ripartono.

A destra trovi la batteria (sopra), la data (al centro) e le notifiche (sotto).

## Cosa serve

1. **Visual Studio Code**: https://code.visualstudio.com
2. **Connect IQ SDK Manager**: https://developer.garmin.com/connect-iq/sdk/
   Aprilo, accedi con il tuo account Garmin, scarica l'SDK più recente e, nella scheda *Devices*, i dispositivi **Venu Sq** (e **Venu Sq Music**, se è il tuo modello).
3. **Estensione "Monkey C"** di Garmin in VS Code (cercala nel pannello Estensioni).

## Primo avvio

1. In VS Code, premi `Ctrl+Shift+P` (`Cmd+Shift+P` su Mac) ed esegui **Monkey C: Verify Installation**.
2. Esegui **Monkey C: Generate a Developer Key**. Basta farlo una volta e salva bene la chiave.
3. Apri la cartella `binario` con *File → Apri cartella*.

## Provarlo nel simulatore

Apri `source/BinarioView.mc`, poi scegli *Esegui → Esegui senza debug* e seleziona **venusq**.

Nel simulatore, il menu *Settings → Low Power Mode* mostra il quadrante a riposo, cioè senza lancetta dei secondi.

## Installarlo sull'orologio

1. Esegui **Monkey C: Build for Device**, scegli `venusq` (o `venusqm` per la versione Music) e una cartella di destinazione. Otterrai un file `binario.prg`.
2. Collega l'orologio al computer via USB.
   - Su **Windows** compare come unità.
   - Su **Mac** serve un programma MTP, come OpenMTP o Android File Transfer.
3. Copia `binario.prg` nella cartella `GARMIN/APPS` dell'orologio.
4. Scollega l'orologio. Poi tieni premuto lo schermo, vai su *Quadrante* e scegli **Binario**.

## Personalizzare

Tutto si trova in `source/BinarioView.mc`:

- **Colori**: le costanti `C_...` all'inizio del file.
- **Velocità del giro dei secondi**: `SWEEP_SECONDS`. Con 58,5 la lancetta resta sulle 12 per circa 1,5 secondi.
- **Lancette**: le forme sono gli elenchi di punti `HOUR_...`, `MIN_...` e `SEC_...` all'inizio del file.
- **Giorni della settimana**: l'array `DAYS`.

## Limiti dei quadranti Garmin

- Nei circa 10 secondi dopo il risveglio il quadrante si aggiorna 10 volte al secondo (costante `FRAME_MS`) e la lancetta dei secondi si muove in modo fluido. Dopo, l'orologio torna al suo ritmo normale e la lancetta avanza a scatti di un secondo.
- A polso abbassato l'orologio va in basso consumo e aggiorna lo schermo una volta al minuto. In quel caso la lancetta dei secondi si nasconde e torna quando alzi il polso.
