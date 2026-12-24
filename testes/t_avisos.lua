-- avisos: livro novo, leitura em outro aparelho, acesso vencido; toque leva ao lugar certo
local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, G, S, N = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_google"), require("livros_sinc"), require("livros_avisos"); local UI = require("ui/uimanager")
local function sinc() K.sinc(true); X.espera(.3); for _ = 1, 80 do X.espera(.25); if not S.rodando then break end end return S.st end
local function lista() for _, a in ipairs(B.aj("avisos")) do X.diz("  aviso", a.k, "|", a.t, "|", a.x) end end
X.roda(function()
    X.espera(1); X.fechaAvisos(); if not G.ligado() then local p = G.comeca(); os.execute([[curl -s -d '{"aprovado":true}' localhost:9080/_estado >/dev/null]]); G.confere(p) end
    X.diz("sinc", sinc()); X.fechaAvisos(); B.aj("avisos", B.lista{}); os.execute("cd /home/claude/livros-kindle/testes && python3 avisos_app.py >/dev/null 2>&1"); X.diz("sinc", sinc()); X.fechaAvisos(); lista(); X.diz("não lidos", N.novos()); X.foto("80-ponto")
    X.toca(300, 30, "swipe", "south"); X.foto("81-avisos"); X.toca(300, 325); X.diz("tocou:", K.M.pilha[1] and D.livros[K.M.pilha[1].id].livro.title or K.M.aba, "restam", #B.aj("avisos")); K.casa:vai("inicio")
    X.diz("sincronizar pelo painel"); X.toca(300, 30, "swipe", "south"); X.toca(162, 95); X.espera(2.5); X.diz("estado", S.st, "painel aberto", N.painel ~= nil); X.toca(254, 95); X.espera(.6); X.diz("modo escuro", G_reader_settings:isTrue("night_mode")); X.foto("82-escuro"); X.toca(254, 95); X.espera(.6); X.diz("modo escuro", G_reader_settings:isTrue("night_mode")); X.toca(300, 760)
    -- na leitura: sincronizar envia o ponto, e um aviso leva de volta para a estante
    local id; for _, b in ipairs(D.todos()) do if b.title == "Dom Casmurro" then id = b.id end end; K.casa:le(id); X.espera(2.5); X.fechaAvisos(); X.toca(560, 400); X.espera(3); X.toca(300, 30, "swipe", "south"); X.toca(162, 95); X.espera(1.5); X.diz("falta enviar", S.mudou(id), "ainda lendo", require("livros_leitura").lendo())
    N.poe("novos", "novos", "Teste", "", id); if not N.painel then X.toca(300, 30, "swipe", "south") end X.foto("83-painel"); X.toca(300, 325); X.espera(2.5); X.diz("do livro para a aba:", K.casa ~= nil, K.M.pilha[1] and K.M.pilha[1].t)
end)
