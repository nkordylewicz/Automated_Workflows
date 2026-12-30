-- Keep the question, parameters, expected columns, empty-result interpretation and next check.
-- 1. Which expected members have never reached an application attempt?
-- Parameters: :batch_id
-- Columns: member_id, planned_request_id, request_id, latest_state, latest_reason
-- Empty result: every member had an attempt
-- Next check: latest_reason of the listed members
SELECT m.member_id, m.planned_request_id, m.request_id,
       (SELECT o.state FROM batch_observations o
        WHERE o.batch_id = m.batch_id AND o.member_id = m.member_id
        ORDER BY o.observation_id DESC LIMIT 1) AS latest_state,
       (SELECT o.reason FROM batch_observations o
        WHERE o.batch_id = m.batch_id AND o.member_id = m.member_id
        ORDER BY o.observation_id DESC LIMIT 1) AS latest_reason
FROM batch_members m
WHERE m.batch_id = :batch_id
  AND NOT EXISTS (SELECT 1 FROM processing_attempts a
                  WHERE a.request_id = m.planned_request_id AND a.status <> 'reused')
ORDER BY m.member_id;

-- 2. Which request failed or stopped and later produced a verified result?
-- Parameters: :batch_id
-- Columns: member_id, request_id, stopped_attempt_id, stopped_status, stopped_error,
--          stopped_finished_at, producing_attempt_id, produced_at, ndvi_artifact_id, verified_at
-- Empty result: no recovered failure or interruption
-- Next check: members still blocked or unresolved
SELECT m.member_id, bad.request_id,
       bad.attempt_id AS stopped_attempt_id, bad.status AS stopped_status,
       bad.error_code AS stopped_error, bad.finished_at AS stopped_finished_at,
       good.attempt_id AS producing_attempt_id, good.finished_at AS produced_at,
       o.artifact_id AS ndvi_artifact_id,
       (SELECT max(ob.observed_at) FROM batch_observations ob
        WHERE ob.attempt_id = good.attempt_id AND ob.state = 'complete') AS verified_at
FROM batch_members m
JOIN processing_attempts bad ON bad.request_id = m.planned_request_id
JOIN processing_attempts good ON good.request_id = bad.request_id
     AND good.status = 'succeeded' AND good.started_at > bad.started_at
JOIN processing_outputs o ON o.attempt_id = good.attempt_id AND o.role = 'ndvi'
WHERE m.batch_id = :batch_id
  AND bad.status IN ('failed', 'interrupted')
  AND EXISTS (SELECT 1 FROM batch_observations ob
              WHERE ob.attempt_id = good.attempt_id AND ob.state = 'complete')
ORDER BY m.member_id, bad.started_at;

-- 3. Which succeeded products have no location recorded as available?
-- Parameters: :batch_id
-- Columns: member_id, request_id, attempt_id, artifact_id, locations
-- Empty result: every succeeded product has at least one location recorded as available
-- Next check: run refresh, then recover the listed members if the files are really gone
-- Why this is not the present filesystem state: a location status is only the result of
-- the last check at checked_at. A file can be deleted or restored afterwards without the
-- database noticing; only a new check (refresh or run) looks at the actual files.
SELECT m.member_id, a.request_id, a.attempt_id, o.artifact_id,
       (SELECT group_concat(l.status || ' at ' || l.checked_at, '; ')
        FROM processing_artifact_locations l WHERE l.artifact_id = o.artifact_id) AS locations
FROM batch_members m
JOIN processing_attempts a ON a.request_id = m.planned_request_id AND a.status = 'succeeded'
JOIN processing_outputs o ON o.attempt_id = a.attempt_id AND o.role = 'ndvi'
WHERE m.batch_id = :batch_id
  AND NOT EXISTS (SELECT 1 FROM processing_artifact_locations l
                  WHERE l.artifact_id = o.artifact_id AND l.status = 'available')
ORDER BY m.member_id;

-- 4. Which members rely on old observations?
-- Parameters: :batch_id, :before (UTC time, e.g. 2026-12-30T10:00:00Z)
-- Columns: member_id, observation_id, state, observed_at (NULL = never observed)
-- Empty result: every member has an observation from :before or later
-- Next check: run refresh or plan before trusting the listed states
-- Timestamps used: observed_at of each member's newest observation, i.e. when the
-- coordinator recorded it, in UTC ISO-8601 text, so it compares correctly with :before.
-- Not the report generation time and not the location checked_at.
SELECT m.member_id, o.observation_id, o.state, o.observed_at
FROM batch_members m
LEFT JOIN batch_observations o
       ON o.observation_id = (SELECT max(x.observation_id) FROM batch_observations x
                              WHERE x.batch_id = m.batch_id AND x.member_id = m.member_id)
WHERE m.batch_id = :batch_id
  AND (o.observed_at IS NULL OR o.observed_at < :before)
ORDER BY m.member_id;
