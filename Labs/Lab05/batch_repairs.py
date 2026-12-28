"""These functions run, but their decisions need repair. Read SCHEMA_CONTRACT.md."""

STATES = ('ready', 'complete', 'blocked', 'unresolved', 'failed')
VERIFICATION_FLAGS = ('catalogue_link_verified', 'grid_verified', 'provenance_verified')

def classify_member(context):
    """Return the member's state and reason, checking decisions in contract order."""
    # 1. An attempt still recorded as running needs attention even if an older result exists.
    if context['active_attempt']:
        return {'state': 'unresolved',
                'reason': 'An attempt is still recorded as running; establish whether it stopped, then reconcile'}
    # 2. A verified output stays usable even if inputs moved or the budget is used up.
    if context['verified_result']:
        return {'state': 'complete', 'reason': 'Output verified: catalogue link, bytes, grid and provenance tags'}
    # 3. Evidence about the inputs comes before execution eligibility.
    if context['validation_error']:
        return {'state': 'failed', 'reason': 'Input validation failed: ' + str(context['validation_error'])}
    if context['missing_inputs']:
        return {'state': 'blocked',
                'reason': 'Missing input bytes for role(s): ' + ', '.join(context['missing_inputs'])}
    # 4. The budget counts non reused attempts across all batches and restarts.
    if context['attempts_used'] >= context['max_attempts']:
        return {'state': 'failed',
                'reason': f"Attempt budget exhausted ({context['attempts_used']} of {context['max_attempts']})"}
    # 5. An ordinary application failure needs investigation, not a blind retry.
    last = context['last_attempt']
    if last and last['status'] == 'failed':
        return {'state': 'failed',
                'reason': f"Last attempt failed ({last.get('error_code')}); investigate before retrying"}
    if last and last['status'] == 'interrupted':
        return {'state': 'ready', 'reason': 'Reconciled interruption; retry within the remaining budget'}
    if last:
        return {'state': 'ready', 'reason': 'No verified output for an earlier attempt; recover within the budget'}
    return {'state': 'ready', 'reason': 'Inputs verified and budget available; launch the job'}

def _nonempty_text(value):
    return isinstance(value, str) and bool(value.strip())

def _positive_int(value):
    return isinstance(value, int) and not isinstance(value, bool) and value > 0

def verify_result(member, evidence):
    """Accept only complete evidence that this exact request's output has the recorded bytes."""
    if evidence.get('request_id') != member['request_id']:
        return False
    if not (_nonempty_text(evidence.get('attempt_id')) and _nonempty_text(evidence.get('artifact_id'))):
        return False
    size, actual_size = evidence.get('size_bytes'), evidence.get('actual_size_bytes')
    if not (_positive_int(size) and actual_size == size):
        return False
    sha, actual_sha = evidence.get('sha256'), evidence.get('actual_sha256')
    if not (isinstance(sha, str) and len(sha) == 64 and actual_sha == sha):
        return False
    # Missing flags must not pass: require an explicit True for each verification.
    return all(evidence.get(flag) is True for flag in VERIFICATION_FLAGS)

def summarize_batch(rows):
    """Count each expected member once, using its newest observation (-1/None = unobserved)."""
    latest = {}
    for row in rows:
        member = row['member_id']
        if member not in latest or row['observation_id'] > latest[member]['observation_id']:
            latest[member] = row
    counts = {s: 0 for s in (*STATES, 'unobserved')}
    members = {s: [] for s in counts}
    for member, row in latest.items():
        state = row['state'] if row['state'] is not None else 'unobserved'
        if state not in counts:
            raise ValueError(f'Unknown observation state for {member}: {state!r}')
        counts[state] += 1
        members[state].append(member)
    for ids in members.values():
        ids.sort()
    return {'expected': len(latest), 'counts': counts, 'members': members}
