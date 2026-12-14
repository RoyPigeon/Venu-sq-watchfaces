# Locomotiva: quadrante per Garmin Venu Sq

Una diesel americana con il muso a bulldog, in livrea mimetica con le strisce gialle, avanza nel deserto in stile sala giochi.

- **In alto**, su una riga a dimensione doppia: batteria (`B.078%`), una granata con il numero di notifiche (`03`, oppure `00`) e battito (`♥072`, oppure `---` se non disponibile).
- **A destra**: ore e minuti come mostrine di ottone in rilievo. In basso a destra delle ore c'è il punto rosso dei secondi, nella sua ghiera.
- **In basso**: il binario in prospettiva e la data (`LUN 02 NOV`).
- **A sinistra**: tutta la scena emerge dal buio attraverso un sipario retinato.

L'ora segue l'impostazione 12/24 ore dell'orologio.

## Giorno, tramonto, notte

![Le tre ambientazioni](ambientazioni.png)

L'ambientazione segue il Sole vero del posto in cui ti trovi:

- **Giorno**: con il Sole più alto di 6° sull'orizzonte.
- **Tramonto e alba**: con il Sole tra +6° e -6°, cioè per poco più di un'ora intorno al tramonto e all'alba. Il cielo è viola e arancio, il sole tocca l'orizzonte e la locomotiva prende una luce calda.
- **Notte**: con il Sole sotto i -6°. Ci sono le stelle e la Luna, la cabina è illuminata e il faro è acceso, con il suo cono di luce sul binario.

Il quadrante non può accendere il GPS, quindi usa la posizione del meteo, che il telefono aggiorna di continuo mentre è collegato. Se il meteo non c'è, usa l'ultima attività con GPS. Finché non conosce nessuna posizione, usa Roma. Il controllo avviene una volta al minuto e in memoria resta solo l'ambientazione del momento, quindi i consumi non cambiano.

## Animazioni

- **Binario e sobbalzo**: le sporgenze delle traversine scorrono verso sinistra. A ogni traversina che passa sotto il carrello la locomotiva si alza di un pixel e ricade, una volta ogni 600 ms (`TIE_MS`).
- **Punto rosso**: lampeggia mezzo secondo acceso e mezzo spento.
- **Accensione**: al risveglio lo schermo si accende dal nero in quattro gradini da un decimo di secondo (`FADE_MS`), come un vecchio cabinato.
- **Aggiornamento rapido**: nei circa 10 secondi dopo il risveglio il quadrante si aggiorna 20 volte al secondo. Dopo torna al ritmo normale: locomotiva e binario avanzano insieme di un passo al secondo.
- **Basso consumo**: a polso abbassato la scena è ferma e il punto resta acceso.

## Compilazione e installazione

Si fa come per gli altri quadranti. Apri la cartella `locomotiva` in VS Code, provala nel simulatore con `venusq`, poi esegui **Monkey C: Build for Device** e copia `locomotiva.prg` nella cartella `GARMIN/APPS` dell'orologio.

Le immagini occupano circa 55 KB di memoria. Se il simulatore segnala memoria insufficiente, dimmelo: si può alleggerire lo sfondo disegnando il cielo con il codice.

## Personalizzare

Tutto si trova in `source/LocomotivaView.mc`:

- **Posizioni**: `HH_X`, `HH_Y`, `MM_X`, `MM_Y`, `DOT_X`, `DOT_Y`, `LOCO_Y`, `DATE_Y`.
- **Tempi**: `FRAME_MS`, `TIE_MS`, `FADE_MS`.
- **Ambientazioni**: `SUN_DAY` e `SUN_NIGHT` sono le altezze del Sole in cui cambiano; `DEFAULT_LAT` e `DEFAULT_LON` sono la posizione di partenza.
- **Binario**: la prospettiva è in `yNear`, `yFar` e `tieX`.

Le immagini sono in `resources/drawables`: gli sfondi e le locomotive delle tre ambientazioni (`background`, `background_dusk`, `background_night`, `loco`, `loco_dusk`, `loco_night`), le dieci cifre di ottone (`brass0`–`brass9`), la ghiera, la granata, il sipario e le tre retinature dell'accensione. Il carattere dell'HUD e della data è in `resources/fonts` (`big_fill` e `big_line`): è disegnato da zero su una griglia 8×8 e ingrandito due volte.

## Crediti

L'immagine della locomotiva (`resources/drawables/loco.png`) è un'opera derivata dalla foto:

- **Foto originale**: "Crm california zephyr.jpg", di **Laura Scudder**, da Wikimedia Commons: https://commons.wikimedia.org/wiki/File:Crm_california_zephyr.jpg
- **Licenza originale**: Creative Commons Attribuzione - Condividi allo stesso modo 3.0 Unported (CC BY-SA 3.0): https://creativecommons.org/licenses/by-sa/3.0/
- **Modifiche apportate**:
  - la foto è stata ritagliata, scontornata e ridotta a pixel art con la tavolozza del Venu Sq;
  - le versioni per il tramonto e la notte (`loco_dusk.png`, `loco_night.png`) sono la stessa immagine ricolorata, con il faro acceso di notte;
  - il giallo della livrea è stato sostituito con una mimetica e le strisce nere con strisce gialle;
  - scritte, numero e marchi della ferrovia sono stati rimossi;
  - parabrezza, fari, finestrini, porta, scaletta, tromba e manichette sono stati ridisegnati a mano.

Le immagini della locomotiva sono quindi distribuite anch'esse con licenza **CC BY-SA 3.0**, come richiede la licenza originale. Il resto del quadrante (codice, sfondi, caratteri, cifre di ottone, granate e altri elementi grafici) è un lavoro originale.

Se condividi il quadrante, tieni insieme ai file questa sezione dei crediti.
