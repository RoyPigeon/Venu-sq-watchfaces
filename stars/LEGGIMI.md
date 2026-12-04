# Stars: quadrante per Garmin Venu Sq

Il quadrante mostra il cielo che hai sopra la testa in questo momento, in proiezione stereografica. Lo zenit è al centro, il nord in alto e l'est a sinistra, come nelle carte del cielo. Il cerchio dell'orizzonte è più grande dello schermo, quindi tutto lo schermo è cielo.

- **Stelle:** le 50 più luminose che cadono sullo schermo, colorate secondo la temperatura.
- **Costellazioni:** le linee collegano solo le stelle mostrate. Compaiono in italiano i nomi delle cinque costellazioni con più stelle visibili.
- **Pianeti e Luna:** Mercurio, Venere, Marte, Giove e Saturno sono segnati con il loro nome quando sono sopra l'orizzonte. La Luna è disegnata con la sua fase reale, con la parte illuminata rivolta verso il Sole.
- **Punti cardinali:** N, E, S e O stanno sul bordo dello schermo.
- **Colonna di sinistra:** notifiche, battito cardiaco e batteria, con cifre LED color ambra.
- **In basso:** ora, minuti e secondi, poi la data in formato `03-12-26`. Le cifre sono LED a 7 segmenti, con i segmenti spenti appena visibili dietro.

## Posizione

Un quadrante non può accendere il GPS. Stars usa quindi l'ultima posizione nota all'orologio, presa dall'ultima attività con GPS o, se c'è, dalla posizione del meteo. La posizione resta salvata. Finché l'orologio non ne conosce una, il cielo è quello di Roma. Se ti sposti molto, basta avviare e chiudere un'attività con GPS.

## Animazioni e consumi

- **Risveglio:** quando alzi il polso, le stelle scintillano per circa due secondi.
- **Ricalcolo:** il cielo si ricalcola una volta al minuto. Gli altri aggiornamenti ridisegnano soltanto la scena già pronta.
- **Basso consumo:** a polso abbassato l'orologio aggiorna lo schermo una volta al minuto. I secondi restano spenti e si vedono solo i segmenti scuri.

## Compilazione e installazione

1. In VS Code, con l'estensione Monkey C, apri la cartella `stars`.
2. Per provarlo, scegli *Esegui → Esegui senza debug* e seleziona `venusq`.
3. Per installarlo, esegui **Monkey C: Build for Device** e copia `stars.prg` nella cartella `GARMIN/APPS` dell'orologio.

Nel simulatore puoi impostare la posizione da *Simulation → Set Position*, poi avviare un'attività per renderla "ultima posizione nota". Il menu *Settings → Low Power Mode* attiva e disattiva il basso consumo. All'uscita dal basso consumo vedi lo scintillio.

## Personalizzare

- **Colori e parametri:** sono in `source/StarsView.mc`. Le costanti `C_...` sono i colori. Ci sono poi `MAX_STARS`, `MAX_NAMES`, `TWINKLE_FRAMES`, `FRAME_MS` e la posizione di partenza `DEFAULT_LAT`/`DEFAULT_LON`.
- **Calcoli astronomici:** sono in `source/Sky.mc`.
- **Rigenerare catalogo e caratteri:** gli script sono in `tools/`.
  - `build_data.py` legge i dati di d3-celestial e scrive `sky.json` (stelle fino a magnitudine 3,3).
  - `build_fonts.py` disegna le cifre a 7 segmenti e le scritte.

## Condividere su GitHub

Il file `.gitignore` esclude già `bin/`, i `.prg` e le chiavi da sviluppatore (`.der`, `.pem`). I crediti per i dati e i caratteri sono in `CREDITI.md`.
