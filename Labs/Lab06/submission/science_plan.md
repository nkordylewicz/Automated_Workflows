# My scientific product

Name: Natalia Kordylewicz

Scientific question:

How much did the snow covered area around Kasprowy Wierch in the Tatra Mountains decrease during the spring melt in 2025?

Product name, method/equation and authoritative source:

Product name: `snow_extent`

NDSI = (green - SWIR1) / (green + SWIR1). A pixel is classified as candidate snow when NDSI > 0.4 and red reflectance > 0.2.

Source: Gascoin et al. (2019), Theia Snow collection, Earth System Science Data, 11, 493-514, equations 1 and 2 and Table 1 (parameters n1 and r1), https://doi.org/10.5194/essd-11-493-2019.

Required bands and why they measure the relevant property:

- Green (B03): snow is very bright in visible light.
- SWIR1 (B11): snow is very dark in shortwave infrared, which separates it from most other bright surfaces.
- Red (B04): removes dark surfaces such as turbid water, which can also have a high NDSI.

AOI name(s), exact bbox(es), and reason for selecting them:

Name: `kasprowy`

Bbox (west, south, east, north): [19.97, 49.225, 20.02, 49.25]

This small high mountain area includes Kasprowy Wierch and Hala Gasienicowa. It has seasonal snow and large open areas above the forest, where snow is visible from above.

Acquisition IDs and dates; why these dates are appropriate:

| Date | Acquisition ID |
|---|---|
| 19 March 2025 | S2A_T34UDV_20250319T095648_L2A |
| 28 April 2025 | S2A_T34UDV_20250428T095455_L2A |

The dates represent extensive snow cover and the spring melt period. The scene classification shows no cloud inside the AOI on either date. Both images come from Sentinel-2A at almost the same time of day.

Preparation choices: calibration source, target grid, SCL exclusions, domain restrictions:

- Calibration: scale and offset from the STAC item metadata, checked against the file header.
- Target grid: 20 m UTM grid, matching the native SWIR1 resolution.
- SCL exclusions: 0, 1, 2, 3, 7, 8, 9 and 10. Class 11 (snow) is kept, because the default setting would remove the snow itself.
- Domain restrictions: none beyond the AOI.

Output layers, metric(s), and their units:

- `index`: NDSI, no unit.
- `snow`: 1 for candidate snow, 0 for observed pixels without snow, NaN for unknown pixels.
- Metrics: candidate snow area (m²), observed area (m²) and snow fraction of the observed area (0 to 1).

One scientifically meaningful parameter to vary:

The NDSI threshold, changed from 0.4 to 0.15. The second value is the less strict threshold n2 from Table 1 of the source.

What observation or reference could reveal a wrong implementation?

Several real pixels calculated independently from the raw band values. The scene classification can also reveal a large error: pixels in class 11 should mostly be classified as snow. It is only a comparison, not ground truth.

Main limitation or confounding factor:

Snow in deep shadow can be missed because its red reflectance is low. Snow under forest is hidden by the trees.
