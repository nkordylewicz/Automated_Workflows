-- Keep the question, parameters, expected columns, empty-result interpretation and next check.
-- 1. Which expected members have never reached an application attempt?
-- Parameters: :batch_id (from batch.json).
-- Columns: member_id, planned_request_id, request_id (NULL until registered),
--          latest_state and latest_reason (NULL if never observed).
-- Joins on planned_request_id, because request_id is still NULL for work that never started.
-- Reused attempts do not count: they never ran the application.
-- Empty result: every member has had at least one real attempt (it does not mean they succeeded).
-- Next check: for listed members, read latest_reason (blocked input, active execution elsewhere).
-- Main workspace: before the first run it listed all 6 members with no observation;
-- after the run it returns nothing.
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
-- Write your query here.

-- 3. Which succeeded products have no location recorded as available?
-- Write your query here. Explain why this does not establish present filesystem state.

-- 4. Which members rely on old observations?
-- Write your query here. Bind :before and :batch_id; explain the timestamps used.
