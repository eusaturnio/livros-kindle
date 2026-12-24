#!/bin/bash
# Ensaia atualizações numa cópia: normal, arquivo corrompido, versão que não abre e versão que trava
cd "$(dirname "$0")"; export KO_HOME=/tmp/kh-atu COPIA=1; rm -rf $KO_HOME; V=${1:-v2026.07.1}
r(){ ./ko.sh $V t_atu.lua 40 | grep -E "»|Livros:|ERRO|rror " | grep -v XDG | cut -c1-200; }
pub(){ echo; echo "== $1"; python3 github_falso.py $1; }
pub estragada; r; pub nova; r; SO=1 r; pub quebrada; r; echo "-- reinício"; SO=1 r; SO=1 r; echo "-- oferece de novo?"; MODO=sozinho r; pub trava; r; for i in 1 2 3; do echo "-- reinício $i"; SO=1 r; done; ls $KO_HOME/plugins
