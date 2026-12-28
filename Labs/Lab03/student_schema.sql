-- Lab 03: write ALL FIVE complete CREATE TABLE statements here.
-- Read SCHEMA_CONTRACT.md for column names, types and integrity requirements.
-- Supply assets, subset_requests, download_attempts, artifacts, artifact_locations.
-- Include your chosen primary/foreign keys, uniqueness rules and CHECK constraints.
-- Do not change or recreate the existing five Lab 02 tables.
-- Run python check_lab03.py, then init your archive after checks pass.


CREATE TABLE assets (
    asset_id        TEXT NOT NULL PRIMARY KEY,
    collection      TEXT NOT NULL,
    item_id         TEXT NOT NULL,
    asset_key       TEXT NOT NULL CHECK (asset_key IN ('red', 'nir')),
    source_url      TEXT NOT NULL CHECK (source_url LIKE 'http%://%'),
    metadata_json   TEXT NOT NULL CHECK (json_valid(metadata_json)),
    metadata_sha256 TEXT NOT NULL CHECK (length(metadata_sha256) = 64),
    created_at      TEXT NOT NULL,
    -- The same source metadata registered twice is one logical revision.
    UNIQUE (collection, item_id, asset_key, metadata_sha256),
    FOREIGN KEY (collection, item_id) REFERENCES scenes (collection, item_id)
);


CREATE TABLE subset_requests (
    subset_id          TEXT NOT NULL PRIMARY KEY,
    asset_id           TEXT NOT NULL REFERENCES assets (asset_id),
    aoi_key            TEXT NOT NULL CHECK (length(aoi_key) = 64),
    aoi_json           TEXT NOT NULL CHECK (json_valid(aoi_json)),
    recipe_version     TEXT NOT NULL CHECK (recipe_version <> ''),
    status             TEXT NOT NULL CHECK (status IN ('pending', 'ready', 'failed')),
    latest_artifact_id TEXT,
    updated_at         TEXT NOT NULL,
    -- Different AOIs/recipes of one band coexist; the same combination may not repeat.
    UNIQUE (asset_id, aoi_key, recipe_version),
    -- A ready request must point at a stored result.
    CHECK (status <> 'ready' OR latest_artifact_id IS NOT NULL),
    -- The latest artifact must belong to THIS request, not just exist somewhere.
    FOREIGN KEY (latest_artifact_id, subset_id)
        REFERENCES artifacts (artifact_id, subset_id)
);


-- Rows are history: a failed attempts stays failed when a later attempt succeeds. 
-- subset_id and run_id are therefore deliberately NOT unique here.
CREATE TABLE download_attempts (
    attempt_id    TEXT NOT NULL PRIMARY KEY,
    subset_id     TEXT NOT NULL REFERENCES subset_requests (subset_id),
    run_id        TEXT NOT NULL REFERENCES runs (run_id),
    status        TEXT NOT NULL
                  CHECK (status IN ('running', 'succeeded', 'reused', 'failed')),
    -- Stage is where the attempt was (or stopped). It is not restricted by CHECK so
    -- that new pipeline stages do not require a schema migration; status carries
    -- the lifecycle, stage/error_code/error_message explain failures.
    stage         TEXT NOT NULL CHECK (stage <> ''),
    started_at    TEXT NOT NULL,
    finished_at   TEXT,
    network_bytes INTEGER NOT NULL DEFAULT 0 CHECK (network_bytes >= 0),
    http_status   INTEGER CHECK (http_status IS NULL OR http_status BETWEEN 100 AND 599),
    artifact_id   TEXT,
    error_code    TEXT,
    error_message TEXT,
    -- Running rows have no finish time; terminal rows must have one.
    CHECK ((status = 'running') = (finished_at IS NULL)),
    CHECK (finished_at IS NULL OR finished_at >= started_at),
    -- Succeeded/reused attempts must identify the artifact they produced/verified.
    CHECK (status NOT IN ('succeeded', 'reused') OR artifact_id IS NOT NULL),
    -- A failure must be categorised (status says "failed", error_code says why).
    CHECK (status <> 'failed' OR error_code IS NOT NULL),
    -- Parent key for artifacts(created_by_attempt_id, subset_id).
    UNIQUE (attempt_id, subset_id),
    -- The result/inspected artifact must belong to the same request.
    FOREIGN KEY (artifact_id, subset_id)
        REFERENCES artifacts (artifact_id, subset_id)
);


CREATE TABLE artifacts (
    artifact_id           TEXT NOT NULL PRIMARY KEY,
    subset_id             TEXT NOT NULL REFERENCES subset_requests (subset_id),
    created_by_attempt_id TEXT NOT NULL,
    sha256                TEXT NOT NULL CHECK (length(sha256) = 64),
    size_bytes            INTEGER NOT NULL CHECK (size_bytes > 0),
    raster_json           TEXT NOT NULL CHECK (json_valid(raster_json)),
    created_at            TEXT NOT NULL,
    -- Identical bytes re-produced for the same request are the same artifact.
    UNIQUE (subset_id, sha256),
    -- Parent key for the two composite references into artifacts.
    UNIQUE (artifact_id, subset_id),
    -- The creating attempt must belong to the same request.
    FOREIGN KEY (created_by_attempt_id, subset_id)
        REFERENCES download_attempts (attempt_id, subset_id)
);


CREATE TABLE artifact_locations (
    location_id TEXT NOT NULL PRIMARY KEY,
    artifact_id TEXT NOT NULL REFERENCES artifacts (artifact_id),
    local_path  TEXT NOT NULL UNIQUE CHECK (local_path <> ''),
    status      TEXT NOT NULL CHECK (status IN ('available', 'missing', 'corrupt')),
    checked_at  TEXT NOT NULL
);


-- Indexes for diagnostic queries and foreign-key lookups.
CREATE INDEX idx_attempts_run     ON download_attempts (run_id);
CREATE INDEX idx_attempts_subset  ON download_attempts (subset_id, started_at);
CREATE INDEX idx_attempts_artifact ON download_attempts (artifact_id);
CREATE INDEX idx_artifacts_creator ON artifacts (created_by_attempt_id);
CREATE INDEX idx_locations_artifact ON artifact_locations (artifact_id);
CREATE INDEX idx_requests_latest  ON subset_requests (latest_artifact_id);