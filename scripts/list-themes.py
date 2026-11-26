#!/usr/bin/env python3
import json

from lunara_paths import load_themes

print(json.dumps(list(load_themes().values()), ensure_ascii=False))
