#!/usr/bin/env python3
"""Write a portable SHA256SUMS entry for a release artifact."""

from __future__ import annotations

import argparse
import hashlib
from pathlib import Path


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("artifact", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()

    digest = hashlib.sha256(args.artifact.read_bytes()).hexdigest()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(f"{digest}  {args.artifact.name}\n")
