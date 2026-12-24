#!/bin/bash
# ko.sh VERSAO roteiro.lua [segundos]: roda um roteiro dentro do KOReader, em 600x800
V=$1; export LIVROS_TESTE=$(realpath $2); T=${3:-120}; export KO_HOME=${KO_HOME:-/tmp/kh-$V}; unset KO_MULTIUSER
mkdir -p $KO_HOME/plugins/teste.koplugin; [ -n "$COPIA" ] && { [ -d $KO_HOME/plugins/livros.koplugin ] || cp -r /home/claude/livros-kindle/livros.koplugin $KO_HOME/plugins/; } || ln -sfn /home/claude/livros-kindle/livros.koplugin $KO_HOME/plugins/livros.koplugin
cat > $KO_HOME/plugins/teste.koplugin/main.lua <<'L'
local W = require("ui/widget/container/widgetcontainer"):extend{ name = "teste", is_doc_only = false }
function W:init()
    if _G.JA then return end _G.JA = true
    package.path = os.getenv("KO_HOME") .. "/plugins/livros.koplugin/?.lua;" .. package.path
    require("livros_rede").CA = "/tmp/c.pem"
    local N = require("ui/network/manager"); N.isConnected = function() return not _G.SEMREDE end; N.isOnline = N.isConnected; N.runWhenOnline = function(_, f) if not _G.SEMREDE then f() end end
    local G = require("livros_google"); G.OAUTH = "https://localhost:9443"; G.API = G.OAUTH .. "/drive/v3"; G.UP = G.OAUTH .. "/upload/drive/v3"
    local ok, A = pcall(require, "livros_atualiza"); if ok then A.API = G.OAUTH .. "/gh"; A.RAW = G.OAUTH .. "/gh/raw" end
    require("ui/uimanager"):scheduleIn(.5, function() local ok, e = xpcall(dofile, debug.traceback, os.getenv("LIVROS_TESTE")); if not ok then io.stderr:write("ERRO DO ROTEIRO ", tostring(e), "\n"); os.exit(1) end end)
end
return W
L
echo 'return { fullname = "teste", description = "" }' > $KO_HOME/plugins/teste.koplugin/_meta.lua
[ -f $KO_HOME/settings.reader.lua ] || echo 'return { ["quickstart_shown_version"] = 209912000000, ["language"]="pt_BR", ["color_rendering"]=false, ["home_dir"]="/tmp/vazio" }' > $KO_HOME/settings.reader.lua
mkdir -p /tmp/vazio; [ -f $KO_HOME/livros/google.json ] || { mkdir -p $KO_HOME/livros; echo '{"installed":{"client_id":"c","client_secret":"s"}}' > $KO_HOME/livros/google.json; }
cd /home/claude/ko/$V/lib/koreader; export EMULATE_READER_W=${W:-600} EMULATE_READER_H=${H:-800} EMULATE_READER_DPI=${DPI:-167} EMULATE_BW_SCREEN=1
timeout $T xvfb-run -a -s "-screen 0 1400x1800x24" ./reader.lua 2>&1
