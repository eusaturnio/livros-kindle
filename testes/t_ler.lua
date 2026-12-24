local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, G, S, E, L = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_google"), require("livros_sinc"), require("livros_leitura"), require("livros_livro")
local function sinc() for _ = 1, 80 do X.espera(.25); if not S.rodando and (S.st == "ok" or S.st == "erro" or S.st == "fora") then break end end return S.st .. " " .. S.passo end
X.roda(function()
    X.espera(1); X.fechaAvisos(); if not G.ligado() then local p = G.comeca(); os.execute([[curl -s -d '{"aprovado":true}' localhost:9080/_estado >/dev/null]]); G.confere(p); K.sinc(true) end
    X.diz("sinc", sinc()); X.fechaAvisos(); local id; for _, b in ipairs(D.todos()) do if b.title == "Dom Casmurro" then id = b.id end end
    local b = D.livros[id].livro; b.pos = b.st[4]; b.started = true; b.done = false; b.opened = B.agora(); do local m = B.lista{}; for _, x in ipairs(b.marks) do if x.c ~= "azul" or B.v(x.nt) then m[#m + 1] = x end end b.marks = m end D.salva(id); X.diz("antes: pos", b.pos, "página", D.paginaDe(b, b.pos), "marcações", #b.marks)
    K.casa:le(id); X.espera(2); local R = require("apps/reader/readerui").instance; X.diz("aberto", R ~= nil, "casa fechada", K.casa == nil); X.fechaAvisos()
    local m = L.mapa(id); X.diz("topo da página", m:pos(R.document:getXPointer()), "fonte", R.font.font_face, "anotações", #R.annotation.annotations, "página do KOReader", R:getCurrentPage(), "de", R.document:getPageCount(), "rótulo", R.pagemap:getCurrentPageLabel(true))
    X.foto("20-leitura"); X.toca(300, 400); X.foto("21-controles"); X.toca(300, 200); X.espera(.3)
    X.toca(560, 400); X.espera(.5); X.toca(560, 400); X.espera(3); X.foto("22-mais-dois")
    X.diz("agora pos", b.pos, "página", D.paginaDe(b, b.pos), "páginas hoje", D.lido(B.dia()))
    -- marcar: segurar, arrastar e soltar
    X.toca(120, 300, "hold"); X.toca(400, 360, "hold_pan"); X.toca(400, 360, "hold_release"); X.espera(.5); X.foto("23-marcar"); X.diz("selecionado:", R.highlight.selected_text and R.highlight.selected_text.text)
    local w = require("ui/uimanager"):getTopmostVisibleWidget(); X.diz("janela", w.partes ~= nil); local y = w.partes[1][2]; X.toca(230, y + 40); X.espera(.5); X.foto("24-marcado")
    -- controles e janela Aa: letra maior e outra fonte
    X.toca(300, 640); local w2 = require("ui/uimanager"):getTopmostVisibleWidget(); X.diz("controles", w2.partes ~= nil and #w2.partes); X.toca(518, 30); local y0 = require("livros_tela").altura() - 334
    X.toca(502, y0 + 48 + 192); X.espera(.5); X.toca(110, y0 + 48 + 90); X.espera(.5); X.foto("25-letra"); X.diz("letra", R.document.configurable.font_size, R.font.font_face); X.toca(570, y0 + 20)
    X.espera(.5); X.toca(300, 400); X.toca(30, 30); X.espera(2.5); X.diz("voltou para casa", K.casa ~= nil, "leitor fechado", require("apps/reader/readerui").instance == nil)
    X.diz("sinc", sinc()); X.fechaAvisos(); X.foto("26-volta"); local n = D.livros[id].livro; local u = n.marks[#n.marks]; X.diz("marca nova", u.c, u.a, u.b, u.s); X.diz("texto confere", L.trecho(id, u.a, u.b) == u.s)
    B.gravaJson("/tmp/kindle.json", B.objeto{ id = id, livro = n, dias = D.bib.dias })
end)
