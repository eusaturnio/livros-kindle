-- a aba do livro com o livro que vira, a lista e os cards do Início e a estante de quatro
local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, C, T = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_capa"), require("livros_tela"); local UI = require("ui/uimanager"); local H = T.altura()
local function topo() return K.M.pilha[#K.M.pilha] or {} end
X.roda(function()
    X.espera(1); X.fechaAvisos(); B.aj("vista", "grade"); local time = require("ui/time")
    local function por(t) for i, d in pairs(D.livros) do if d.livro.title == t then return i, d.livro end end end
    local dc, b = por("Dom Casmurro"); local gu, g = por("O Guarani"); b.started = true; b.done = false; b.opened = B.agora(); b.pos = 0; while D.pct(b) < 59 do b.pos = b.pos + 50 end; b.gb = B.objeto{ pags = 256 }; g.gb = B.objeto{ pags = 312 }; g.started = false
    for _, t in ipairs{ "Dom Casmurro", "O Guarani", "Iracema", "Senhora", "Os Maias", "O Ateneu", "Quincas Borba" } do local _, q = por(t); q.pastas = B.lista{ "fav" } end
    for i = 0, 6 do D.bib.dias[os.date("%Y-%m-%d", os.time() - i * 86400)] = B.objeto{ n = ({ 14, 26, 20, 31, 9, 22, 24 })[i + 1], min = 9 } end
    for i, t in ipairs{ "Quincas Borba", "Memórias Póstumas de Brás Cubas", "Iracema" } do local _, q = por(t); q.reads = B.lista{ os.time() * 1000 }; q.done = true; q.nota = 5.5 - i / 2 end
    -- lista do Início
    K.casa:vai("inicio"); X.espera(.4); X.foto("160-inicio"); X.toca(150, 312); X.espera(.3); X.foto("161-escolha"); X.toca(100, 416); X.espera(.4); X.diz("fonte", B.aj("inicio_lista")); X.foto("162-favoritos"); X.dedo(480, 400, 120, 400, 8, .03); X.diz("segunda página", K.M.rec)
    K.casa.dimen = K.casa.dimen; X.toca(70, 400); X.espera(.4); X.diz("abre da lista", topo().t, #(topo().lista or {})); K.casa:volta(); X.espera(.3); X.toca(150, 312); X.espera(.3); X.toca(100, 466); X.espera(.4); X.diz("fonte", B.aj("inicio_lista"), "página", K.M.rec); X.foto("163-quero-vazio"); X.toca(150, 312); X.espera(.3); X.toca(500, 100); X.espera(.3); X.diz("fora só fecha", topo().t, B.aj("inicio_lista")); B.aj("inicio_lista", "recentes")
    -- cards
    K.casa:abre{ t = "cat", c = { "tela", "Tela" } }; X.espera(.3); X.foto("164-ajustes-tela"); K.casa:volta(); K.casa:abre{ t = "cards" }; X.espera(.3); X.foto("165-cards"); X.toca(440, 220); X.espera(.3); X.diz("tamanho", B.aj("cards_tam")); X.foto("166-cards-1x2"); X.toca(200, 420); X.diz("amostra não reage", topo().t); K.casa:volta(); X.espera(.3); X.foto("167-meta-larga")
    local yb = H - 54 - 14 - 12; X.toca(330, yb); X.espera(.3); X.diz("bolinha", K.M.card); X.foto("168-lidos-largo"); X.dedo(150, yb - 70, 480, yb - 70, 8, .03); X.diz("desliza de volta", K.M.card); X.dedo(480, yb - 70, 150, yb - 70, 8, .03); X.toca(200, yb - 70); X.espera(.3); X.diz("card abre", topo().t); K.casa:volta(); X.espera(.3)
    K.casa:abre{ t = "cards" }; X.espera(.3); X.toca(300, 130); X.espera(.3); X.diz("só", B.aj("cards")); X.foto("169-so-a-meta"); K.casa:volta(); X.espera(.3); X.foto("170-inicio-so-meta"); B.aj("cards", "lidos"); K.casa:refaz(); X.espera(.3); X.foto("171-inicio-so-lidos"); B.aj("cards", "dois"); B.aj("cards_tam", 1)
    -- estante
    K.casa:vai("estante"); X.espera(.4); X.foto("172-estante"); X.toca(370, 250); X.espera(.3); X.diz("toque na estante", topo().t); K.casa:volta(); X.espera(.2)
    -- aba do livro: balança, vira e volta
    local quadros, giros, p0 = 0, {}, C.palco; C.palco = function(p, i, t, w, h, f, gi, ...) if select(3, ...) then quadros = quadros + 1; giros[#giros + 1] = math.floor(gi * 100 + .5) / 100 end return p0(p, i, t, w, h, f, gi, ...) end
    K.casa:abre{ t = "ficha", id = dc, lista = { dc, gu } }; X.espera(.5); X.foto("173-aba"); X.espera(5); X.diz("balançou", quadros, table.concat(giros, " "), "parou", K.casa.vez == nil); quadros = 0; X.espera(1.5); X.diz("depois não mexe", quadros)
    quadros = 0; giros = {}; X.toca(300, 280); X.espera(.75); X.foto("174-virando"); X.espera(3); X.diz("virou", topo().verso, "quadros", quadros); X.foto("175-contracapa"); quadros = 0; X.toca(300, 280); X.espera(4); X.diz("desvirou", topo().verso, "quadros", quadros); X.foto("176-voltou")
    -- interrupções no meio do movimento
    X.toca(300, 280); X.espera(.5); K.casa:abre{ t = "info", id = dc }; X.espera(1.5); X.foto("177-info"); K.casa:volta(); X.espera(.5); X.diz("interrompida", topo().t, topo().virando, topo().giro); X.toca(300, 280); X.espera(3.5); X.diz("vira de novo", topo().verso); X.dedo(480, 700, 120, 700, 8, .03); X.espera(.4); X.diz("deslizar troca", D.livros[topo().id].livro.title, topo().verso); X.foto("178-novo"); X.espera(4)
    X.toca(300, 280); X.espera(.4); K.casa:vai("inicio"); X.espera(2.5); X.diz("saiu no meio", topo().t, K.M.aba); K.casa:abre{ t = "ficha", id = dc }; X.espera(.4); X.toca(126, 726); X.espera(.3); X.diz("marcações", topo().t); K.casa:volta(); X.espera(.2); X.toca(474, 726); X.espera(.3); X.diz("informações", topo().t); K.casa:volta(); X.espera(.2); X.toca(300, 726); X.espera(.3); X.diz("nota", UI:getTopmostVisibleWidget() ~= K.casa); UI:close(UI:getTopmostVisibleWidget()); X.espera(.3)
    -- movimento desligado, título comprido, sem sinopse e livro lido
    B.aj("mexe", false); quadros = 0; g.title = "Memórias muito compridas de um guarani que atravessou a serra inteira a pé"; g.desc = nil; K.casa:abre{ t = "ficha", id = gu }; X.espera(1.5); X.toca(300, 280); X.espera(.5); X.diz("sem movimento", quadros, topo().verso); X.foto("179-sem-sinopse"); X.toca(300, 280); X.espera(.4); X.foto("180-titulo-longo"); B.aj("mexe", true)
    g.desc = ("Uma sinopse bem comprida, com muitas palavras para encher a contracapa. "):rep(20); C.solta(); topo().verso = true; K.casa:refaz(); X.espera(.4); X.foto("181-sinopse-longa"); local qb = por("Quincas Borba"); K.casa:volta(); B.aj("mexe", false); K.casa:abre{ t = "ficha", id = qb }; X.espera(.4); X.foto("182-lido"); B.aj("mexe", true)
    -- tela de bloqueio com data longa; tempo de um quadro
    D.ritmo = function() return { min = 252, dias = 8, hoje = 0, porDia = D.conta(b) * .069 } end; D.semana = function() local o = {}; for i = 1, 7 do o[i] = { n = 100 * i, d = i } end return o, 4, math.floor(D.conta(b) * .59) end
    local BB = require("ffi/blitbuffer"); local bb = BB.new(T.px(600), T.px(T.altura()), BB.TYPE_BB8); bb:fill(T.BRANCO); require("livros_descanso").estat(T.novo(bb), dc); bb:writePNG("/tmp/fotos/183-bloqueio.png"); X.diz("falta", require("livros_descanso").falta(b))
    local a = time.now(); for i = 1, 10 do p0(T.novo(K.casa.img), dc, "59%", 600, 472, T.cor(0xDA), -.4 + i / 50, 156, 296, { 170, 150, 260, 282 }) end; X.diz("quadro em ms", math.floor(time.to_ms(time.now() - a) / 10) < 60)
end)
