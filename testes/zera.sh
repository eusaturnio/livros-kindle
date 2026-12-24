#!/bin/bash
# Drive de mentira e aplicativo do zero, com os livros de exemplo
cd "$(dirname "$0")"; pkill -f drive_falso.py; rm -rf /tmp/perfil /tmp/perfil2; sleep .5; setsid python3 drive_falso.py >/tmp/drive.log 2>&1 & sleep 1.5
curl -s -o /dev/null localhost:8123 || (cd /home/claude/repos/livros; setsid python3 -m http.server 8123 >/dev/null 2>&1 &); sleep 1; cd "$(dirname "$0")"; for s in demo prepara mais; do python3 $s.py | tail -1; done
