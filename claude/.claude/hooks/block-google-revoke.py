#!/usr/bin/env python3
"""PreToolUse hook: refuse any tool call that would hit a Google OAuth revoke endpoint.

Revoking one token cancels the whole grant for that OAuth client, which on
2026-12-10 killed morty's Drive backup token. Delete temporary tokens instead.
"""
import json
import re
import sys

REVOKE = re.compile(r'(oauth2\.googleapis\.com|accounts\.google\.com|www\.googleapis\.com)'
                    r'/(o/oauth2/|oauth2/v\d+/)?revoke', re.IGNORECASE)

try:
    payload = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
if REVOKE.search(json.dumps(payload.get('tool_input', {}))):
    print('Blocked: Google OAuth revoke cancels every token for that client, including '
          "morty's backup tokens. Delete the temporary token or config instead; if Angus "
          'wants access removed, point him at myaccount.google.com/permissions.', file=sys.stderr)
    sys.exit(2)
