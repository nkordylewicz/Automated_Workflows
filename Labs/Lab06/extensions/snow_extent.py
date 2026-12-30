"""Candidate snow extent from NDSI and red reflectance.

Source: Gascoin et al. (2019), Theia Snow collection, Earth System Science
Data, 11, 493-514, equations 1 and 2, https://doi.org/10.5194/essd-11-493-2019.
Default thresholds are n1 and r1 from Table 1. The second pass is not included.
"""
import numpy as np
from eo_processing.products import ProductResult, normalized_difference


class SnowExtent:
    name = "snow_extent"
    version = "1.0.0"
    required_bands = ("green", "red", "swir16")
    output_roles = ("index", "snow")
    primary_role = "index"
    nominal_range = (-1.0, 1.0)
    default_parameters = {"epsilon": 0.000001, "ndsi_threshold": 0.4, "red_threshold": 0.2}

    def calculate(self, bands, valid, parameters, pixel_area_m2):
        # NDSI = (green - SWIR1) / (green + SWIR1)
        index = normalized_difference(bands["green"], bands["swir16"], parameters["epsilon"])
        index[~valid] = np.nan
        observed = np.isfinite(index)

        # Snow needs both a high NDSI and a bright red band.
        is_snow = (index > parameters["ndsi_threshold"]) & (bands["red"] > parameters["red_threshold"])
        snow = np.full(index.shape, np.nan, dtype="float32")
        snow[observed] = is_snow[observed].astype("float32")

        snow_pixels = int(np.count_nonzero(snow == 1))
        observed_pixels = int(observed.sum())
        return ProductResult({"index": index, "snow": snow}, {
            "candidate_snow_area_m2": float(snow_pixels * pixel_area_m2),
            "observed_area_m2": float(observed_pixels * pixel_area_m2),
            "snow_fraction_of_observed": snow_pixels / observed_pixels if observed_pixels else None,
        })


PRODUCT = SnowExtent()
