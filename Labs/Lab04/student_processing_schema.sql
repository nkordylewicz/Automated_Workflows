-- Lab 04: write all six new CREATE TABLE statements here.
-- Use SCHEMA_CONTRACT.md. Keep the existing Lab 3 tables.
-- IDs and checksums are supplied by Python. Do not DROP existing tables.

-- One identified byte sequence (imported input or derived output) with its interpretation.
-- Inputs link back to exactly one Lab 3 artifact; derived outputs leave source_artifact_id NULL.
CREATE TABLE processing_artifacts (
 artifact_id TEXT PRIMARY KEY NOT NULL,
 source_artifact_id TEXT UNIQUE REFERENCES artifacts(artifact_id),
 sha256 TEXT NOT NULL CHECK(length(sha256)=64 AND sha256 NOT GLOB '*[^0-9a-f]*'),
 size_bytes INTEGER NOT NULL CHECK(size_bytes>0),
 raster_json TEXT NOT NULL CHECK(json_valid(raster_json)),
 lineage_json TEXT NOT NULL CHECK(json_valid(lineage_json)),
 created_at TEXT NOT NULL
);

-- One current known path for an artifact. A path is not proof of availability.
CREATE TABLE processing_artifact_locations (
 location_id TEXT PRIMARY KEY NOT NULL,
 artifact_id TEXT NOT NULL REFERENCES processing_artifacts(artifact_id),
 local_path TEXT NOT NULL UNIQUE CHECK(length(local_path)>0),
 status TEXT NOT NULL CHECK(status IN ('available','missing','corrupt')),
 checked_at TEXT NOT NULL
);

-- One specified calculation under the declared equivalence policy.
CREATE TABLE processing_requests (
 request_id TEXT PRIMARY KEY NOT NULL,
 fingerprint TEXT NOT NULL UNIQUE CHECK(length(fingerprint)=64 AND fingerprint NOT GLOB '*[^0-9a-f]*'),
 stage TEXT NOT NULL CHECK(length(stage)>0),
 normalized_json TEXT NOT NULL CHECK(json_valid(normalized_json)),
 created_at TEXT NOT NULL
);

-- An artifact filling one named role in a request.
CREATE TABLE processing_inputs (
 request_id TEXT NOT NULL REFERENCES processing_requests(request_id),
 role TEXT NOT NULL CHECK(length(role)>0),
 artifact_id TEXT NOT NULL REFERENCES processing_artifacts(artifact_id),
 PRIMARY KEY(request_id,role)
);

-- One invocation trying to satisfy a request.
CREATE TABLE processing_attempts (
 attempt_id TEXT PRIMARY KEY NOT NULL,
 request_id TEXT NOT NULL REFERENCES processing_requests(request_id),
 status TEXT NOT NULL CHECK(status IN ('running','succeeded','failed','interrupted','reused')),
 stage TEXT NOT NULL CHECK(length(stage)>0),
 started_at TEXT NOT NULL,
 finished_at TEXT,
 environment_json TEXT NOT NULL CHECK(json_valid(environment_json)),
 original_config TEXT NOT NULL,
 resolved_config_json TEXT NOT NULL CHECK(json_valid(resolved_config_json)),
 temp_path TEXT NOT NULL UNIQUE,
 final_path TEXT NOT NULL UNIQUE,
 log_path TEXT NOT NULL UNIQUE,
 receipt_json TEXT CHECK(receipt_json IS NULL OR json_valid(receipt_json)),
 error_code TEXT,
 error_message TEXT,
 reused_from_attempt_id TEXT,
 -- Running rows have no finish time; every terminal status has one.
 CHECK((status='running') = (finished_at IS NULL)),
 -- A success must carry its pre-rename validation receipt.
 CHECK(status<>'succeeded' OR receipt_json IS NOT NULL),
 -- Failures and interruptions must say why.
 CHECK(status NOT IN ('failed','interrupted') OR (error_code IS NOT NULL AND length(error_code)>0)),
 -- Only reused rows point to a producing attempt, and never to themselves.
 CHECK((status='reused') = (reused_from_attempt_id IS NOT NULL)),
 CHECK(reused_from_attempt_id IS NULL OR reused_from_attempt_id<>attempt_id),
 -- Parent key for the same-request reuse reference below.
 UNIQUE(attempt_id,request_id),
 FOREIGN KEY(reused_from_attempt_id,request_id) REFERENCES processing_attempts(attempt_id,request_id)
);

-- An artifact returned by one attempt under one output role.
CREATE TABLE processing_outputs (
 attempt_id TEXT NOT NULL REFERENCES processing_attempts(attempt_id),
 role TEXT NOT NULL CHECK(length(role)>0),
 artifact_id TEXT NOT NULL REFERENCES processing_artifacts(artifact_id),
 PRIMARY KEY(attempt_id,role)
);

CREATE INDEX processing_locations_artifact ON processing_artifact_locations(artifact_id);
CREATE INDEX processing_inputs_artifact ON processing_inputs(artifact_id);
CREATE INDEX processing_attempts_request ON processing_attempts(request_id,status);
CREATE INDEX processing_attempts_reused ON processing_attempts(reused_from_attempt_id);
CREATE INDEX processing_outputs_artifact ON processing_outputs(artifact_id);
