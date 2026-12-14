# Quadranti per Garmin Venu Sq

Otto quadranti per Garmin **Venu Sq** e **Venu Sq Music** (schermo 240×240), scritti in Monkey C per Connect IQ.

*Eight Connect IQ watch faces for the Garmin Venu Sq. Code comments and docs are in Italian.*

| | |
|:---:|:---:|
| ![Binario](binario/anteprima.png) | ![Tabellone](tabellone/anteprima.png) |
| **[Binario](binario/)**: quadrante analogico con il movimento "stop-to-go" degli orologi di stazione | **[Tabellone](tabellone/)**: cartellone a palette, con lo scatto e lo scramble al risveglio |
| ![Tabellone 2](tabellone2/anteprima.png) | ![Terminale](terminale/anteprima.png) |
| **[Tabellone 2](tabellone2/)**: pannello LED a matrice di punti, verde su nero | **[Terminale](terminale/)**: lo schermo di un computer a 8 bit, con i dati battuti a macchina |
| ![Nixie](nixie/anteprima.png) | ![Nixie 2](nixie2/anteprima.png) |
| **[Nixie](nixie/)**: quattro cifre nixie in una piastra di metallo | **[Nixie 2](nixie2/)**: tubi nixie interi, con griglia e zoccoli |
| ![Locomotiva](locomotiva/anteprima.png) | ![Stars](stars/anteprima.png) |
| **[Locomotiva](locomotiva/)**: una diesel americana in pixel art che avanza nel deserto, con le cifre di ottone; di giorno, al tramonto o di notte secondo il Sole vero | **[Stars](stars/)**: il cielo visibile sopra di te in questo momento, con costellazioni, pianeti e Luna |

In ogni cartella c'è un `LEGGIMI.md` con le funzioni, le animazioni e come personalizzarlo, più una GIF animata.

## Installazione

Serve **Visual Studio Code** con l'estensione **Monkey C** e il **Connect IQ SDK**, con il dispositivo `venusq` scaricato dall'SDK Manager.

1. Apri in VS Code la cartella del quadrante che vuoi, per esempio `stars`.
2. Se non hai ancora una chiave da sviluppatore, creala con **Monkey C: Generate a Developer Key**.
3. Per provarlo, scegli *Esegui → Esegui senza debug* e seleziona `venusq`.
4. Per installarlo:
   1. esegui **Monkey C: Build for Device** e scegli `venusq` o `venusqm`;
   2. collega l'orologio via USB e copia il file `.prg` nella cartella `GARMIN/APPS`;
   3. sull'orologio, tieni premuto lo schermo, vai su *Quadrante* e scegli quello nuovo.

## Strumenti

La cartella `tools/` contiene gli script Python usati per ridisegnare i caratteri derivati da osifont.

- **`refont.py`**: sostituisce i glifi di un carattere BMFont mantenendo cella, offset e avanzamento.
- **`layers.py`**: ricava gli strati di bagliore delle cifre nixie.

Stars ha i suoi script in `stars/tools/`, per il catalogo stellare e le cifre a 7 segmenti.

## Licenze

Il codice e la grafica originale sono distribuiti con licenza **MIT** (vedi `LICENSE`). Alcuni file hanno una licenza propria:

| File | Origine | Licenza |
|---|---|---|
| `locomotiva/resources/drawables/loco*.png` | foto di Laura Scudder, Wikimedia Commons | CC BY-SA 3.0 |
| caratteri di Binario, Tabellone, Nixie e Nixie 2 | [osifont](https://github.com/hikikomori82/osifont) | GPL v2 con eccezione per i font |
| scritte di Stars (`label`, `planet`, `cardinal`) | Liberation Sans Narrow | GPL v2 con eccezione per i font |
| catalogo stellare di Stars (`sky.json`) | [d3-celestial](https://github.com/ofrohn/d3-celestial), dati Hipparcos | BSD-3-Clause |

I dettagli sono nei file `CREDITI.md` e `LEGGIMI.md` di ogni quadrante.

Garmin, Venu e Connect IQ sono marchi di Garmin Ltd. Questo progetto non è affiliato a Garmin.
