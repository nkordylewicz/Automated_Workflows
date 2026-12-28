"""Three plausible implementations to investigate and repair. No syntax puzzles."""
import hashlib
import json
import numpy as np

EQUIVALENCE_POLICY = 'exact_environment_v1'
INPUT_ROLES = ('red', 'nir')
INPUT_FIELDS = ('artifact_id', 'sha256', 'size_bytes', 'raster', 'lineage')

def _canonical(value):
    # Same rules as processing_store.canonical: sorted keys, compact, no NaN.
    return json.dumps(value, sort_keys=True, separators=(',', ':'), allow_nan=False)

def _normalize_numbers(value):
    """Make 1 and 1.0 identical in scientific settings; leave bools and text alone."""
    if isinstance(value, dict):
        return {str(key): _normalize_numbers(item) for key, item in value.items()}
    if isinstance(value, (list, tuple)):
        return [_normalize_numbers(item) for item in value]
    if isinstance(value, int) and not isinstance(value, bool):
        return float(value)
    return value

def make_request_spec(science, inputs, environment, runtime):
    """Return (normalized_spec, fingerprint). Read the contract before editing.

    The runtime argument (output/log paths) is deliberately not used: where a
    result is stored does not change which calculation was requested.
    """
    if environment.get('policy') != EQUIVALENCE_POLICY:
        raise ValueError(f'Unsupported equivalence policy: {environment.get("policy")!r}')
    if set(inputs) != set(INPUT_ROLES):
        raise ValueError(f'NDVI needs exactly the input roles {INPUT_ROLES}')
    # JSON round trip gives plain, JSON-compatible copies independent of the caller.
    settings = _normalize_numbers(json.loads(_canonical(science)))
    ordered_inputs = [{'role': role, **json.loads(_canonical({key: inputs[role][key] for key in INPUT_FIELDS}))}
                      for role in INPUT_ROLES]
    spec = {'stage': settings['stage'],
            'equivalence_policy': EQUIVALENCE_POLICY,
            'settings': settings,
            'inputs': ordered_inputs,
            'environment': json.loads(_canonical(environment))}
    fingerprint = hashlib.sha256(_canonical(spec).encode()).hexdigest()
    return spec, fingerprint

SAME_SOURCE_KEYS = ('collection', 'item_id', 'aoi_key', 'recipe_version')
SAME_GRID_KEYS = ('crs', 'shape', 'transform')
RADIOMETRIC_KEYS = ('scale', 'offset', 'nodata')

def _field(record, section, key, role):
    try:
        return record[section][key]
    except (KeyError, TypeError):
        raise ValueError(f'{role} input lacks {section}.{key}') from None

def _finite_number(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and np.isfinite(value)

def validate_pair(red, nir):
    """Raise ValueError if metadata cannot justify a red/NIR calculation.

    Equal shapes are not enough: both bands must come from the same scene, AOI
    and extraction recipe, fill their own roles, and lie on the identical grid
    (same CRS and pixel transform). This stage never resamples.
    """
    records = {'red': red, 'nir': nir}
    # Band roles: each record must really be the band it is used as.
    # The lineage band is required; the raster plan's copy is checked when recorded.
    for role, record in records.items():
        recorded = {_field(record, 'lineage', 'asset_key', role), record['raster'].get('asset_key', role)}
        if recorded != {role}:
            raise ValueError(f'{role} input is recorded as band(s) {sorted(recorded)}')
    # Same source scene, collection, AOI and extraction recipe.
    for key in SAME_SOURCE_KEYS:
        if _field(red, 'lineage', key, 'red') != _field(nir, 'lineage', key, 'nir'):
            raise ValueError(f'Inputs differ in lineage {key}')
    if red['lineage'].get('aoi') != nir['lineage'].get('aoi'):
        raise ValueError('Inputs differ in AOI definition')
    # Identical pixel grid: CRS, shape and the full affine transform.
    for key in SAME_GRID_KEYS:
        if _field(red, 'raster', key, 'red') != _field(nir, 'raster', key, 'nir'):
            raise ValueError(f'Inputs are not on the same grid: {key} differs')
    # Radiometric metadata must be usable numbers, with a positive scale.
    for role, record in records.items():
        for key in RADIOMETRIC_KEYS:
            if not _finite_number(_field(record, 'raster', key, role)):
                raise ValueError(f'{role} {key} must be a finite number')
        if record['raster']['scale'] <= 0:
            raise ValueError(f'{role} scale must be positive')

def calculate_ndvi(red, nir, red_meta, nir_meta, epsilon):
    """Return float32 NDVI; invalid pixels must be NaN. Inputs are stored DN.

    red_meta/nir_meta carry the effective calibration chosen by the request
    (asset metadata or a reviewed interpretation); it is applied as given,
    never hard-coded. Values are not clipped to [-1, 1].
    """
    # Mask original nodata on the stored DN, before any conversion.
    valid = (red != red_meta['nodata']) & (nir != nir_meta['nodata'])
    # Convert before arithmetic: uint16 subtraction would wrap around.
    # Scale and offset are applied per band; a shared offset does not cancel.
    red_reflectance = red.astype('float64') * red_meta['scale'] + red_meta['offset']
    nir_reflectance = nir.astype('float64') * nir_meta['scale'] + nir_meta['offset']
    denominator = nir_reflectance + red_reflectance
    valid &= np.abs(denominator) > epsilon
    ndvi = np.full(red.shape, np.nan, dtype='float64')
    ndvi[valid] = (nir_reflectance[valid] - red_reflectance[valid]) / denominator[valid]
    return ndvi.astype('float32')
