#!/bin/sh

printf '%s\n' "$PAM_USER" "$PAM_SERVICE" "$PAM_TYPE" "$1" | jq -cRn '{ a:"pam", u:input, s:input, t:input, o:input }' | timeout 3 websocat -1 ws://localhost:8094
exit 0
