"""Checks for extensions/snow_extent.py with values calculated by hand."""
from pathlib import Path
import numpy as np
import pytest
from eo_processing.products import load_product, parameters_for

PLUGIN = Path(__file__).resolve().parents[1] / "extensions" / "snow_extent.py"


def calculate(green, red, swir16, valid=None, **parameters):
    product, _ = load_product("snow_extent", PLUGIN)
    bands = {name: np.array([values], dtype="float32")
             for name, values in (("green", green), ("red", red), ("swir16", swir16))}
    valid = np.ones((1, len(green)), dtype=bool) if valid is None else np.array([valid])
    return product.calculate(bands, valid, parameters_for(product, parameters), 400.0)


def test_snow_grass_and_water():
    # Snow: (0.8 - 0.1) / (0.8 + 0.1) = 0.7778, grass: (0.1 - 0.3) / 0.4 = -0.5,
    # water: (0.06 - 0.01) / 0.07 = 0.7143, but red is only 0.05.
    result = calculate(green=[0.8, 0.1, 0.06], red=[0.8, 0.1, 0.05], swir16=[0.1, 0.3, 0.01])
    np.testing.assert_allclose(result.layers["index"][0], [0.7778, -0.5, 0.7143], atol=0.0001)
    np.testing.assert_array_equal(result.layers["snow"][0], [1, 0, 0])
    assert result.metrics["candidate_snow_area_m2"] == 400
    assert result.metrics["observed_area_m2"] == 1200
    assert result.metrics["snow_fraction_of_observed"] == pytest.approx(1 / 3)


def test_masked_pixel_stays_unknown():
    result = calculate(green=[0.8, 0.8], red=[0.8, 0.8], swir16=[0.1, 0.1], valid=[True, False])
    assert np.isnan(result.layers["index"][0, 1])
    assert np.isnan(result.layers["snow"][0, 1])
    assert result.metrics["observed_area_m2"] == 400


def test_no_observations():
    result = calculate(green=[0.8], red=[0.8], swir16=[0.1], valid=[False])
    assert result.metrics["candidate_snow_area_m2"] == 0
    assert result.metrics["snow_fraction_of_observed"] is None


def test_ndsi_threshold_changes_class():
    # NDSI = (0.6 - 0.36) / (0.6 + 0.36) = 0.25
    pixel = {"green": [0.6], "red": [0.6], "swir16": [0.36]}
    assert calculate(**pixel).layers["snow"][0, 0] == 0
    assert calculate(**pixel, ndsi_threshold=0.15).layers["snow"][0, 0] == 1
