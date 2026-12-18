#!/usr/bin/env python3
"""Read apksigner verify --verbose --print-certs output (legacy and new formats)."""
import re
import sys
from pathlib import Path

def fingerprint(report: str) -> str:
    counts = re.findall(r'^\s*Number of signers:\s*(\d+)\s*$', report, re.M)
    if counts != ['1']:
        raise ValueError('Expected exactly one verified APK signer')
    # New build tools use "V2 Signer:" (or V3/V3.1 etc); older tools use "Signer #1".
    matches = re.findall(
        r'^\s*(?:Signer\s+#(\d+)\s+|V\d+(?:\.\d+)?\s+Signer(?:\s+#(\d+))?:\s*)'
        r'certificate(?:\s+#1)?\s+SHA-256 digest:\s*([0-9a-fA-F:]{64,95})\s*$',
        report, re.M | re.I)
    if not matches or any((legacy or modern or '1') != '1' for legacy, modern, _ in matches):
        raise ValueError('Expected one verified APK signing certificate fingerprint')
    fingerprints = {value.replace(':', '').lower() for _, _, value in matches}
    if len(fingerprints) != 1 or not all(re.fullmatch(r'[0-9a-f]{64}', f) for f in fingerprints):
        raise ValueError('Signing certificate fingerprints do not agree')
    return next(iter(fingerprints))

if __name__ == '__main__':
    try:
        print(fingerprint(Path(sys.argv[1]).read_text()))
    except (ValueError, IndexError, OSError) as exc:
        sys.exit(str(exc))
