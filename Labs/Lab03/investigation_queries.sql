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

-- Case B: show successful historical acquisition but current missing/corrupt location.

-- AOI identity: show one source band with separate requests for two AOIs.
