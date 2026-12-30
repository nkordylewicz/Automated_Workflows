# Lab 06 investigation

Name and package version: Natalia Kordylewicz, agh-eo-processing 1.0.0

## Common exercise

Expected requests, first-run attempts, second-run attempts:

Prediction before the second run: 0 new attempts, because the manifest is unchanged and all six results are complete.

| | Count |
|---|---:|
| Expected requests | 6 |
| Attempts created by the first run | 6 |
| Attempts created by the second run | 0 |

The prediction was correct. The second run verified the saved outputs and reused them.

Why six requests are not six acquisition dates:

There are three Sentinel-2 scenes (4, 5 and 10 June 2025), and each one is processed for two AOIs, river and east. This gives 3 x 2 = 6 requests, but only three acquisition dates.

How a third input band enters the processing interface:

**What changes:** The third band is added to `required_bands` in the product declaration, for example green, SWIR1 and NIR, and used in `calculate`.

**What must be acquired:** The third band for the same scene and the same AOI as the other bands, registered in the catalogue. SCL is also needed, but it is not listed in `required_bands` because the common preparation adds it.

**What already works:** Planning looks up every declared band, and preparation calibrates, masks and aligns each one in a loop. The runner passes all bands to `product.calculate` as a dictionary, so it does not depend on their number. Attempts, output checks, reuse and QC stay the same.

Cloudy/clear river comparison: raw coverage, usable coverage, candidate water area:

| River AOI | 4 June (cloudy) | 5 June (clear) |
|---|---:|---:|
| Raw coverage | 100% | 100% |
| Usable coverage | 47.6% | 99.4% |
| Candidate water area | 130,000 m² | 231,200 m² |

The smaller area on 4 June does not prove that the water extent changed. More than half of the AOI was masked, so part of the river could not be observed. A fair comparison needs the same threshold and grid, and only the pixels that are valid on both dates.

What disabling cloud screening changed, and what this means scientifically:

For the 4 June scene, usable coverage increased from 47.6% to 100% and candidate water area from 130,000 m² to 233,600 m².

The surface was not observed any better. The added pixels are mostly the ones previously masked as cloud or cloud shadow. Their values are finite, but the signal is affected by cloud, so high coverage alone does not make the result useful.

Effect of changing the MNDWI threshold; request identity evidence:

| 5 June, river AOI | Threshold 0.0 | Threshold 0.15 |
|---|---:|---:|
| Candidate water area | 231,200 m² | 181,600 m² |
| Request ID starts with | 9c9570f1688d | ae1991662d79 |

The higher threshold reduced the area by 49,600 m². The new configuration produced a new request and one new attempt, because the threshold is part of the frozen scientific parameters.

Both results are candidate classifications. The threshold should be selected using reference water outlines, for example from high resolution imagery of a similar date, and then checked on separate data.

QC policy change: assessment IDs before/after, and processing-attempt count:

| | Minimum 0.5 | Minimum 0.995 |
|---|---:|---:|
| Assessment IDs | 1-6 | 8-13 |
| Accepted / rejected | 4 / 2 | 0 / 6 |

The stricter check added six assessments and created no processing attempts: the catalogue had 8 attempts before and after it. The old attempts remain succeeded, because this status describes the execution. Scientific QC is a separate decision about whether the result is useful.

Two separate experiments show the difference. Changing the minimum valid fraction only compares the already measured coverage with a new limit, so the existing results can be used. Changing the mask policy to `nodata_only` changes which pixels enter the calculation, so it needed a new scientific request and a new attempt.

One useful SQL query and what its actual output tells me:

Query 3 in `queries.sql` lists all scientific assessments of one attempt, here the river AOI on 5 June. It returned two rows: assessment 3 accepted at the 0.5 minimum and assessment 10 rejected at 0.995. The measured coverage is 0.994 in both, so only the policy changed and the earlier conclusion was kept.

## My scientific product

Question and link to the science plan:

How much did the snow covered area around Kasprowy Wierch in the Tatra Mountains decrease during the spring melt in 2025?

Exact commands for acquisition/registration, planning, processing, assessment and report:

```bash
python -m eo_processing search --bbox 19.97 49.225 20.02 49.25 --interval 2025-03-01T00:00:00Z/2025-06-30T23:59:59Z --max-items 100 --out work/personal/search_results.json
python -m eo_processing acquire --config config/personal_acquisition.json --destination work/personal/inputs
python -m eo_processing init --database work/personal/catalogue.sqlite
python -m eo_processing register --database work/personal/catalogue.sqlite --bundle work/personal/inputs
python -m eo_processing plan --config config/personal_batch.json --out work/personal/batch.json
python -m eo_processing run --manifest work/personal/batch.json
python -m eo_processing assess --manifest work/personal/batch.json --minimum-valid-fraction 0.5
python -m eo_processing report --manifest work/personal/batch.json --out work/personal/report
```

Input bundle: manifest path, source item IDs, band list, checksums and where the retained subset files can be accessed:

Extension path/version, configuration paths and frozen manifests:

Repeat/reuse evidence and changed-request evidence:

Independent check, expected result, measured result and interpretation:

A strong decrease in snow area was expected between March and the end of April. The expected size of the change comes from the scene classification (SCL class 11) supplied with the images, which is produced by a different method.

| Snow area | 19 March | 28 April | Decrease |
|---|---:|---:|---:|
| Expected from SCL | 8.58 km² | 0.80 km² | 91% |
| Measured by `snow_extent` | 7.81 km² | 0.33 km² | 96% |

Both methods show the same direction and a similar size of change. The product finds less snow on both dates. SCL is a comparison, not ground truth.

The calculation itself was checked with `extensions/check_snow_pixels.py`, which repeats the equation on the raw band values. All 21 compared pixels gave the same NDSI and snow class as the saved maps, so the bands, calibration and equation are used correctly.

Scientific finding, usable coverage and a suspected false detection or limitation:

Core verification result:

Assistance used and how I verified it:

## Optional debugging clinic

Why the file existed even though the real attempt failed:

The product was calculated and written to a temporary GeoTIFF before the failure. The error came later, in `os.fsync`, before the file was published and the attempt recorded as succeeded. The existing file was therefore not a finished result.

My file mode correction, and why it preserves existing bytes:

The mode was changed from `rb` to `r+b`. Here `r` opens an existing file, `b` means binary and `+` adds permission to write, which Windows requires for the flush. This mode does not truncate the file. A mode starting with `w` would erase the raster on opening, even if the flush then worked.

Verification result, and why the main core still matches the release:

Before the change, `reproduce.py` failed with `OSError: [Errno 9] Bad file descriptor`. After the change it succeeded, and `check_fix.py` reported PASS: two successful flushes with all bytes unchanged. The core still matches the release because only `exercises/file_flush/publication.py` was edited.

Why the original runner correction needed new manifests while this exercise does not:

The hash of `runner.py` is part of the frozen request, so correcting it changed the request identity and required new manifests. The old manifests and failed attempts remain as history. The exercise file is not part of the processing code hash, so existing manifests stay valid.