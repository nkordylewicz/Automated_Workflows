# Amazon deforestation product brief (Sentinel‑2 NDMI)

## Question and user

Has new forest been cleared or burned in my AOI in Rondônia, Brazil, since the previous dry season? I want a forest monitoring analyst (for example someone checking an extractive reserve) to see the latest usable result and decide whether a new clearing needs a field check or a report.

## Inputs and calculation

AOI `jaci_parana`, bbox −64.50, −9.60, −64.45, −9.55 (WGS84, west, south, east, north), about 5.5 × 5.5 km in the Jaci‑Paraná area, an active deforestation front in Rondônia. The AOI must lie in one Sentinel‑2 tile; I take the tile from the search result. Inputs are Sentinel‑2 L2A Collection 1 scenes from the dry season (1 June to 30 September), when cloud cover is lowest and most clearing and burning happens: one baseline scene from the 2024 dry season and the scenes from the 2025 dry season. I use bands B08 (`nir`), B11 (`swir16`) and `scl` on the common 20 m grid with the default SCL screening.

For each eligible scene I calculate NDMI = (NIR − SWIR16) / (NIR + SWIR16) with my extension `extensions/forest_ndmi.py`. Closed rainforest has high NDMI; cleared land, bare soil and burn scars have low NDMI. I mark pixels with NDMI below a fixed trial threshold of 0.10 as candidate cleared or burned area and count their area. [Gao (1996)](https://doi.org/10.1016/S0034-4257(96)00067-3), [Wilson and Sader (2002)](https://doi.org/10.1016/S0034-4257(01)00318-2)

## Output

I will publish one map and one plot.

* Map: NDMI for the latest accepted scene, with the low‑NDMI pixels outlined and new ones (not low in the baseline) highlighted. Unitless index, 20 m pixels, UTM grid of the tile.
* Plot: low‑NDMI area in hectares and AOI median NDMI against acquisition date, with the baseline date marked and withheld scenes shown as grey markers.

I save one row per scene with the item ID, acquisition time in UTC, valid fraction, median NDMI, low‑NDMI area in m², threshold and the producing attempt ID. The attempt links to the input bundle, processing settings and QC evidence.

## Update rule

A new result is possible when a new L2A scene covers the AOI, falls inside the dry‑season window and its tile cloud cover is below 60 %. Scenes from October to May are not eligible, because in the wet season almost every scene is cloudy and SCL misses much of the thin cloud and haze. During that gap I keep the last accepted dry‑season result visible with its acquisition date, its age in days and the reason "wet season, no eligible scene". The threshold stays fixed, so dates are comparable.

## Quality rule

Failure mode: thin cloud, smoke from fires or cloud shadow that SCL does not mask changes NDMI over a large part of the AOI, so it can look like clearing, or hide it.

* Metric 1: valid fraction of the AOI after SCL screening, from the existing `assess` step. If it is below 0.70, I withhold the value and show only the mask.
* Metric 2: difference between the AOI median NDMI and the median of the accepted scenes of the same season. New clearings between two scenes a few weeks apart cover a small part of the AOI, so the median should be fairly stable. If the difference is larger than 0.08, I flag the scene for review and inspect the true colour preview and the SCL layer before I publish it.

Both limits are trial settings. I will test them on one clear and one hazy or partly cloudy scene from the 2025 dry season.

## First result

My first result will be the NDMI map and metrics for one real 2025 dry‑season scene over the AOI, produced with the commands in `README.md` and linked to its attempt ID. The step that makes it repeatable is the frozen batch manifest from `plan`, which fixes the item ID, AOI, grid, mask policy and threshold.

## Optional alarm

I would email the analyst when two consecutive accepted scenes both show at least 5 ha (125 pixels at 20 m) more low‑NDMI area than the baseline. One scene alone can be a missed cloud shadow or smoke, so the second scene confirms it. A withheld or flagged scene interrupts confirmation.

> Deforestation review requested for jaci_parana, {acquisition_utc}. Two accepted scenes show {extra_area_ha} ha more low‑NDMI area than the baseline of {baseline_date}. Check the highlighted patch on the map. QC detail {report_link_or_attempt_id}.

## Milestone plan

| Milestone | What I will show |
|---|---|
| Regular QC | `assess` and `report` run over all 2025 dry‑season scenes, with one accepted scene and one withheld or flagged cloudy or smoky scene. |
| QC on demand | For a chosen date: valid fraction, median NDMI difference, the rule that fired, the SCL layer and the preview. |
| Web interface | `report/index.html` showing the latest accepted map, its date and age, and a link to its QC detail. |
| Open house | A peer picks a date, checks the mask and preview, and decides whether the new low‑NDMI patch is a real clearing. |
