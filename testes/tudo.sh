#!/bin/bash
# Tudo, nas duas versões do KOReader. Precisa do Drive de mentira e do aplicativo servidos, e de demo.py, prepara.py e mais.py já rodados.
cd "$(dirname "$0")"
for v in ${@:-v2026.07.1 v2025.04}; do curl -s -d '{"github":{}}' localhost:9080/_estado >/dev/null; echo "==== $v"; rm -rf /tmp/kh-$v
(cd /home/claude/ko/$v/lib/koreader; KO_HOME=/tmp/khj ./luajit /home/claude/livros-kindle/testes/junta.lua /home/claude/livros-kindle/livros.koplugin /tmp/casos.jsonl | tail -1)
r(){ ./ko.sh $v $1 ${2:-120} | grep -aE "»|ERRO DO|plugins/livros" | cut -c1-330; }
r t_letra.lua; r t_ler.lua; python3 t_app.py; r t_pdf.lua; r t_avisos.lua; r t_descanso.lua 150; r t_barra.lua 200; r t_melhora.lua; r t_ano.lua 200; r t_unidos.lua 200; r t_painel.lua; r t_livro.lua 170; r t_mapa.lua 200 | grep -a "trechos"; ./atualiza.sh $v | grep -aE "==|--|»" | cut -c1-120; done
