# Forest moisture and disturbance product brief (Sentinel‑2 NDMI)

## Question and user

Has part of the Niepołomice Forest lost canopy moisture since the last summer baseline, for example through a clear‑cut, windthrow or a dying stand? I want a forest analyst (for example at the forest district) to see the latest usable summer result and decide whether a patch needs a field visit or a look at very high resolution imagery.

## Inputs and calculation

AOI `niepolomice_forest`, bbox 20.30, 50.07, 20.36, 50.10 (WGS84, west, south, east, north), about 4 × 3 km inside Sentinel‑2 tile T34UDA. Inputs are Sentinel‑2 L2A Collection 1 scenes from the leaf‑on season (15 May to 15 September): one baseline scene from summer 2024 and the scenes from summer 2025. I use bands B08 (`nir`), B11 (`swir16`) and `scl` on the common 20 m grid with the default SCL screening.

For each eligible scene I calculate NDMI = (NIR − SWIR16) / (NIR + SWIR16) with my extension `extensions/forest_ndmi.py`. I then mark pixels with NDMI below a fixed trial threshold of 0.10 as candidate low‑moisture canopy and count their area. [Gao (1996)](https://doi.org/10.1016/S0034-4257(96)00067-3), [Wilson and Sader (2002)](https://doi.org/10.1016/S0034-4257(01)00318-2)

## Output

I will publish one map and one plot.

* Map: NDMI for the latest accepted scene, with the low‑moisture pixels outlined and the baseline date in the legend. Unitless index, 20 m pixels, EPSG of tile T34UDA.
* Plot: low‑moisture area in hectares and AOI median NDMI against acquisition date, with the baseline date marked and withheld scenes shown as grey markers.

I save one row per scene with the item ID, acquisition time in UTC, valid fraction, median NDMI, low‑moisture area in m², threshold and the producing attempt ID. The attempt links to the input bundle, processing settings and QC evidence.

## Update rule

A new result is possible when a new L2A scene from tile T34UDA covers the AOI, falls inside the leaf‑on window and its tile cloud cover is below 60 %. Scenes from 16 September to 14 May are not eligible, because leaf fall, snow and low sun change NDMI without any disturbance. During that gap I keep the last accepted summer result visible with its acquisition date, its age in days and the reason "outside leaf‑on season". The threshold stays fixed, so dates are comparable.

## Quality rule

Failure mode: thin cloud, haze or cloud shadow that SCL does not mask changes NDMI across the whole AOI, so it can look like a forest change.

* Metric 1: valid fraction of the AOI after SCL screening, from the existing `assess` step. If it is below 0.70, I withhold the value and show only the mask.
* Metric 2: difference between the AOI median NDMI and the median of the accepted scenes of the same season. A real disturbance affects a small part of the forest, so the median should be stable. If the difference is larger than 0.08, I flag the scene for review and inspect the true colour preview and the SCL layer before I publish it.

Both limits are trial settings. I will test them on one clear and one partly cloudy scene from summer 2025.

## First result

My first result will be the NDMI map and metrics for one real summer 2025 scene over the AOI, produced with the commands in `README.md` and linked to its attempt ID. The step that makes it repeatable is the frozen batch manifest from `plan`, which fixes the item ID, AOI, grid, mask policy and threshold.

## Optional alarm

I would email the forest analyst when two consecutive accepted scenes both show at least 2 ha (50 pixels at 20 m) more low‑moisture area than the baseline. One scene alone can be a missed cloud shadow, so the second scene confirms it. A withheld or flagged scene interrupts confirmation.

> Forest review requested for niepolomice_forest, {acquisition_utc}. Two accepted scenes show {extra_area_ha} ha more low‑moisture canopy than the baseline of {baseline_date}. Check the outlined patch on the map. QC detail {report_link_or_attempt_id}.

## Milestone plan

| Milestone | What I will show |
|---|---|
| Regular QC | `assess` and `report` run over all summer 2025 scenes, with one accepted scene and one withheld or flagged cloudy scene. |
| QC on demand | For a chosen date: valid fraction, median NDMI difference, the rule that fired, the SCL layer and the preview. |
| Web interface | `report/index.html` showing the latest accepted map, its date and age, and a link to its QC detail. |
| Open house | A peer picks a date, checks the mask and preview, and decides if the low‑moisture patch is real. |
