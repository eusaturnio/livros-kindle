local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, S, L = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_sinc"), require("livros_livro"); local UI = require("ui/uimanager")
local function sinc() for _ = 1, 80 do X.espera(.25); if not S.rodando and S.st ~= "espera" and S.st ~= "sinc" then break end end return S.st .. " " .. S.passo end
local function por(t) for _, b in ipairs(D.todos()) do if b.title:find(t, 1, true) then return b.id end end end
X.roda(function()
    X.espera(1); X.fechaAvisos(); X.diz("sinc", sinc()); X.fechaAvisos()
    local id = por("Relatorio"); K.casa:le(id); X.espera(2); local R = require("apps/reader/readerui").instance; X.fechaAvisos(); X.diz("pdf página", R:getCurrentPage(), "marcas", #R.annotation.annotations); X.foto("30-pdf"); X.toca(300, 420); X.foto("31-pdf-controles"); X.toca(300, 200)
    X.toca(560, 420); X.espera(3); X.toca(150, 250, "hold"); X.toca(420, 280, "hold_pan"); X.toca(420, 280, "hold_release"); X.espera(.6); local w = UI:getTopmostVisibleWidget(); if w.partes then X.toca(100, w.partes[1][2] + 40) else X.diz("sem janela", w.name) end X.espera(.5); X.foto("32-pdf-marcado")
    X.toca(300, 420); X.toca(30, 30); X.espera(2); local b = D.livros[id].livro; X.diz("pdf pos", b.pos, "marcas", #b.marks, B.enc(b.marks[#b.marks]):sub(1, 260)); X.fechaAvisos()
    X.diz("sinc", sinc()); id = por("q"); for _, x in ipairs(D.todos()) do if x.kind == "imagens" then id = x.id end end K.casa:le(id); X.espera(2.5); X.fechaAvisos(); R = require("apps/reader/readerui").instance; X.diz("quadrinho", R:getCurrentPage(), "de", R.document:getPageCount()); X.toca(560, 420); X.espera(1); X.foto("33-cbz")
    for _ = 1, 5 do X.toca(560, 420); X.espera(.5) end; X.foto("34-fim"); local t = UI:getTopmostVisibleWidget(); X.diz("pergunta do fim", t.title); X.toca(300, 340); X.espera(2.5); X.diz("terminou", D.livros[id].livro.done, "nota", D.livros[id].livro.nota, "leituras", #D.livros[id].livro.reads, "na casa", K.casa ~= nil); X.foto("35-lido"); X.fechaAvisos(); X.diz("sinc", sinc())
end)
