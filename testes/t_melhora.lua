-- os botões de Melhorias: desligar, zerar, guardar e reabrir
local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, G, S, L, T = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_google"), require("livros_sinc"), require("livros_letra"), require("livros_tela")
X.roda(function() X.espera(1); X.fechaAvisos(); if not G.ligado() then local p = G.comeca(); os.execute([[curl -s -d '{"aprovado":true}' localhost:9080/_estado >/dev/null]]); G.confere(p) end; K.sinc(true); for _ = 1, 80 do X.espera(.25); if not S.rodando then break end end X.fechaAvisos()
 local id; for _, b in ipairs(D.todos()) do if b.title == "Dom Casmurro" then id = b.id; b.pos = b.st[4]; b.started = true; b.done = false end end; K.casa:le(id); X.espera(2.5); X.fechaAvisos(); local ui = require("apps/reader/readerui").instance; L.aba = "melhora"; L.abre(ui); X.espera(.5); local y = T.altura() - 334 + 48; X.foto("m0")
 X.foto("m0")
 X.toca(520, y + 139); X.espera(.8); X.diz("traço", L.le().nitid, "no KOReader", ui.document.configurable.font_hinting); X.foto("m1"); X.toca(520, y + 189); X.espera(.8); X.diz("dividir", L.le().hif, ui.styletweak.book_style_tweak); X.foto("m2")
 X.toca(162, y + 86); X.espera(.6); X.diz("negrito", L.le().peso, "no KOReader", ui.document.configurable.font_base_weight)
 L.aba = "layout"; for _ = 1, 9 do X.toca(162, y + 80) end; X.toca(300, 100); L.abre(ui); X.espera(.4); for _ = 1, 9 do X.toca(162, y + 80) end; X.diz("margens", L.le().marg)
 -- o tema guardado também leva o que está desligado
 X.toca(75, y - 28); X.toca(512, y + 207); X.toca(210, y - 28); X.toca(570, y - 28); X.diz("tema salvo", tostring(B.aj("tema").nitid), tostring(B.aj("tema").hif), B.aj("tema").peso)
 X.toca(300, 580); X.toca(30, 30); X.espera(2.5); X.fechaAvisos(); K.casa:le(id); X.espera(2.5); X.fechaAvisos(); ui = require("apps/reader/readerui").instance; X.diz("reabriu", L.le().nitid, L.le().hif, L.le().peso, L.le().marg, "no KOReader", ui.document.configurable.font_hinting, ui.styletweak.book_style_tweak); X.foto("m3")
 L.aba = "melhora"; L.abre(ui); X.espera(.4); X.toca(390, y + 139); X.espera(.6); X.toca(390, y + 189); X.espera(.6); X.diz("religou", L.le().nitid, L.le().hif, ui.document.configurable.font_hinting); X.foto("m4")
end)
