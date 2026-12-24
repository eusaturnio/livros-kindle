-- Tela de descanso pelo caminho do KOReader, números por livro e quadro dos lidos do ano
local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, G, S, Desc, E = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_google"), require("livros_sinc"), require("livros_descanso"), require("livros_leitura"); local UI = require("ui/uimanager"); local SS = require("ui/screensaver"); local Tela = require("device").screen
local function por(t) for _, b in ipairs(D.todos()) do if b.title == t then return b.id, b end end end
local function dorme(n, ev) SS:setup(ev, ev and "Desligado"); X.diz(n, "tipo", SS.screensaver_type, "imagem nossa", SS.image ~= nil and SS.image_file == nil, SS.image and SS.image:getWidth() .. "x" .. SS.image:getHeight() or ""); local ok, e = pcall(SS.show, SS); if not ok then X.diz("ERRO", e) end X.espera(.3); X.foto(n); SS:close_widget(); if not SS.screensaver_widget then SS:cleanup() end X.espera(.3) end
X.roda(function()
    X.espera(1); X.fechaAvisos(); if not G.ligado() then local p = G.comeca(); os.execute([[curl -s -d '{"aprovado":true}' localhost:9080/_estado >/dev/null]]); G.confere(p) end
    K.sinc(true); for _ = 1, 80 do X.espera(.25); if not S.rodando then break end end; X.espera(.5); X.fechaAvisos()
    local dc, b = por("Dom Casmurro"); local nt = { ["Memórias Póstumas de Brás Cubas"] = 4.5, Iracema = 4, ["Quincas Borba"] = 5 }; for _, x in ipairs(D.todos()) do x.reads = B.lista{}; x.done = false end; X.foto("90-sem-lidos")
    por("Senhora"); local _, sn = por("Senhora"); sn.reads = B.lista{ B.agora() - 5e8 }; sn.done = true; K.casa:refaz(); X.foto("91-sem-nota"); for t, n in pairs(nt) do local _, x = por(t); x.reads = B.lista{ B.agora() - 1e9 }; x.done = true; x.nota = n end; K.casa:refaz(); X.foto("92-lidos"); X.diz("lidos no ano", #D.lidosDoAno(), D.lidosDoAno()[1].title)
    local ym = require("livros_tela").altura() - 54 - 14 - 158; X.toca(482, ym + 80); X.diz("toque no pódio:", K.M.pilha[1] and D.livros[K.M.pilha[1].id].livro.title); K.casa:vai("inicio"); X.espera(.3); X.toca(330, ym + 90); X.diz("toque no quadro:", K.M.pilha[1] and K.M.pilha[1].t); K.casa:volta(); K.casa:vai("inicio"); X.espera(.3); X.toca(100, ym + 110); X.diz("toque na meta:", UI:getTopmostVisibleWidget().name ~= "livros_casa"); X.fechaAvisos()
    K.casa:abre{ t = "ajustes" }; X.foto("93-ajustes"); K.casa:abre{ t = "descanso" }; X.espera(.3); X.diz("abriu", K.M.pilha[#K.M.pilha].t); X.foto("94-descanso"); X.diz("padrão", Desc.modo()); dorme("95-padrao")
    X.toca(110, 200); X.diz("escolheu", Desc.modo()); X.foto("96-escolhida"); X.toca(100, 560); X.espera(.3); X.diz("prévia", UI:getTopmostVisibleWidget().name); X.toca(300, 300); X.diz("fechou", UI:getTopmostVisibleWidget().name); dorme("97-capa")
    B.aj("descanso", "estat"); dorme("98-estat-antes"); dorme("99-desligar", "poweroff")
    -- lê de verdade por um tempo e dorme com o livro aberto
    K.casa:volta(); K.casa:volta(); b.pos = b.st[4]; b.started = true; b.done = false; b.opened = B.agora(); D.salva(dc); K.casa:le(dc); X.espera(2.5); X.fechaAvisos(); for _ = 1, 4 do X.toca(560, 400); X.espera(3) end
    X.diz("aberto", E.aberto() == dc); dorme("100-estat-lendo"); local r = D.ritmo(dc); X.diz("ritmo", r.hoje, r.porDia, r.dias, string.format("%.2f", r.min)); X.diz("continua lendo", E.lendo())
    -- vários dias de leitura, com contas conhecidas: 70 páginas em 5 dias = 14 por dia
    local q = D.rit[dc]; q.min = 252; q.de = os.date("%Y-%m-%d", os.time() - 4 * 86400); q.dias = B.objeto{ [os.date("%Y-%m-%d", os.time() - 4 * 86400)] = 40, [os.date("%Y-%m-%d", os.time() - 86400)] = 30 }; r = D.ritmo(dc); X.diz("conta", r.porDia, r.dias, "restam", D.conta(b) - D.paginaDe(b, b.pos)); dorme("101-estat-dias")
    B.aj("descansoMarcas", false); dorme("102-sem-marcas"); B.aj("descansoMarcas", true)
    -- leitura deitada: a imagem sai em pé e a página volta deitada
    require("apps/reader/readerui").instance:handleEvent(require("ui/event"):new("SetRotationMode", 1)); X.espera(1); X.diz("deitada", Tela:getWidth(), Tela:getHeight()); dorme("103-deitada"); X.diz("voltou deitada", Tela:getWidth(), Tela:getHeight()); require("apps/reader/readerui").instance:handleEvent(require("ui/event"):new("SetRotationMode", 0)); X.espera(1)
    E.sai(); X.espera(2.5); D.termina(b, 5); X.diz("terminou: contagem zerada", D.rit[dc] == nil); B.aj("descansoSem", "ko"); dorme("104-sem-livro"); B.aj("descansoSem", "ultimo")
end)
