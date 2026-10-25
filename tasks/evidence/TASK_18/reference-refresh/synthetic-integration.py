#!/usr/bin/env python3
"""Retain a 57-slot SYNTHETIC controller/restart receipt. No HOL or build.

Usage: python3 -B synthetic-integration.py NEW_AGENT_FILES_DIRECTORY
This is not native qualification, a benchmark sample, or launch permission.
"""
import json
from pathlib import Path
import sys
from unittest import mock

import controller as c
import test_controller as t


def main():
    base = Path(sys.argv[1]).resolve()
    c.require('.agent-files' in base.parts, 'retained path required')
    base.mkdir(parents=True, exist_ok=False)
    config, value = t.config(base, {'slot-00': {'SPLIT': '1'}})
    value['policy']['hard_budget_seconds'] = 4200
    config.write_bytes(c.encode(value))
    root = base / 'epoch'
    c.prepare(config, root)
    result = c.run(root)
    c.require(len(result['raw_rows']) == len(result['rows']) == 57,
              'synthetic full57 coverage')
    c.require(all(row['status'] == 'complete' for row in result['raw_rows']),
              'synthetic child/validator failure')
    before = t.snapshot(root)
    before_hashes = {name: c.digest(data) for name, data in before.items()}
    with mock.patch.object(c.subprocess, 'Popen',
                           side_effect=AssertionError('restart launched')):
        restarted = c.run(root)
    c.require(restarted == result and t.snapshot(root) == before,
              'first receipts changed on restart')
    c.put(base / 'verification.json', dict(synthetic_only=True,
        native_launched=False, physical_slots=57, completed_rows=57,
        restart_launches=0, first_receipts_unchanged=True,
        controller_version=c.VERSION,
        tool_sha256={name: c.sha(c.HERE / name) for name in c.TOOLS},
        config_sha256=c.sha(config), first_receipt_hashes=before_hashes,
        checker_status=result['report']['status'],
        note='Synthetic wall-clock latency status is NOT a benchmark result.'))
    print(json.dumps(dict(synthetic_only=True, physical_slots=57,
        restart_launches=0, first_receipts_unchanged=True,
        retained=str(base)), sort_keys=True))


if __name__ == '__main__':
    main()
