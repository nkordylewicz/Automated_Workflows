# Projekt: wylesianie w Amazonii (Sentinel‑2 NDMI), Jaci‑Paraná, Rondônia

Brief projektu: [PRODUCT.md](PRODUCT.md). Handout w formacie Lab 10: [Forest_NDMI_Handout.pdf](Forest_NDMI_Handout.pdf).

Projekt korzysta z pakietu `eo_processing` z Lab 08 (lub `Labs/eo-processing`) bez zmian w rdzeniu. Nasza część to tylko:

* `extensions/forest_ndmi.py` – produkt NDMI + maska niskiego NDMI (< 0.10: wycinka, goła gleba, pogorzelisko) i metryki,
* `config/forest_acquisition.json` – AOI i ID scen do pobrania,
* `config/forest_batch.json` – zadania przetwarzania (baseline: pora sucha 2024, monitoring: pora sucha 2025).

## Kroki (uruchamiać z katalogu `Project_Forest_NDMI`)

1. Sprawdź AOI na mapie (bbox −64.50, −9.60, −64.45, −9.55 powinien obejmować granicę lasu i wycinek, np. w Google Earth lub na mapie z warstwą Global Forest Watch). W razie potrzeby przesuń go w obu plikach config. AOI musi leżeć w jednym kaflu Sentinel‑2.

2. Znajdź sceny z pory suchej (czerwiec–wrzesień, najmniej chmur):

```bash
python -m eo_processing search --bbox -64.50 -9.60 -64.45 -9.55 --interval 2025-06-01T00:00:00Z/2025-09-30T23:59:59Z --max-items 50 --out work/search_2025.json
python -m eo_processing search --bbox -64.50 -9.60 -64.45 -9.55 --interval 2024-06-01T00:00:00Z/2024-09-30T23:59:59Z --max-items 50 --out work/search_2024.json
```

3. Wpisz ID scen (ten sam kafel, mało chmur w AOI) w miejsce `REPLACE_WITH_...` w obu plikach config. Na start wystarczą 2 sceny; kolejne dopisuj jako nowe joby.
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

5. Otwórz `work/forest/report/index.html`, zapisz attempt ID i metryki (`median_ndmi`, `low_moisture_area_m2` = powierzchnia niskiego NDMI) – to jest „first result” na następne zajęcia.

Progi (0.10 dla NDMI, 0.70 dla valid fraction, 0.08 dla zmiany mediany, 5 ha dla alarmu) są wartościami próbnymi i łatwo je zmienić pod milestone'y prowadzącego.
