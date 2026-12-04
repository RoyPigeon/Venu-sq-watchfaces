# Crediti

## Caratteri

Le cifre nixie e i caratteri delle finestre (`resources/fonts`) sono immagini bitmap ricavate da **osifont** (https://github.com/hikikomori82/osifont), carattere libero in stile ISO 3098, nella variante `osifont-gpl2fe.ttf`. La licenza è GNU GPL versione 2 con eccezione per i font.

I glifi sono stati ridisegnati con `tools/refont.py`, che si trova nella radice del repository. Lo script mantiene le stesse metriche dei caratteri precedenti, quindi il codice non cambia.

Il resto del quadrante (codice e grafica) è un lavoro originale, distribuito con licenza MIT come il resto del repository.

Gli strati di bagliore (`nixbody`, `nixhalo`, `smhalo`) sono ricavati dal nucleo con `tools/layers.py`, dilatandolo di 1 o 3 pixel.
