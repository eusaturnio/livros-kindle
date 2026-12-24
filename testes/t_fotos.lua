local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, G, S = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_google"), require("livros_sinc"); local pre = os.getenv("PRE") or ""
local function por(t) for _, b in ipairs(D.todos()) do if b.title == t then return b.id end end end
local function f(n) X.fechaAvisos(); X.espera(.15); X.foto(pre .. n); local t = os.clock(); K.casa:pinta(); X.diz(n, string.format("%.0f ms", (os.clock() - t) * 1000)) end
X.roda(function()
    X.espera(1); X.fechaAvisos(); local c = G._cred or G.credencial(); if pre == "" then local g = G.credencial; G.credencial = function() end; K.casa:abre{ t = "google" }; f("00-credencial"); K.casa:volta(); G.credencial = g end
    if not G.ligado() then local p = G.comeca(); os.execute([[curl -s -d '{"aprovado":true}' localhost:9080/_estado >/dev/null]]); G.confere(p) end; B.aj("vista", "estante"); K.sinc(true); for _ = 1, 80 do X.espera(.25); if S.st == "ok" then break end end; X.espera(.5)
    local dc = por("Dom Casmurro"); f("01-inicio"); K.casa:vai("estante"); K.M.foco = 5; K.casa:refaz(); f("02-estante"); B.aj("vista", "grade"); K.casa:refaz(); f("03-grade"); K.casa:vai("quero"); f("04-quero"); K.casa:vai("autores"); f("05-autores"); K.casa:vai("buscar"); K.M.q = "machado"; K.casa:procura(); f("06-buscar"); K.casa:vai("inicio")
    K.casa:ficha(dc); f("07-aba"); K.casa:abre{ t = "info", id = dc }; f("08-info"); K.casa:volta(); K.casa:abre{ t = "marcas", id = dc }; f("09-marcas"); K.casa:volta(); K.casa:volta(); K.casa:abre{ t = "ajustes" }; f("10-ajustes"); K.casa:volta(); K.casa:le(dc); X.espera(2.5); X.fechaAvisos(); X.foto(pre .. "11-leitura"); X.toca(300, 420); X.foto(pre .. "12-controles"); X.toca(300, 200)
end)
