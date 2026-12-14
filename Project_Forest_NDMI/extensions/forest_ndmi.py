"""Forest moisture / disturbance product for Sentinel-2 L2A.

NDMI = (NIR - SWIR16) / (NIR + SWIR16)
Gao (1996), Remote Sensing of Environment 58, 257-266 (NIR/SWIR water index);
Wilson & Sader (2002), Remote Sensing of Environment 80, 385-396 (NDMI for forest harvest detection).

Outputs
  index         NDMI, unitless, NaN where the observation is not valid
  low_moisture  1 where NDMI < low_threshold (candidate disturbed / dry canopy), 0 otherwise, NaN unknown

The low_threshold of 0.10 is a trial value. Healthy closed tropical canopy in the dry season is usually well above it,
bare soil, clear-cuts and dead stands are usually below it. Check it against a known clear-cut before use.
"""
import numpy as np
from eo_processing.products import ProductResult, normalized_difference


class ForestNDMI:
    name = "forest_ndmi"
    version = "0.1.0"
    required_bands = ("nir", "swir16")
    output_roles = ("index", "low_moisture")
    primary_role = "index"
    nominal_range = (-1.0, 1.0)
    default_parameters = {"epsilon": 0.000001, "low_threshold": 0.10}

    def calculate(self, bands, valid, parameters, pixel_area_m2):
        index = normalized_difference(bands["nir"], bands["swir16"], parameters["epsilon"])
        index[~valid] = np.nan
        observed = np.isfinite(index)
        low = np.full(index.shape, np.nan, dtype="float32")
        low[observed] = (index[observed] < parameters["low_threshold"]).astype("float32")
        values = index[observed]
        low_pixels = int(np.count_nonzero(low == 1))
        observed_pixels = int(observed.sum())
        return ProductResult({"index": index, "low_moisture": low}, {
            "median_ndmi": float(np.median(values)) if values.size else None,
            "low_moisture_pixels": low_pixels,
            "low_moisture_area_m2": float(low_pixels * pixel_area_m2),
            "low_moisture_fraction": float(low_pixels / observed_pixels) if observed_pixels else None,
            "observed_area_m2": float(observed_pixels * pixel_area_m2),
            "low_threshold": float(parameters["low_threshold"]),
        })


PRODUCT = ForestNDMI()
