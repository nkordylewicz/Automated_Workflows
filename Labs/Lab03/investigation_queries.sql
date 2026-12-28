-- Write your own diagnostic SQL for the five new tables.
-- One worked example follows. Add your case queries below it.
SELECT r.run_id,r.command,a.item_id,a.asset_key,s.aoi_key,d.status,d.stage,
       d.network_bytes,d.http_status,d.error_code,d.error_message
FROM download_attempts d JOIN runs r ON r.run_id=d.run_id
JOIN subset_requests s ON s.subset_id=d.subset_id
JOIN assets a ON a.asset_id=s.asset_id
ORDER BY d.started_at,d.attempt_id;

-- Section 4: saved paths, file hashes, latest location states, HTTP bytes vs file size.
-- Attempt bytes are aggregated per request in subqueries (not summed after joining the
-- one-to-many artifact_locations table), so extra locations cannot duplicate them.
SELECT a.asset_key, f.artifact_id, f.sha256, f.size_bytes,
       l.local_path, l.status AS location_status, l.checked_at,
       (SELECT COUNT(*) FROM download_attempts d WHERE d.subset_id=f.subset_id) AS attempts,
       (SELECT SUM(network_bytes) FROM download_attempts d WHERE d.subset_id=f.subset_id) AS http_bytes,
       ROUND(1.0*(SELECT SUM(network_bytes) FROM download_attempts d
                  WHERE d.subset_id=f.subset_id)/f.size_bytes,1) AS http_to_file_ratio
FROM artifacts f
JOIN subset_requests s USING(subset_id)
JOIN assets a USING(asset_id)
JOIN artifact_locations l USING(artifact_id)
ORDER BY a.asset_key, l.checked_at;

-- Case A: show failed band, partial success and the later recovery history.
-- Run on cases/network/state/catalogue.sqlite (before recovery: catalogue_before_recovery.sqlite).

-- A1. Failed run, failed band, failure stage and bytes received (all attempts, oldest first).
SELECT r.run_id, r.status AS run_status, a.asset_key, d.status, d.stage,
       d.network_bytes, d.http_status, d.error_code, d.error_message
FROM download_attempts d
JOIN runs r USING(run_id)
JOIN subset_requests s USING(subset_id)
JOIN assets a USING(asset_id)
ORDER BY d.started_at;

-- A2. Which band has an artifact and which has none (LEFT JOIN keeps the band without one).
SELECT a.asset_key, s.status AS request_status, s.latest_artifact_id,
       f.size_bytes, l.status AS location_status, l.local_path
FROM subset_requests s
JOIN assets a USING(asset_id)
LEFT JOIN artifacts f ON f.artifact_id=s.latest_artifact_id
LEFT JOIN artifact_locations l ON l.artifact_id=f.artifact_id
ORDER BY a.asset_key;

-- A3. An INNER JOIN to artifacts hides the failed attempt (1 row vs 2 with LEFT JOIN).
SELECT 'INNER JOIN artifacts' AS join_type, COUNT(*) AS attempts
FROM download_attempts d JOIN artifacts f ON f.artifact_id=d.artifact_id
UNION ALL
SELECT 'LEFT JOIN artifacts', COUNT(*)
FROM download_attempts d LEFT JOIN artifacts f ON f.artifact_id=d.artifact_id;

-- After recovery, re-run A1: the failed nir row is unchanged, followed by a reused red
-- attempt and a succeeded nir attempt from the recovery run.

-- Case B: show successful historical acquisition but current missing/corrupt location.
-- Run on cases/missing/state/catalogue.sqlite (before recovery: catalogue_before_recovery.sqlite).

-- B1. Attempt history: the historical success and the later operation that detected the loss.
SELECT r.run_id, r.command, r.status AS run_status, a.asset_key,
       d.status, d.stage, d.network_bytes, d.error_code, d.error_message, d.artifact_id
FROM download_attempts d
JOIN runs r USING(run_id)
JOIN subset_requests s USING(subset_id)
JOIN assets a USING(asset_id)
ORDER BY d.started_at;

-- B2. Bytes that existed (artifacts) vs their current availability (artifact_locations).
SELECT a.asset_key, s.status AS request_status, f.artifact_id, f.sha256, f.size_bytes,
       f.created_by_attempt_id, l.local_path, l.status AS location_status, l.checked_at
FROM subset_requests s
JOIN assets a USING(asset_id)
JOIN artifacts f ON f.artifact_id=s.latest_artifact_id
JOIN artifact_locations l ON l.artifact_id=f.artifact_id
ORDER BY a.asset_key;

-- After recovery, re-run B1 and B2: red gets a new succeeded attempt with the same
-- artifact_id (same SHA-256), the original success stays unchanged, and the red
-- location returns to 'available'.

-- AOI identity: show one source band with separate requests for two AOIs.
-- Run on state/catalogue.sqlite after acquiring config/alternate_aoi.json.
-- Each asset has two requests, and artifact_subset = subset_id proves each latest artifact
-- belongs to its own request (different AOI, shape and file).
SELECT a.asset_key, a.asset_id, s.subset_id, s.aoi_key,
       json_extract(s.aoi_json,'$.bbox') AS bbox, s.status, s.latest_artifact_id,
       f.subset_id AS artifact_subset, json_extract(f.raster_json,'$.shape') AS shape,
       f.size_bytes, l.local_path
FROM subset_requests s
JOIN assets a USING(asset_id)
JOIN artifacts f ON f.artifact_id=s.latest_artifact_id
JOIN artifact_locations l ON l.artifact_id=f.artifact_id
ORDER BY a.asset_key, s.aoi_key;

-- Number of AOI requests per source asset (2 each after the alternate acquisition).
SELECT a.asset_key, a.asset_id, COUNT(*) AS requests
FROM subset_requests s JOIN assets a USING(asset_id)
GROUP BY a.asset_id
ORDER BY a.asset_key;
