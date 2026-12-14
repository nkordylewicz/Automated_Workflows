# Projekt: wilgotność i zaburzenia lasu (Sentinel‑2 NDMI), Puszcza Niepołomicka

Brief projektu: [PRODUCT.md](PRODUCT.md). Handout w formacie Lab 10: [Forest_NDMI_Handout.pdf](Forest_NDMI_Handout.pdf).

Projekt korzysta z pakietu `eo_processing` z Lab 08 (lub `Labs/eo-processing`) bez zmian w rdzeniu. Nasza część to tylko:

* `extensions/forest_ndmi.py` – produkt NDMI + maska „low moisture” (NDMI < 0.10) i metryki,
* `config/forest_acquisition.json` – AOI i ID scen do pobrania,
* `config/forest_batch.json` – zadania przetwarzania (baseline 2024 + sceny 2025).

## Kroki (uruchamiać z katalogu `Project_Forest_NDMI`)

1. Sprawdź AOI na mapie (bbox 20.30, 50.07, 20.36, 50.10 powinien leżeć w lesie). W razie potrzeby przesuń go w trzech plikach config.
2. Znajdź sceny z sezonu wegetacyjnego:

```bash
python -m eo_processing search --bbox 20.30 50.07 20.36 50.10 --interval 2025-05-15T00:00:00Z/2025-09-15T23:59:59Z --max-items 50 --out work/search_2025.json
python -m eo_processing search --bbox 20.30 50.07 20.36 50.10 --interval 2024-06-01T00:00:00Z/2024-08-31T23:59:59Z --max-items 50 --out work/search_2024.json
```

3. Wpisz ID scen (kafel T34UDA, mało chmur) w miejsce `REPLACE_WITH_...` w obu plikach config. Na start wystarczą 2 sceny; kolejne dopisuj jako nowe joby.
4. Pobierz, zarejestruj, przetwórz, oceń i wygeneruj raport:

```bash
python -m eo_processing acquire --config config/forest_acquisition.json --destination work/forest/inputs
python -m eo_processing init --database work/forest/catalogue.sqlite
python -m eo_processing register --database work/forest/catalogue.sqlite --bundle work/forest/inputs
python -m eo_processing plan --config config/forest_batch.json --out work/forest/batch.json
python -m eo_processing run --manifest work/forest/batch.json
python -m eo_processing assess --manifest work/forest/batch.json --minimum-valid-fraction 0.7
python -m eo_processing report --manifest work/forest/batch.json --out work/forest/report
```

5. Otwórz `work/forest/report/index.html`, zapisz attempt ID i metryki (`median_ndmi`, `low_moisture_area_m2`) – to jest „first result” na następne zajęcia.

Progi (0.10 dla NDMI, 0.70 dla valid fraction, 0.08 dla zmiany mediany, 2 ha dla alarmu) są wartościami próbnymi i łatwo je zmienić pod milestone'y prowadzącego.
