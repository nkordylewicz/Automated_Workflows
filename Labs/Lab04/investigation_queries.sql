-- Write and retain your diagnostic queries here. Use the notebook questions.
-- Enable enforcement when opening your own SQLite session:
PRAGMA foreign_keys = ON;

-- Q1. List requests with their number of attempts, grouped by outcome.
SELECT r.request_id, r.stage, a.status, count(*) AS attempts,
       min(a.started_at) AS first_started, max(a.started_at) AS last_started
FROM processing_requests r
JOIN processing_attempts a ON a.request_id = r.request_id
GROUP BY r.request_id, a.status
ORDER BY r.request_id, a.status;

-- Q2. Starting from an NDVI artifact ID, find its successful producing attempt,
-- normalized request, each input role, original Lab 3 subset, scene, band and AOI.
-- :artifact_id is the NDVI output, e.g. output-ce4e6aa562c31baa832cb95891e623e877478fa55ac36ca40c9d7cc11fb36f9c
-- (sqlite3 shell: .param set :artifact_id 'output-...'). One row per input role.
SELECT o.artifact_id AS ndvi_artifact_id, a.attempt_id AS producing_attempt_id,
       a.finished_at, r.request_id, r.fingerprint,
       json_extract(r.normalized_json, '$.settings.scaling') AS scaling,
       i.role, pa.artifact_id AS input_artifact_id, pa.sha256 AS input_sha256,
       f.artifact_id AS lab3_artifact_id, s.subset_id, s.aoi_json, s.recipe_version,
       sc.collection, sc.item_id, sc.acquired_at, sc.cloud_cover,
       ast.asset_key AS band, ast.source_url,
       r.normalized_json
FROM processing_outputs o
JOIN processing_attempts a ON a.attempt_id = o.attempt_id AND a.status = 'succeeded'
JOIN processing_requests r ON r.request_id = a.request_id
JOIN processing_inputs i ON i.request_id = r.request_id
JOIN processing_artifacts pa ON pa.artifact_id = i.artifact_id
JOIN artifacts f ON f.artifact_id = pa.source_artifact_id
JOIN subset_requests s ON s.subset_id = f.subset_id
JOIN assets ast ON ast.asset_id = s.asset_id
JOIN scenes sc ON sc.collection = ast.collection AND sc.item_id = ast.item_id
WHERE o.artifact_id = :artifact_id AND o.role = 'ndvi'
ORDER BY i.role DESC;

-- Q3. Find failed/interrupted attempts with stage and error; retain recovery rows.
-- Q3a: every attempt of any request that has a failure or interruption, in order,
-- so the later recovery attempts appear next to the preserved failure.
SELECT a.request_id, a.attempt_id, a.status, a.stage, a.started_at, a.finished_at,
       a.error_code, a.error_message, a.reused_from_attempt_id
FROM processing_attempts a
WHERE a.request_id IN (SELECT request_id FROM processing_attempts
                       WHERE status IN ('failed', 'interrupted'))
ORDER BY a.request_id, a.started_at;

-- Q3b: for failed/interrupted attempts, which input role has no available location.
SELECT a.attempt_id, a.status, a.stage, a.error_code, i.role, i.artifact_id,
       l.local_path, l.status AS location_status, l.checked_at
FROM processing_attempts a
JOIN processing_inputs i ON i.request_id = a.request_id
JOIN processing_artifact_locations l ON l.artifact_id = i.artifact_id
WHERE a.status IN ('failed', 'interrupted')
ORDER BY a.started_at, i.role;

-- Q4. Find succeeded attempts whose returned artifact has no available location.
-- Explain why SQL alone cannot prove current filesystem availability.
-- Location status is only the result of the last check (checked_at); a file can be
-- deleted or changed afterwards without SQLite noticing. Only re-hashing the file
-- (as verified_location() does before use) shows its current state.
SELECT a.attempt_id, a.request_id, o.artifact_id, a.finished_at,
       (SELECT group_concat(l.status || ' @ ' || l.checked_at, '; ')
        FROM processing_artifact_locations l WHERE l.artifact_id = o.artifact_id) AS locations
FROM processing_attempts a
JOIN processing_outputs o ON o.attempt_id = a.attempt_id
WHERE a.status = 'succeeded'
  AND NOT EXISTS (SELECT 1 FROM processing_artifact_locations l
                  WHERE l.artifact_id = o.artifact_id AND l.status = 'available')
ORDER BY a.finished_at;

-- Q5. Find running attempts and inspect temp/final path, receipt and output links.
-- A running row is not proof of a live process: check the files and the process separately.
SELECT a.attempt_id, a.request_id, a.status, a.stage, a.started_at, a.finished_at,
       a.temp_path, a.final_path,
       json_extract(a.receipt_json, '$.sha256') AS receipt_sha256,
       json_extract(a.receipt_json, '$.validation.valid_fraction') AS receipt_valid_fraction,
       (SELECT count(*) FROM processing_outputs o WHERE o.attempt_id = a.attempt_id) AS output_links
FROM processing_attempts a
WHERE a.status = 'running'
ORDER BY a.started_at;

-- Q6. Compare original calibration metadata with the reviewed configuration.
-- Original values stay in the input raster_json; the interpretation used is in the request.
SELECT r.request_id, i.role, pa.sha256,
       json_extract(pa.raster_json, '$.scale') AS original_scale,
       json_extract(pa.raster_json, '$.offset') AS original_offset,
       json_extract(r.normalized_json, '$.settings.scaling') AS scaling,
       json_extract(r.normalized_json, '$.settings.calibration.' || i.role || '.scale') AS reviewed_scale,
       json_extract(r.normalized_json, '$.settings.calibration.' || i.role || '.offset') AS reviewed_offset,
       json_extract(r.normalized_json, '$.settings.calibration.' || i.role || '.sha256') = pa.sha256 AS review_matches_file,
       json_extract(r.normalized_json, '$.settings.calibration.' || i.role || '.evidence') AS evidence
FROM processing_requests r
JOIN processing_inputs i ON i.request_id = r.request_id
JOIN processing_artifacts pa ON pa.artifact_id = i.artifact_id
ORDER BY r.request_id, i.role DESC;
