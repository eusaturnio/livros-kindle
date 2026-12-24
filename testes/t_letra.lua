-- fotografa a janela Aa, o painel do alto e confere que cada opção muda a página
local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, G, S, N, T, L = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_google"), require("livros_sinc"), require("livros_avisos"), require("livros_tela"), require("livros_letra"); local UI = require("ui/uimanager")
local H = require("device").screen:getHeight() / (require("device").screen:getWidth() / 600)
X.roda(function()
    X.espera(1); X.fechaAvisos(); B.aj("leitura", B.objeto{}); B.aj("avisos", B.lista{}); if not G.ligado() then local p = G.comeca(); os.execute([[curl -s -d '{"aprovado":true}' localhost:9080/_estado >/dev/null]]); G.confere(p) end
    K.sinc(true); for _ = 1, 80 do X.espera(.25); if S.st == "ok" then break end end; X.espera(.5); X.fechaAvisos(); X.foto("60-inicio")
    X.diz("fontes", T.arquivo("Bookerly"), T.arquivo("Amazon Ember"), T.arquivo("Lixo"), T.arquivo("OpenDyslexic")); X.diz("avisos", #B.aj("avisos"), N.novos())
    N.poe("versao", "versao", "Atualização do Livros: 1.1.0", "Letra mais nítida, tela Aa e notificações"); N.poe("meta", "meta", "Meta batida!", "Você leu 21 páginas em 24/12.")
    X.toca(300, 30, "swipe", "south"); X.diz("painel", N.painel ~= nil); X.foto("61-painel"); X.toca(300, 700); X.diz("fechou", N.painel == nil)
    K.casa:abre{ t = "ajustes" }; X.foto("62-ajustes"); K.casa:volta()
    local id; for _, b in ipairs(D.todos()) do if b.title == "Dom Casmurro" then id = b.id end end; K.casa:le(id); X.espera(2.5); X.fechaAvisos(); X.foto("63-leitura"); local ui = require("apps/reader/readerui").instance
    X.toca(300, 420); X.foto("64-controles"); X.toca(518, 30); X.foto("65-aa-fonte"); local y = H - 334
    X.toca(75, y + 20); X.foto("66-aa-temas"); X.toca(340, y + 20); X.foto("67-aa-layout"); X.toca(472, y + 20); X.foto("68-aa-melhorias")
    X.toca(340, y + 20); X.toca(360, y + 48 + 33); X.espera(.5); X.foto("69-esquerda"); X.toca(500, y + 48 + 33); X.espera(.5); X.foto("70-centro"); X.toca(200, y + 48 + 33); X.espera(.5)
    for _, q in ipairs{ { "marg", 80 }, { "linha", 126 }, { "par", 172 }, { "pal", 218 }, { "let", 260 } } do local a = L.le()[q[1]]; X.toca(502, y + 48 + q[2]); X.espera(.4); X.toca(502, y + 48 + q[2]); X.espera(.4); X.diz(q[1], a, "→", L.le()[q[1]], "páginas", ui.document:getPageCount()) end
    X.foto("71-espacos"); X.toca(75, y + 20); X.toca(150, y + 180); X.espera(.6); X.foto("72-confortavel"); X.toca(207, y + 20); X.toca(110, y + 85); X.espera(.6); X.diz("fonte", L.le().fonte, ui.font.font_face); X.foto("73-bookerly")
    X.toca(300, 100); X.toca(300, 30, "swipe", "south"); X.diz("painel na leitura", N.painel ~= nil); X.foto("74-painel-leitura"); X.toca(300, 300, "swipe", "north"); X.diz("fechou", N.painel == nil)
    X.toca(300, 30, "swipe", "south"); X.toca(530, 90); X.espera(2); X.diz("ajustes a partir da leitura", K.casa ~= nil, K.M.pilha[1] and K.M.pilha[1].t); X.foto("75-ajustes")
end)
