"""Independent check of snow_extent on real pixels.

Run from the package root: python extensions/check_snow_pixels.py
NDSI and the snow class are calculated here directly from the raw band files,
without the package functions, and compared with the saved outputs.
"""
import json
from pathlib import Path
import rasterio
from rasterio.windows import from_bounds

INPUTS = Path("work/personal/inputs")
REPORT = Path("work/personal/report/report.json")
ITEMS = {"kasprowy-march-snow": "S2A_T34UDV_20250319T095648_L2A",
         "kasprowy-april-snow": "S2A_T34UDV_20250428T095455_L2A"}
# Row and column on the 20 m output grid: spread across the AOI, plus an April snow patch and a lake.
PIXELS = [(30, 40), (30, 90), (30, 140), (70, 40), (70, 90), (70, 140), (110, 40), (110, 90), (110, 140),
          (95, 61), (103, 172)]


def reflectance(path, bounds):
    """Mean of the raw values inside one 20 m cell, then scale and offset."""
    with rasterio.open(path) as source:
        values = source.read(1, window=from_bounds(*bounds, source.transform).round_offsets().round_lengths())
        return sum(int(v) for v in values.flat) / values.size * source.scales[0] + source.offsets[0]


failures = 0
for member in json.loads(REPORT.read_text(encoding="utf-8"))["members"]:
    item = ITEMS[member["member_id"]]
    paths = member["result"]["paths"]
    print(member["member_id"])
    print("row col green red swir16 | expected NDSI snow | saved NDSI snow")
    with rasterio.open(paths["index"]) as index, rasterio.open(paths["snow"]) as snow:
        ndsi_saved, snow_saved = index.read(1), snow.read(1)
        for row, col in PIXELS:
            if snow_saved[row, col] != snow_saved[row, col]:
                print(row, col, "masked, not compared")
                continue
            left, top = index.transform * (col, row)
            bounds = (left, top - 20, left + 20, top)
            green, red, swir16 = (reflectance(INPUTS / f"{item}-kasprowy-{band}.tif", bounds) for band in ("green", "red", "swir16"))
            ndsi = (green - swir16) / (green + swir16)
            expected = int(ndsi > 0.4 and red > 0.2)
            same = abs(ndsi - ndsi_saved[row, col]) < 0.0001 and expected == snow_saved[row, col]
            failures += not same
            print(row, col, f"{green:.4f} {red:.4f} {swir16:.4f} | {ndsi:.4f} {expected} | {ndsi_saved[row, col]:.4f} {snow_saved[row, col]:.0f}", "OK" if same else "DIFFERENT")
print("PASS" if not failures else f"FAIL: {failures} different pixels")
raise SystemExit(bool(failures))
