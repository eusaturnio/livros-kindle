--[[ Livros no Kindle: as telas. Início, Estante, Quero ler, Autores, Buscar, a aba do livro, informações, marcações, Drive e ajustes. ]]
local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local Device = require("device")
local Event = require("ui/event")
local InputDialog = require("ui/widget/inputdialog")
local NetworkMgr = require("ui/network/manager")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local A = require("livros_atualiza")
local B = require("livros_base")
local C = require("livros_capa")
local D = require("livros_dados")
local E = require("livros_leitura")
local G = require("livros_google")
local L = require("livros_livro")
local N = require("livros_avisos")
local Geom = require("ui/geometry")
local Desc = require("livros_descanso")
local Letra = require("livros_letra")
local R = require("livros_rede")
local S = require("livros_sinc")
local T = require("livros_tela")
local V = B.v

local ABAS = { { "inicio", "Início", "home" }, { "estante", "Estante", "shelf" }, { "quero", "Quero ler", "mark" }, { "autores", "Autores", "user" }, { "buscar", "Buscar", "search" } }
local ORD = { { "recentes", "Adicionados há pouco" }, { "lidos", "Mais lidos por mim" }, { "nota", "Minha nota" }, { "publico", "Nota do público" }, { "titulo", "Título, de A a Z" } }
-- o que continua como estava quando a tela é reaberta depois da leitura
local M = { aba = "inicio", pilha = {}, rec = 1, foco = 1, pag = {}, st = "", pasta = "quero", q = "", qk = "tudo" }
local Casa = T.Janela:extend{ name = "livros_casa" }
local K = { M = M }

local function autor(b) return V(b.author) or "Autor desconhecido" end
local function cheia(t) return type(t) == "table" and #t or 0 end
local function capa(p, id, x, y, w, f, s) C.poe(p, id, x, y, w); if f then p:zona(x, y, w, w * 1.5, f, s) end end
local function carga() local ok, pw = pcall(function() return Device:getPowerDevice():getCapacity() end); return ok and pw or nil end
local function pub(b) return V(b.pub) and V(b.pub.avg) end
local function junta(...) local t = {}; for i = 1, select("#", ...) do local v = select(i, ...); if v then t[#t + 1] = v end end return table.concat(t, " · ") end
local function campo(titulo, valor, dica, tipo, ok) local d; d = InputDialog:new{ title = titulo, input = valor or "", input_hint = dica, input_type = tipo, buttons = { { { text = "Cancelar", id = "close", callback = function() UIManager:close(d) end }, { text = "OK", is_enter_default = true, callback = function() local v = d:getInputText(); UIManager:close(d); ok(v) end } } } }; UIManager:show(d); d:onShowKeyboard() end
local function menu(titulo, l) -- l: { { texto, função, marcado } }
    local d, bs = nil, {}; for _, x in ipairs(l) do if x then bs[#bs + 1] = { { text = (x[3] and "✓ " or "") .. x[1], align = "left", callback = function() UIManager:close(d); x[2]() end } } end end
    d = ButtonDialog:new{ title = titulo, title_align = "center", buttons = bs }; UIManager:show(d)
end

-- barra de baixo: { altura, ícone, letra } em cada tamanho; a ordem é a que a pessoa escolheu
local BARRA = { { 44, 18, 12.5 }, { 49, 20, 13.5 }, { 54, 22, 14 }, { 64, 27, 16 }, { 74, 32, 18 } }
local function barra()
    local b = B.aj("barra") or {}; local o, tem = {}, {}; for _, k in ipairs(V(b.ordem) or {}) do for _, a in ipairs(ABAS) do if a[1] == k and not tem[k] then tem[k] = true; o[#o + 1] = a end end end
    for _, a in ipairs(ABAS) do if not tem[a[1]] then o[#o + 1] = a end end
    return o, math.max(1, math.min(#BARRA, V(b.tam) or 3))
end
local function poeBarra(o, tam) local l = B.lista{}; for i, a in ipairs(o) do l[i] = a[1] end B.aj("barra", B.objeto{ ordem = l, tam = tam }) end

-- ---------- movimento ----------
function Casa:vai(aba) M.pilha = {}; M.aba = aba; self:refaz("full") end
function Casa:abre(t) M.pilha[#M.pilha + 1] = t; self:refaz("full") end
function Casa:volta() if #M.pilha > 0 then local t = table.remove(M.pilha); if t.fechar then t.fechar() end self:refaz("full") elseif M.aba ~= "inicio" then self:vai("inicio") end end
function Casa:ficha(id) for _, t in ipairs(M.pilha) do if t.t == "ficha" then t.id = id; while M.pilha[#M.pilha] ~= t do table.remove(M.pilha) end return self:refaz("full") end end self:abre{ t = "ficha", id = id, lista = self.lista } end
function Casa:pg(k, n, poe) local a = math.max(1, math.min(n, M.pag[k] or 1)); M.pag[k] = a; self.lado = n > 1 and function(s, d) local x = a + d; if x >= 1 and x <= n then M.pag[k] = x; s:refaz("partial") end end or nil; return a, function(x) M.pag[k] = x; self:refaz("partial") end end
function Casa:desenha(p)
    self.H = T.altura(); self.bh = BARRA[select(2, barra())][1]; self.lado = nil; self.vertical = nil; local t = M.pilha[#M.pilha]
    if t and t.id and not D.livros[t.id] then M.pilha = {}; t = nil end
    if t then return self["p_" .. t.t](self, p, t) end
    self["a_" .. M.aba](self, p); self:nav(p)
end
function Casa:nav(p, amostra)
    local o, tam = barra(); local h, ic, t = BARRA[tam][1], BARRA[tam][2], BARRA[tam][3]; local y = self.H - h; self.fundo = y; p:ret(0, y, 600, 1)
    for i, a in ipairs(o) do local cx = 60 + (i - 1) * 120; local on = a[1] == M.aba; if on then p:caixa(cx - 48, y + 4, 96, h - 8, { r = 12, fundo = T.cor(0xDC) }) end
        local ty = y + (h - ic - t) / 2 - 1; p:ico(a[3], cx - ic / 2, ty, ic); p:txt(cx, ty + ic + t * .95, a[2], on and "I7" or "I5", t, { al = "c", max = 116 })
        if not amostra then p:zona((i - 1) * 120, y, 120, h, function() if on then M.pag[M.aba] = 1; M.rec = 1; self:refaz() else self:vai(a[1]) end end) end end
end
function Casa:relogio() if S.rodando and S.passo ~= "" then return S.passo end local c = carga(); return os.date("%H:%M") .. (c and " · " .. c .. "%" or "") end
function Casa:cab(p, t, ...)
    p:txt(24, 43, t, "I7", 33); local bs = { ... }; local x = 584 - #bs * 50
    p:txt(#bs > 0 and x - 8 or 576, 38, self:relogio(), "I5", 15, { al = "r", max = 300 }); p:zona((#bs > 0 and x - 8 or 576) - 130, 0, 130, 56, function() K.painel() end); if N.novos() > 0 then p:caixa((#bs > 0 and x - 8 or 576) - 5, 15, 9, 9, { r = 4.5, fundo = T.PRETO }) end
    for i, b in ipairs(bs) do p:botIco(b[1], x + (i - 1) * 50 + 2, 8, b[2]); if b[3] then p:caixa(x + (i - 1) * 50 + 32, 14, 12, 12, { r = 6, fundo = T.PRETO }) end end
end
function Casa:topo(p, t, ...) p:botIco("left", 12, 10, function() self:volta() end); p:txt(66, 42, t, "I7", 23, { max = 420 }); for i, b in ipairs{ ... } do p:botIco(b[1], 588 - i * 50, 10, b[2]) end end
local function vazio(p, y, t, d) p:txt(300, y, t, "I7", 21, { al = "c" }); p:par(70, y + 16, 460, d, "I4", 16, { al = "center", cor = T.CINZA }) end
function Casa:semLivros(p)
    if G.ligado() then vazio(p, 300, "Sua estante está vazia", S.rodando and "Recebendo os seus livros do Google Drive…" or "Ainda não há livros no seu Google Drive. Adicione-os no aplicativo Livros, no celular ou no computador, e sincronize.")
        if not S.rodando then p:bot(200, 400, 200, 44, "Sincronizar", function() K.sinc(true) end, { cheio = true }) end
    else vazio(p, 300, "Boas-vindas ao Livros", "Entre com a conta Google que você usa no aplicativo. Seus livros, marcações e o ponto da leitura aparecem aqui."); p:bot(190, 400, 220, 44, "Entrar com Google", function() self:abre{ t = "google" } end, { cheio = true }) end
end

-- ---------- Início ----------
-- ---------- Início: a lista de capas e os dois cards ----------
local FONTES = { { "recentes", "Adicionados recentemente" }, { "fav", "Favoritos" }, { "quero", "Quero ler" } }
local function fonte() local f = B.aj("inicio_lista"); for _, x in ipairs(FONTES) do if x[1] == f then return x end end return FONTES[1] end
-- { quais, por linha }: os dois lado a lado, ou um por vez na linha inteira
local function cards() local q = B.aj("cards"); q = (q == "meta" or q == "lidos") and q or "dois"; return q, q ~= "dois" or B.aj("cards_tam") == 2 end
function Casa:escolheFonte(yr)
    local at = fonte()[1]; local y = math.min(yr + 26, self.H - 172); local casa, j = self, nil; j = T.Faixa:new{ partes = { { 24, y, 300, 168 } }, desenha = function(s, p)
        if casa.img then p.bb:blitFrom(casa.img, 0, 0, 0, 0, casa.img:getWidth(), casa.img:getHeight()) end; p:caixa(24, y, 300, 168, { r = 20, traco = 2, cor = T.CLARO, fundo = T.BRANCO })
        for i, x in ipairs(FONTES) do local yy, on = y + 9 + (i - 1) * 50, x[1] == at; if on then p:caixa(34, yy, 280, 50, { r = 13, fundo = T.cor(0xE4) }); p:ico("check", 282, yy + 15, 20) end p:txt(50, yy + 31, x[2], on and "I7" or "I5", 16); p:zona(24, yy, 300, 50, function() j:tchau(); if not on then B.aj("inicio_lista", x[1]); M.rec = 1; self:refaz("partial") end end) end
    end }; UIManager:show(j)
end
local function semana(p, x, base, h, passo, g)
    local dias, mx = {}, g; for i = 6, 0, -1 do local d = os.time() - i * 86400; local v = D.lido(os.date("%Y-%m-%d", d)); dias[#dias + 1] = { v, i == 0 and "hoje" or ({ "dom", "seg", "ter", "qua", "qui", "sex", "sáb" })[tonumber(os.date("%w", d)) + 1] }; mx = math.max(mx, v) end
    for i, d in ipairs(dias) do local X = x + (i - 1) * passo; local a = d[1] > 0 and math.max(4, d[1] / mx * h) or 2; p:caixa(X, base - a, 22, a, { r = math.min(4, a / 2), fundo = d[1] >= g and T.PRETO or T.cor(0xAA) }); p:txt(X + 11, base + 17, d[2], "I4", 13, { al = "c" }) end
end
local function deHoje() local m = D.metas(); local g, t = m[m.u], D.lido(B.dia()); return g, t, t >= g and "Meta batida!" or (g - t == 1 and "Falta " or "Faltam ") .. B.pl(g - t, m.u == "pag" and "página" or "minuto", m.u == "pag" and "páginas" or "minutos") end
function Casa:cardMeta(p, x, y, w, h)
    local g, t, s = deHoje(); p:caixa(x, y, w, h, { r = 18, traco = 2, cor = T.CLARO }); p:zona(x, y, w, h, function() self:meta() end)
    if w < 400 then K.anel(p, x + 44, y + 43, 28, t / math.max(1, g)); p:txt(x + 44, y + 49.5, tostring(t), "I7", 17, { al = "c", max = 38 }); p:txt(x + 86, y + 38, "Meta de hoje", "I7", 15.5, { max = 174 }); p:txt(x + 86, y + 59, s, "I4", 15, { max = 166 }); return semana(p, x + 18, y + 130, 42, 34.6, g) end
    local cy = y + h / 2; K.anel(p, x + 62, cy, 42, t / math.max(1, g)); p:txt(x + 62, cy + 8.5, tostring(t), "I7", 24, { al = "c", max = 60 }); p:txt(x + 126, cy - 6, "Meta de hoje", "I7", 18, { max = 166 }); p:txt(x + 126, cy + 18, s, "I4", 15.5, { max = 166 }); semana(p, x + 298, y + h - 34, h - 64, 34.6, g)
end
local melhores, selo, notaC, resumo
-- o card na linha inteira, com as bolinhas quando os dois se revezam
function Casa:cardLargo(p, qual, y, h, dois)
    if dois then
        for i, c in ipairs{ "meta", "lidos" } do p:caixa(300 + (i - 1.5) * 20 - 5, y + h - 12, 10, 10, { r = 5, fundo = c == qual and T.PRETO or T.cor(0xC4) }) end; h = h - 20
    end
    if qual == "meta" then self:cardMeta(p, 24, y, 552, h) else self:ano(p, 24, y, 552, h) end
end
function Casa:osCards(p, y, h)
    local q, um = cards(); if not um then self:cardMeta(p, 24, y, 270, h); return self:ano(p, 306, y, 270, h) end
    local dois = q == "dois"; local at = dois and (M.card or "meta") or q; self:cardLargo(p, at, y, h, dois)
    if dois then local function troca(c) if c ~= at then M.card = c; self:refaz() end end; p:zona(240, y + h - 22, 60, 36, function() troca("meta") end); p:zona(300, y + h - 22, 60, 36, function() troca("lidos") end); self:arrasto(0, y, 600, h, function(d) troca(d > 0 and "lidos" or "meta") end) end
end
function Casa:p_cards(p)
    self:topo(p, "Cards do Início"); local q, um = cards(); p:txt(24, 96, "Mostrar", "I6", 16); p:escolha(24, 110, 552, { { "dois", "Os dois" }, { "meta", "Só a meta" }, { "lidos", "Só os lidos" } }, q, function(x) B.aj("cards", x); self:refaz() end); local y = 176
    if q == "dois" then p:txt(24, y + 12, "Tamanho", "I6", 16); p:escolha(24, y + 26, 552, { { 1, "1×1, lado a lado" }, { 2, "1×2, um por vez" } }, um and 2 or 1, function(x) B.aj("cards_tam", x); self:refaz() end); y = y + 78 end
    y = y + p:par(24, y, 552, q ~= "dois" and "Este card ocupa a linha inteira." or um and "Um card ocupa a linha inteira. Toque na bolinha ou deslize para ver o outro." or "Os dois cards aparecem juntos, cada um na metade da tela.", "I4", 15, { cor = T.CINZA })
    p:txt(24, y + 44, "Como fica", "I6", 16); y = y + 62; local z = p.zonas; p.zonas = {}; if um then self:cardLargo(p, q == "dois" and "meta" or q, y, 158, q == "dois"); if q == "dois" then self:cardLargo(p, "lidos", y + 178, 158, true) end else self:cardMeta(p, 24, y, 270, 158); self:ano(p, 306, y, 270, 158) end; p.zonas = z
end
function Casa:a_inicio(p)
    local pede = S.st == "entrar" or S.st == "conta" or S.st == "erro" or not G.ligado() and next(D.livros) ~= nil
    self:cab(p, "Início", { "nuvem", function() self:abre{ t = "drive" } end, pede }, { "gear", function() self:abre{ t = "ajustes" } end, K.nova ~= nil }); if not next(D.livros) then return self:semLivros(p) end
    local todos, b = D.todos(), nil; for _, x in ipairs(todos) do if D.situacao(x) == "lendo" and (not b or (V(x.opened) or 0) > (V(b.opened) or 0)) then b = x end end
    self.lista = {}; for i, x in ipairs(todos) do self.lista[i] = x.id end
    local y = 64; local alt
    if b then
        local id = b.id; local sin = V(b.desc); alt = sin and 218 or 164
        p:caixa(24, y, 552, alt, { r = 18, traco = 2, cor = T.CLARO }); capa(p, id, 42, y + 16, 88, function() self:ficha(id) end)
        p:txt(148, y + 30, "Lendo", "I6", 14, { cor = T.CINZA }); p:txt(148, y + 57, b.title, "L7", 23, { max = 410 }); p:txt(148, y + 77, autor(b), "I4", 15.5, { max = 410 }); p:zona(148, y + 16, 410, 70, function() self:ficha(id) end)
        p:barra(148, y + 94, 410, D.pct(b)); local c = D.total(b)
        p:txt(148, y + 137, c > 0 and D.pct(b) .. "%, página " .. B.num(D.pag(b, V(b.pos) or 0)) .. " de " .. B.num(c) or "Lendo", "I5", 15, { max = 284 }); p:bot(442, y + 113, 116, 36, D.fisico(b) and "Atualizar" or "Continuar", function() self:le(id) end, { cheio = true })
        if sin then p:par(42, y + 162, 516, (sin:gsub("%s+", " ")), "L4", 15.5, { linhas = 2, lh = .4, al = "justify" }) end
    else alt = 92; p:caixa(24, y, 552, alt, { r = 18, traco = 2, cor = T.CLARO }); p:txt(42, y + 38, "Lendo", "I7", 18); p:txt(42, y + 64, "Nenhum livro aberto agora. Toque em uma capa para começar.", "I4", 15, { cor = T.CINZA, max = 516 }) end
    local ha = 158; local ym = self.H - self.bh - 14 - ha; local topo = y + alt
    -- recentes: cinco por vez, até quinze; deslizar troca o grupo. O título aparece inteiro e quem está em leitura mostra o progresso
    local lista = todos; local fo = fonte()[1]; if fo ~= "recentes" then lista = {}; for _, x in ipairs(todos) do if D.temPasta(x, fo) then lista[#lista + 1] = x end end end; local ids = {}; for i, x in ipairs(lista) do ids[i] = x.id end
    local n = math.min(15, #lista); local gs = math.ceil(n / 5); M.rec = math.max(1, math.min(math.max(1, gs), M.rec)); local espaco = ym - topo; local W = math.max(70, math.min(98, (espaco - 126) / 1.5)); local yr = topo + math.max(16, (espaco - W * 1.5 - 100) / 2)
    local lf = p:txt(24, yr + 14, fonte()[2], "I7", 18); p:ico("baixo", 30 + lf, yr - 1, 20); p:zona(14, yr - 14, math.max(200, lf + 50), 42, function() self:escolheFonte(yr) end); if gs > 1 then for i = 1, gs do p:caixa(576 - (gs - i) * 16 - 9, yr + 4, 9, 9, { r = 4.5, fundo = i == M.rec and T.PRETO or T.cor(0xBB) }) end end
    if n == 0 then p:par(24, yr + 34, 552, "Nenhum livro em " .. fonte()[2] .. ". Na aba de um livro, toque na fita, no alto, para pôr aqui.", "I4", 15.5, { cor = T.CINZA }) end
    for i = 1, 5 do local x = lista[(M.rec - 1) * 5 + i]; if x and (M.rec - 1) * 5 + i <= n then
        local X, Y = 24 + (i - 1) * 113.4, yr + 30; C.poe(p, x.id, X, Y, W); local ty = Y + W * 1.5 + 6; ty = ty + p:par(X, ty, 104, x.title, "I6", 13.5, { linhas = 3, lh = .22 })
        if D.situacao(x) == "lendo" then local pc = D.pct(x); p:caixa(X, ty + 6, 62, 6, { r = 3, fundo = T.cor(0xCC) }); p:caixa(X, ty + 6, math.max(6, 62 * pc / 100), 6, { r = 3, fundo = T.PRETO }); p:txt(X + 68, ty + 13.5, pc .. "%", "I6", 13) end
        p:zona(X, Y, 108, W * 1.5 + 72, function() self:abre{ t = "ficha", id = x.id, lista = ids } end) end end
    self:arrasto(0, yr, 600, ym - yr, function(d) local m = M.rec + d; if m >= 1 and m <= gs then M.rec = m; self:refaz() end end)
    self:osCards(p, ym, ha)
end
-- lidos no ano e as três melhores notas, como no aplicativo: 2º, 1º e 3º
function selo(p, cx, cy, r, n, t) p:caixa(cx - r, cy - r, r * 2, r * 2, { r = r, fundo = T.BRANCO, traco = t > 14 and 2.5 or 2 }); p:txt(cx, cy + t * .37, tostring(n), "I7", t, { al = "c" }) end
function notaC(p, cx, y, v, t) local s = B.notaTxt(v); local L = p:largura(s, "I6", t); p:ico("star", cx - L / 2 - t * .6, y - t * .83, t * .95); p:txt(cx + t * .5, y, s, "I6", t, { al = "c" }) end
function melhores(l) local top = {}; for i = 1, math.min(3, #l) do if (V(l[i].nota) or 0) > 0 then top[#top + 1] = l[i] end end return top, #top == 3 and { 2, 1, 3 } or #top == 2 and { 1, 2 } or { 1 } end
function Casa:ano(p, x, y, w, h)
    local l = D.lidosDoAno(); p:caixa(x, y, w, h, { r = 18, traco = 2, cor = T.CLARO }); p:txt(x + 18, y + 28, "Lidos em " .. os.date("%Y"), "I7", 15.5)
    if #l > 0 or #D.anos() > 1 or next(D.bib.dias or {}) then p:ico("right", x + w - 28, y + 13, 18); p:zona(x, y, w, h, function() self:abre{ t = "lidos" } end) end
    if w > 400 then
        p:txt(x + 20, y + h - 46, tostring(#l), "I7", #l > 99 and 38 or 48); p:txt(x + 20, y + h - 22, #l == 1 and "livro" or "livros", "I4", 15.5); local pgs = resumo(l, tonumber(os.date("%Y"))); if pgs > 0 then p:ret(x + 126, y + h - 82, 1, 60, T.CLARO); p:txt(x + 144, y + h - 46, B.num(pgs), "I7", 24); p:txt(x + 144, y + h - 22, pgs == 1 and "página" or "páginas", "I4", 15.5) end
        local top, ordem = melhores(l); if #top == 0 then return p:par(x + 290, y + 46, w - 320, #l > 0 and "Dê uma nota aos livros que terminou para montar o seu pódio." or "Ao terminar um livro e dar uma nota, ele aparece aqui.", "I4", 15, { cor = T.CINZA, linhas = 4, lh = .36 }) end
        local base = y + h - 34; for i, n in ipairs(ordem) do local b = top[n]; local W = n == 1 and 58 or 46; local cx = x + 416 + (i - (#ordem + 1) / 2) * 66; capa(p, b.id, cx - W / 2, base - W * 1.5, W, function() self:ficha(b.id) end); selo(p, cx, base, 10, n, 12); notaC(p, cx, base + 23, b.nota, 12.5) end; return
    end
    p:txt(x + 18, y + 86, tostring(#l), "I7", #l > 99 and 34 or 44); p:txt(x + 18, y + 108, #l == 1 and "livro" or "livros", "I4", 15)
    local top, ordem = melhores(l)
    if #top == 0 then return p:par(x + 100, y + 50, w - 116, #l > 0 and "Dê uma nota aos livros que terminou para montar o seu pódio." or "Ao terminar um livro e dar uma nota, ele aparece aqui.", "I4", 14.5, { cor = T.CINZA, linhas = 5, lh = .36 }) end
    local base = y + 123; for i, n in ipairs(ordem) do local b = top[n]; local W = n == 1 and 54 or 42; local cx = x + 178 + (i - (#ordem + 1) / 2) * 56; capa(p, b.id, cx - W / 2, base - W * 1.5, W, function() self:ficha(b.id) end); selo(p, cx, base, 10, n, 12); notaC(p, cx, base + 24, b.nota, 12.5) end
end
local MESES = { "janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro" }
local sugeridos
-- quando o livro foi terminado no ano pela última vez, e quantas vezes
local function fimNoAno(b, ano) local u, n = 0, 0; for _, x in ipairs(b.reads or {}) do if os.date("%Y", math.floor(x / 1000)) == tostring(ano) then u = math.max(u, x); n = n + 1 end end return u, n end
function resumo(l, ano) local pgs, som, qt = 0, 0, 0; for _, b in ipairs(l) do pgs = pgs + D.total(b) * select(2, fimNoAno(b, ano)); if (V(b.nota) or 0) > 0 then som = som + b.nota; qt = qt + 1 end end return pgs, qt > 0 and som / qt or nil end
local function estrelas(p, x, y, v, t) for k = 1, 5 do p:estrela(x + (k - 1) * (t + 2), y, t, math.max(0, math.min(1, v - k + 1))) end end
local function tracejada(p, x, y, w, h) for i = 0, math.floor(w / 8) do local X = x + i * 8; local L = math.min(5, x + w - X); if L > 0 then p:ret(X, y, L, 1.5, T.CLARO); p:ret(X, y + h - 1.5, L, 1.5, T.CLARO) end end for i = 0, math.floor(h / 8) do local Y = y + i * 8; local L = math.min(5, y + h - Y); if L > 0 then p:ret(x, Y, 1.5, L, T.CLARO); p:ret(x + w - 1.5, Y, 1.5, L, T.CLARO) end end end
-- lista dos anos, logo abaixo do botão
function Casa:escolheAno(ano, poe)
    local as = D.anos(); local cabe = math.min(#as, math.floor((self.H - 170) / 68)); local n = math.ceil(#as / cabe); local a = 1; for i, x in ipairs(as) do if x == ano then a = math.ceil(i / cabe) end end; local casa = self
    local h = 56 + cabe * 68 + (n > 1 and 46 or 0); local j; j = T.Faixa:new{ partes = { { 250, 60, 326, h } }, desenha = function(s, p)
        if casa.img then p.bb:blitFrom(casa.img, 0, 0, 0, 0, casa.img:getWidth(), casa.img:getHeight()) end
        p:caixa(250, 60, 326, h, { r = 22, traco = 2, cor = T.CLARO, fundo = T.BRANCO }); p:txt(272, 94, "Escolha o ano", "I4", 14.5, { cor = T.CINZA })
        for i = 1, cabe do local x = as[(a - 1) * cabe + i]; if x then local y = 106 + (i - 1) * 68; local l = D.lidosDoAno(x); local pgs = resumo(l, x); if x == ano then p:caixa(262, y, 302, 62, { r = 14, fundo = T.cor(0xE4) }); p:ico("check", 534, y + 21, 20) end
            p:txt(276, y + 40, tostring(x), "I7", 24); p:txt(524, y + 28, B.pl(#l, "livro", "livros"), "I6", 15, { al = "r" }); p:txt(524, y + 48, #l > 0 and B.pl(pgs, "página", "páginas") or B.pl(D.diasDoAno(x).lidos, "dia de leitura", "dias de leitura"), "I4", 13.5, { al = "r", cor = T.CINZA }); p:zona(252, y - 3, 322, 68, function() j:tchau(); poe(x) end) end end
        if n > 1 then local y = 60 + h - 50; if a > 1 then p:botIco("left", 325, y, function() a = a - 1; s:refaz() end, 22) end if a < n then p:botIco("right", 453, y, function() a = a + 1; s:refaz() end, 22) end p:txt(413, y + 30, a .. " de " .. n, "I6", 15, { al = "c" }) end
    end }; UIManager:show(j)
end
-- o ano de leitura numa página só, em três telas: como foi, o gosto da pessoa e todos os lidos
function Casa:p_lidos(p, t)
    local ano = t.ano or tonumber(os.date("%Y")); local l = D.lidosDoAno(ano); local tela = t.tela or 1; self.lista = {}; for i, b in ipairs(l) do self.lista[i] = b.id end
    local function ir(n) if n >= 1 and n <= 3 then if n == 3 then M.pag.lidos = 1 end t.tela = n; self:refaz("full") end end
    self:topo(p, "Meu ano"); p:caixa(476, 14, 100, 38, { r = 19, traco = 2 }); p:txt(516, 39, tostring(ano), "I7", 16, { al = "c" }); p:ico("baixo", 544, 24, 18)
    p:zona(464, 4, 124, 56, function() self:escolheAno(ano, function(a) if a ~= ano then t.ano = a; M.pag.lidos = 1; self:refaz("full") end end) end)
    self["ano" .. tela](self, p, l, ano, ir)
    for i = 1, 3 do p:caixa(300 + (i - 2) * 20 - 5, self.H - 20, 10, 10, { r = 5, fundo = i == tela and T.PRETO or T.cor(0xC4) }) end
    -- na lista, deslizar passa primeiro pelas páginas dela
    local paginas = tela == 3 and self.lado; self.lado = function(s, d) if paginas and (d > 0 or M.pag.lidos > 1) then return paginas(s, d) end ir(tela + d) end
    p:zona(230, self.H - 32, 70, 32, function() ir(tela - 1) end); p:zona(300, self.H - 32, 70, 32, function() ir(tela + 1) end)
end
-- pódio do ano dentro do quadro x, y: 2º, 1º e 3º; o lugar sem livro fica tracejado
local function podio(self, p, x, y, l, ir, passado)
    p:caixa(x, y, 270, 230, { r = 20, traco = 2, cor = T.CLARO }); p:txt(x + 18, y + 32, "Os três melhores", "I7", 16); local top = melhores(l); local base = y + 194
    if #top == 0 then return p:par(x + 18, y + 62, 234, #l > 0 and "Dê uma nota aos livros que terminou para montar o seu pódio." or passado and "Nenhum livro terminado neste ano." or "Ao terminar um livro e dar uma nota, ele sobe ao pódio.", "I4", 15, { cor = T.CINZA }), #l > 0 and p:bot(x + 18, y + 160, 120, 38, "Dar nota", function() ir(3) end) end
    for _, q in ipairs{ { 2, 53, 60, 30 }, { 1, 135, 70, 42 }, { 3, 217, 60, 18 } } do local n, cx, w, h = q[1], x + q[2], q[3], q[4]; local b = top[n]; local Y = base - h - w * 1.5 - 2
        p:caixa(cx - 38, base - h, 76, h + 12, { r = 10, fundo = T.cor(n == 1 and 0xC8 or 0xDC) }); p:ret(cx - 38, base, 77, 13, T.BRANCO)
        if b then C.poe(p, b.id, cx - w / 2, Y, w); selo(p, cx, base - h - 1, 11, n, 13); notaC(p, cx, base + 22, b.nota, 15); p:zona(cx - 41, y + 38, 82, 190, function() self:ficha(b.id) end)
        else tracejada(p, cx - w / 2, Y, w, w * 1.5); selo(p, cx, base - h - 1, 11, n, 13); p:txt(cx, base + 22, "Lugar vago", "I4", 13, { al = "c", cor = T.CINZA }) end end
    p:ret(x + 15, base, 240, 2)
end
function Casa:ano1(p, l, ano, ir)
    p:caixa(24, 66, 552, 212, { r = 26, fundo = T.cor(0xDA) }); local tt = 200 * 500 / p:largura(tostring(ano), "I7", 200); p:txt(300, 172 + tt * .36, tostring(ano), "I7", tt, { al = "c", cor = T.BRANCO })
    local top = {}; for i = 1, math.min(3, #l) do top[i] = l[i] end; local ordem = #top == 3 and { 2, 3, 1 } or #top == 2 and { 2, 1 } or { 1 }; local px = #top == 3 and { 300, 186, 414 } or #top == 2 and { 242, 366 } or { 300 }
    if #top > 0 then for _, n in ipairs(ordem) do local W = n == 1 and 118 or 94; local X, Y = px[n] - W / 2, 172 - W * .75; p:caixa(X + 7, Y + 7, W, W * 1.5, { r = 2, fundo = T.cor(0xB0) }); capa(p, top[n].id, X, Y, W, function() self:ficha(top[n].id) end) end end
    local pgs, media = resumo(l, ano); local ant = #D.lidosDoAno(ano - 1); local df = #l - ant; local s = {}; if ant > 0 and #l > 0 then s[1] = df == 0 and "O mesmo tanto que em " .. (ano - 1) or B.pl(math.abs(df), "livro", "livros") .. (df > 0 and " a mais que em " or " a menos que em ") .. (ano - 1) end if media then s[#s + 1] = "Nota média: " .. B.dec1(media) end
    p:txt(300, 316, #l == 0 and "Nenhum livro terminado" .. (ano == tonumber(os.date("%Y")) and " ainda" or "") or "Você leu " .. B.pl(#l, "livro", "livros") .. (pgs > 0 and " e " .. B.pl(pgs, "página", "páginas") or ""), "L7", #l > 99 and 22 or 25, { al = "c", max = 552 }); if #s > 0 or #l == 0 then p:txt(300, 340, #s > 0 and table.concat(s, ". ") or "Os seus dias de leitura estão aqui embaixo", "I4", 15, { al = "c", max = 552, cor = T.CINZA }) end
    local q = D.diasDoAno(ano); local y = 360; local v = q.lidos > 0 and q.metas / q.lidos or 0; p:caixa(24, y, 270, 230, { r = 20, traco = 2, cor = T.CLARO }); p:txt(42, y + 32, "Metas alcançadas", "I7", 16)
    K.anel(p, 92, y + 92, 42, v); p:txt(92, y + 99, math.floor(v * 100 + .5) .. "%", "I7", 19, { al = "c" }); p:txt(152, y + 92, tostring(q.metas), "I7", 32); p:txt(152, y + 113, q.metas == 1 and "meta batida" or "metas batidas", "I4", 14, { cor = T.CINZA })
    p:ret(42, y + 152, 234, 1, T.CLARO); p:ret(159, y + 168, 1, 40, T.CLARO); for i, e in ipairs{ { q.lidos, "dia de leitura", "dias de leitura" }, { q.seguidos, "dia seguido", "dias seguidos" } } do local cx = 100 + (i - 1) * 118; p:txt(cx, y + 188, tostring(e[1]), "I7", 23, { al = "c" }); p:txt(cx, y + 210, e[1] == 1 and e[2] or e[3], "I4", 13.5, { al = "c", cor = T.CINZA }) end
    podio(self, p, 306, y, l, ir, ano < tonumber(os.date("%Y")))
    y = 608; p:txt(24, y + 14, "Seus dias", "I7", 16); local x = 576; for _, e in ipairs{ { 0x94, "Leu um pouco" }, { 0x10, "Meta batida" } } do local L = p:largura(e[2], "I4", 13.5); p:txt(x, y + 14, e[2], "I4", 13.5, { al = "r", cor = T.CINZA }); p:caixa(x - L - 17, y + 4, 11, 11, { r = 2.5, fundo = T.cor(e[1]) }); x = x - L - 36 end
    y = y + 30; local d0 = tonumber(os.date("%w", q.t0)); local passo = 552 / math.ceil((q.n + d0) / 7)
    for d = 0, q.n - 1 do local k = d + d0; p:caixa(24 + math.floor(k / 7) * passo, y + (k % 7) * 12, 8.4, 9.6, { r = 2, fundo = T.cor(q.dia[d] == 2 and 0x10 or q.dia[d] == 1 and 0x94 or 0xE4) }) end
    for i = 1, 12 do local k = math.floor((os.time{ year = ano, month = i, day = 1, hour = 12 } - q.t0) / 86400 + .5) + d0; p:txt(24 + math.floor(k / 7) * passo, y + 101, MESES[i]:sub(1, 3), "I4", 13, { cor = T.CINZA }) end
end
function Casa:ano2(p, l, ano)
    if #l == 0 then return p:par(60, 300, 480, "Quando houver um livro terminado em " .. ano .. ", os seus gêneros, autores e sugestões aparecem aqui.", "I4", 16.5, { al = "center", cor = T.CINZA }) end
    local gn, gl, an, al, longo = {}, {}, {}, {}, l[1]
    for _, b in ipairs(l) do for _, g in ipairs(b.genres or {}) do if not gn[g] then gn[g] = 0; gl[#gl + 1] = g end gn[g] = gn[g] + 1 end; if V(b.author) then local a = b.author; if not an[a] then an[a] = { n = 0, b = b }; al[#al + 1] = a end an[a].n = an[a].n + 1 end; if D.total(b) > D.total(longo) then longo = b end end
    local ig, ia = {}, {}; for i, g in ipairs(gl) do ig[g] = i end for i, a in ipairs(al) do ia[a] = i end; table.sort(gl, function(a, b) if gn[a] ~= gn[b] then return gn[a] > gn[b] end return ig[a] < ig[b] end); table.sort(al, function(a, b) if an[a].n ~= an[b].n then return an[a].n > an[b].n end return ia[a] < ia[b] end)
    local y = 66; p:caixa(24, y, 552, 196, { r = 26, fundo = T.cor(0xEA) }); p:txt(44, y + 34, "Gênero do ano", "I5", 14.5, { cor = T.CINZA })
    if #gl == 0 then p:txt(44, y + 68, "Ainda sem gênero", "L7", 28); p:par(44, y + 92, 512, "Os livros deste ano não têm gênero cadastrado no aplicativo Livros.", "I4", 15.5) else
        local tg = 30; while tg > 20 and p:largura(gl[1], "L7", tg) > 505 do tg = tg - 1 end p:txt(44, y + 66, gl[1], "L7", tg, { max = 512 }); local mx = 100; for i = 1, math.min(3, #gl) do mx = math.max(mx, math.min(190, p:largura(gl[i], "I7", 15))) end; local X = 44 + mx + 14; local L = 520 - X
        for i = 1, math.min(3, #gl) do local Y = y + 84 + (i - 1) * 34; p:txt(44, Y + 18, gl[i], i == 1 and "I7" or "I5", 15, { max = mx }); p:caixa(X, Y + 3, L, 20, { r = 10, fundo = T.cor(0xD6) }); p:caixa(X, Y + 3, math.max(20, L * gn[gl[i]] / gn[gl[1]]), 20, { r = 10, fundo = i == 1 and T.PRETO or T.cor(0x8C) }); p:txt(556, Y + 18, tostring(gn[gl[i]]), "I7", 15.5, { al = "r" }) end end
    y = 276; local function cartao(x, b, a1, a2, a3) p:caixa(x, y, 270, 92, { r = 20, traco = 2, cor = T.CLARO }); C.poe(p, b.id, x + 16, y + 12, 44); p:txt(x + 76, y + 30, a1, "I4", 13.5, { cor = T.CINZA }); p:txt(x + 76, y + 52, a2, "I7", 15.5, { max = 182 }); p:txt(x + 76, y + 72, a3, "I4", 13.5, { max = 182, cor = T.CINZA }); p:zona(x, y, 270, 92, function() self:ficha(b.id) end) end
    if al[1] then cartao(24, an[al[1]].b, "Autor mais lido", al[1], B.pl(an[al[1]].n, "livro", "livros")) end if D.total(longo) > 0 then cartao(al[1] and 306 or 24, longo, "Livro mais longo", longo.title, B.pl(D.total(longo), "página", "páginas")) end
    y = 392; p:txt(24, y + 14, "Livros parecidos", "I7", 17); local sg = sugeridos(l)
    if #sg == 0 then return p:par(24, y + 30, 552, "Quando houver na sua estante livros ainda não lidos parecidos com os deste ano, eles e os seus escritores aparecem aqui.", "I4", 15, { cor = T.CINZA }) end
    p:txt(576, y + 14, "Da sua estante", "I4", 14, { al = "r", cor = T.CINZA }); local lista = {}; for i = 1, math.min(5, #sg) do lista[i] = sg[i].id end
    for i = 1, math.min(5, #sg) do local b = sg[i]; local X = 24 + (i - 1) * 113; C.poe(p, b.id, X, y + 28, 90); p:txt(X, y + 182, b.title, "I6", 13.5, { max = 100 }); p:zona(X, y + 24, 110, 166, function() self:abre{ t = "ficha", id = b.id, lista = lista } end) end
    -- escritores com livro na estante de quem a pessoa ainda não leu nada, na ordem dos livros parecidos
    local lido, tem = {}, {}; for _, b in ipairs(D.todos()) do if V(b.author) then local a = B.dobra(b.author); if D.situacao(b) ~= "" or cheia(b.reads) > 0 then lido[a] = true end tem[a] = (tem[a] or 0) + 1 end end
    local es, ja = {}, {}; for _, b in ipairs(sg) do if V(b.author) and #es < 3 then local a = B.dobra(b.author); if not lido[a] and not ja[a] then ja[a] = true; es[#es + 1] = { b = b, n = tem[a] } end end end
    y = 600; p:txt(24, y + 14, "Escritores a conhecer", "I7", 17); if #es == 0 then return p:par(24, y + 30, 552, "Você já começou a ler todos os escritores parecidos da sua estante.", "I4", 15, { cor = T.CINZA }) end; p:txt(576, y + 14, "Você ainda não leu", "I4", 14, { al = "r", cor = T.CINZA })
    for i, e in ipairs(es) do local x = 24 + (i - 1) * 188; p:caixa(x, y + 28, 176, 128, { r = 20, fundo = T.cor(0xEA) }); C.poe(p, e.b.id, x + 16, y + 42, 42); p:ico("right", x + 146, y + 42, 18); p:txt(x + 16, y + 127, e.b.author, "I7", 14.5, { max = 148 }); p:txt(x + 16, y + 145, B.pl(e.n, "livro", "livros") .. " na estante", "I4", 13, { max = 148, cor = T.CINZA })
        p:zona(x, y + 28, 176, 128, function() M.st = ""; M.gen = nil; M.aut = e.b.author; M.foco = 1; M.pag.estante = 1; self:vai("estante") end) end
end
function Casa:ano3(p, l, ano)
    p:txt(24, 90, "Todos os lidos", "I7", 17); if #l == 0 then return p:par(60, 300, 480, "Nenhum livro terminado em " .. ano .. ".", "I4", 16.5, { al = "center", cor = T.CINZA }) end
    p:txt(576, 90, B.pl(#l, "livro", "livros"), "I4", 14.5, { al = "r", cor = T.CINZA }); local y, A = 104, 104; local cabe = math.floor((self.H - 34 - y) / A); if #l > cabe then cabe = math.floor((self.H - 66 - y) / A) end; local n = math.ceil(#l / cabe); local a, ir = self:pg("lidos", n)
    for i = 1, cabe do local b = l[(a - 1) * cabe + i]; if b then
        local u = math.floor(fimNoAno(b, ano) / 1000); local m; for _, x in ipairs(b.marks or {}) do if V(x.s) and x.s:find("%S") and D.SENTIDO[x.c] and (not m or (V(x.t) or 0) > (V(m.t) or 0)) then m = x end end
        p:ret(24, y, 552, 1, T.CLARO); C.poe(p, b.id, 24, y + 12, 50); p:zona(24, y, 552, A, function() self:ficha(b.id) end); local Y = m and y or y + 14; p:txt(90, Y + 31, b.title, "I6", 16, { max = 380 })
        p:txt(90, Y + 52, tonumber(os.date("%d", u)) .. " de " .. MESES[tonumber(os.date("%m", u))]:sub(1, 3) .. (D.total(b) > 0 and " · " .. B.pl(D.total(b), "página", "páginas") or ""), "I4", 14, { max = 380, cor = T.CINZA })
        if (V(b.nota) or 0) > 0 then estrelas(p, 488, Y + 18, b.nota, 16) else p:bot(484, Y + 16, 92, 34, "Dar nota", function() self:nota(b.id) end, { t = 14 }) end
        if m then p:caixa(90, y + 66, 4, 20, { r = 2, fundo = T.cor(0xB4) }); p:txt(102, y + 82, "“" .. m.s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "") .. "”", "L4", 15.5, { max = 474 }) end
        y = y + A end end
    p:ret(24, y, 552, 1, T.CLARO); p:pagina(self.H - 70, a, n, ir)
end
function K.anel(p, cx, cy, r, v)
    local X, Y, a, b = T.px(cx), T.px(cy), T.px(r), T.px(r - 9); v = math.max(0, math.min(1, v)); local cinza, preto = T.cor(0xD0), T.PRETO
    for y = -a, a do for x = -a, a do local d = math.sqrt(x * x + y * y); if d <= a + .5 and d >= b - .5 then local g = math.atan2(x, -y) / (2 * math.pi); if g < 0 then g = g + 1 end; local c = g < v and preto or cinza
        local borda = math.min(a + .5 - d, d - b + .5); if borda < 1 then local t = g < v and 0 or 0xD0; c = T.cor(math.floor(255 - (255 - t) * math.max(0, borda))) end p.bb:setPixel(X + x, Y + y, c) end end end
end
function Casa:meta()
    local m = D.metas(); local function poe(k, v) local n = B.objeto{ u = m.u, pag = m.pag, min = m.min }; n[k] = v; D.bib.metas = n; D.salvaBib(); self:refaz(); K.depois() end
    menu("Meta de leitura", { { "Contar páginas", function() poe("u", "pag") end, m.u == "pag" }, { "Contar minutos", function() poe("u", "min") end, m.u == "min" }, { "Mudar a meta: " .. m[m.u] .. " por dia", function() campo("Meta por dia", tostring(m[m.u]), nil, "number", function(v) v = tonumber(v); if v and v >= 1 then poe(m.u, math.min(500, math.floor(v))) end end) end } })
end

-- ---------- Estante ----------
local function filtra()
    local o = {}; local f = M
    for _, b in ipairs(D.todos()) do
        local ok = true; if f.st == "lendo" or f.st == "lido" then ok = D.situacao(b) == f.st elseif f.st == "baixado" then ok = D.pronto(b.id) ~= nil end
        if ok and f.gen then ok = false; for _, g in ipairs(b.genres or {}) do if g == f.gen then ok = true end end end
        if ok and f.aut then ok = autor(b) == f.aut end
        if ok then o[#o + 1] = b end
    end
    local k = B.aj("ordem") or "recentes"; local function v(b) if k == "lidos" then return cheia(b.reads) + (D.situacao(b) == "lendo" and .5 or 0) elseif k == "nota" then return V(b.nota) or 0 elseif k == "publico" then return pub(b) or 0 end return V(b.added) or 0 end
    table.sort(o, function(a, b) if k == "titulo" then local x, y = B.dobra(a.title), B.dobra(b.title); if x ~= y then return x < y end return a.id < b.id end local x, y = v(a), v(b); if x ~= y then return x > y end x, y = V(a.added) or 0, V(b.added) or 0; if x ~= y then return x > y end return a.id < b.id end)
    return o
end
function Casa:a_estante(p)
    self:cab(p, "Estante", { "tune", function() self:filtros() end, M.gen ~= nil or M.aut ~= nil }); if not next(D.livros) then return self:semLivros(p) end
    local x = 24; for _, c in ipairs{ { "", "Todos" }, { "lendo", "Lendo" }, { "lido", "Lidos" }, { "baixado", "Baixados" } } do local on = M.st == c[1] and not M.gen and not M.aut; x = x + 8 + p:chip(x, 64, c[2], on, function() M.st = c[1]; M.gen = nil; M.aut = nil; M.foco = 1; M.pag.estante = 1; self:refaz() end) end
    local grade = B.aj("vista") == "grade"; p:caixa(484, 64, 92, 34, { r = 17, traco = 2, fundo = T.BRANCO })
    for i, n in ipairs{ "row", "grid" } do local on = (i == 2) == grade; local X = 484 + (i - 1) * 46; if on then p:caixa(X, 64, 46, 34, { r = 17, fundo = T.PRETO }); p:ret(i == 1 and X + 23 or X, 64, 23, 34) end p:ico(n, X + 12.5, 70.5, 21, on); p:zona(X, 60, 46, 42, function() if not on then B.aj("vista", i == 2 and "grade" or "estante"); self:refaz("partial") end end) end
    local l = filtra(); self.lista = {}; for i, b in ipairs(l) do self.lista[i] = b.id end; local fim = self.H - self.bh
    if M.gen or M.aut then p:txt(24, 122, "Mostrando: " .. (M.aut or M.gen), "I5", 15, { max = 552 }) end; local y0 = (M.gen or M.aut) and 132 or 112
    if #l == 0 then return vazio(p, 320, "Nenhum livro com esses filtros", "Toque em Todos para ver a estante inteira.") end
    if grade then
        local lin = math.max(1, math.floor((fim - y0 - 48) / 262)); local alt = math.min(300, (fim - y0 - 48) / lin); local por = lin * 4; local n = math.ceil(#l / por); local a, ir = self:pg("estante", n)
        for i = 1, por do local b = l[(a - 1) * por + i]; if b then local X, Y = 24 + ((i - 1) % 4) * 141.3, y0 + 10 + math.floor((i - 1) / 4) * alt; capa(p, b.id, X, Y, 128, function() self:ficha(b.id) end, function() self:opcoes(b.id) end)
            local tt = p:par(X, Y + 200, 132, b.title, "I6", 15, { linhas = 2, lh = .22 }); p:txt(X, Y + 216 + tt, D.status(b), "I4", 14, { cor = T.CINZA, max = 128 }) end end
        p:pagina(fim - 46, a, n, ir)
    else
        M.foco = math.max(1, math.min(#l, M.foco)); local f, b = M.foco, l[M.foco]; local function ir(n) if n >= 1 and n <= #l then M.foco = n; self:refaz() end end
        local yc = y0 + (fim - y0 - 435 - 60 - 50) / 2; C.cena(p, { l[f - 1] and l[f - 1].id, b.id, l[f + 1] and l[f + 1].id }, 0, yc, 600, 435)
        p:zona(0, yc, 160, 435, function() ir(f - 1) end); p:zona(440, yc, 160, 435, function() ir(f + 1) end); p:zona(160, yc, 280, 500, function() self:ficha(b.id) end, function() self:opcoes(b.id) end)
        p:txt(300, yc + 464, b.title, "I7", 23, { al = "c", max = 540 }); p:txt(300, yc + 489, junta(autor(b), (b.genres or {})[1], D.situacao(b) == "lendo" and D.pct(b) .. "% lido" or D.status(b)), "I4", 15.5, { al = "c", max = 540, cor = T.CINZA })
        p:pagina(fim - 48, f, #l, ir); self.lado = function(_, d) ir(f + d) end
    end
end
function Casa:filtros()
    local gs, n = {}, {}; for _, b in ipairs(D.todos()) do for _, g in ipairs(b.genres or {}) do if not n[g] then gs[#gs + 1] = g end n[g] = (n[g] or 0) + 1 end end table.sort(gs, function(a, b) if n[a] ~= n[b] then return n[a] > n[b] end return a < b end)
    menu("Filtrar e ordenar", { { "Ordenar por…", function() local l = {}; for _, o in ipairs(ORD) do l[#l + 1] = { o[2], function() B.aj("ordem", o[1]); M.foco = 1; self:refaz() end, (B.aj("ordem") or "recentes") == o[1] } end menu("Ordenar por", l) end },
        #gs > 0 and { "Gênero…", function() local l = {}; for i = 1, math.min(12, #gs) do local g = gs[i]; l[i] = { g .. " (" .. n[g] .. ")", function() M.gen = M.gen ~= g and g or nil; M.aut = nil; M.foco = 1; M.pag.estante = 1; self:refaz() end, M.gen == g } end menu("Gênero", l) end }, { "Limpar filtros", function() M.gen, M.aut, M.st = nil, nil, ""; self:refaz() end } })
end

-- ---------- Quero ler e Autores ----------
local function linha(self, p, y, id, t, s, f) p:ret(24, y, 552, 1); C.poe(p, id, 24, y + 8, 34); p:txt(74, y + 30, t, "I6", 16, { max = 400 }); p:txt(74, y + 51, s, "I4", 15, { max = 400, cor = T.CINZA }); p:zona(24, y, 552, 68, f) end
function Casa:a_quero(p)
    self:cab(p, "Quero ler"); if not next(D.livros) then return self:semLivros(p) end
    local ps, cont = D.pastas(), {}; for _, x in ipairs(ps) do cont[x.id] = {}; for _, b in ipairs(D.todos()) do if D.temPasta(b, x.id) then table.insert(cont[x.id], b) end end end
    local gs = math.ceil(#ps / 3); M.pgp = math.max(1, math.min(gs, M.pgp or 1)); local at = ps[1]
    for _, x in ipairs(ps) do if x.id == M.pasta then at = x end end
    for i = 1, 3 do local x = ps[(M.pgp - 1) * 3 + i]; if x then
        local X, on = 24 + (i - 1) * 188, x == at; p:caixa(X, 64, 176, 74, { r = 14, traco = on and 4 or 2 }); local c = cont[x.id]; if c[1] then C.poe(p, c[1].id, X + 15, 75, 34) else p:ico("book", X + 15, 86, 30) end
        p:txt(X + 60, 98, x.n, "I7", 15, { max = 108 }); p:txt(X + 60, 118, #c > 0 and B.pl(#c, "livro", "livros") or "Vazia", "I4", 14); p:zona(X, 64, 176, 74, function() M.pasta = x.id; M.pag.quero = 1; self:refaz() end) end end
    self:arrasto(0, 60, 600, 84, function(d) local m = M.pgp + d; if m >= 1 and m <= gs then M.pgp = m; self:refaz() end end)
    p:txt(24, 176, at.n, "I7", 19); if gs > 1 then p:txt(576, 176, "Deslize as pastas: " .. M.pgp .. " de " .. gs, "I4", 14, { al = "r", cor = T.CINZA }) end
    local l = cont[at.id]; self.lista = {}; for i, b in ipairs(l) do self.lista[i] = b.id end
    if #l == 0 then return p:par(24, 196, 552, "Nenhum livro nesta pasta. Na aba de um livro, toque na fita para pôr aqui.", "I4", 16, { cor = T.CINZA }) end
    local por = math.floor((self.H - self.bh - 192 - 46) / 68); local n = math.ceil(#l / por); local a, ir = self:pg("quero", n)
    for i = 1, por do local b = l[(a - 1) * por + i]; if b then local y = 192 + (i - 1) * 68; linha(self, p, y, b.id, b.title, autor(b), function() self:ficha(b.id) end); p:bot(514, y + 16, 62, 36, "Ler", function() self:le(b.id) end) end end
    p:pagina(self.H - self.bh - 46, a, n, ir)
end
function Casa:a_autores(p)
    self:cab(p, "Autores"); if not next(D.livros) then return self:semLivros(p) end
    local as, m = {}, {}; for _, b in ipairs(D.todos()) do local n = autor(b); if not m[n] then m[n] = { n = n, q = 0, s = 0, c = 0, b = b }; as[#as + 1] = m[n] end local x = m[n]; x.q = x.q + 1; if V(b.nota) then x.s = x.s + b.nota; x.c = x.c + 1 end end
    table.sort(as, function(a, b) if a.q ~= b.q then return a.q > b.q end return B.dobra(a.n) < B.dobra(b.n) end)
    local por = math.floor((self.H - self.bh - 64 - 46) / 68); if #as <= por + 0 then por = math.floor((self.H - self.bh - 64) / 68) end; local n = math.ceil(#as / por); local a, ir = self:pg("autores", n)
    for i = 1, por do local x = as[(a - 1) * por + i]; if x then local y = 64 + (i - 1) * 68; linha(self, p, y, x.b.id, x.n, B.pl(x.q, "livro", "livros") .. (x.c > 0 and " · Sua média " .. B.dec1(x.s / x.c):gsub(",0$", "") or ""), function() M.aut = x.n; M.gen = nil; M.st = ""; M.pag.estante = 1; M.foco = 1; B.aj("vista", "grade"); self:vai("estante") end); p:ico("right", 550, y + 23, 22) end end
    p:pagina(self.H - self.bh - 46, a, n, ir)
end

-- ---------- Buscar ----------
function Casa:procura()
    local q = B.dobra(M.q:gsub("^%s+", ""):gsub("%s+$", "")); local o = {}; if #q < 2 then M.achados = nil; return self:refaz() end
    local tds = D.todos(); local function corta(s) return (s:gsub("%s+", " ")) end
    if M.qk == "tudo" or M.qk == "livros" then for _, b in ipairs(tds) do if B.dobra(b.title .. " " .. autor(b) .. " " .. table.concat(b.genres or {}, " ")):find(q, 1, true) then o[#o + 1] = { id = b.id, a = junta(autor(b), D.status(b)), b = b.title } end end end
    if M.qk == "tudo" or M.qk == "marcas" then for _, b in ipairs(tds) do for _, m in ipairs(b.marks or {}) do for i, s in ipairs{ V(m.s) or "", V(m.nt) or "" } do local d = B.dobra(s); local k = d:find(q, 1, true); if k then local u = B.u16(d:sub(1, k - 1)); local n = B.u16(q); o[#o + 1] = { id = b.id, pos = m.a, a = b.title .. (i == 1 and ", marcação" or ", observação") .. " na página " .. B.num(D.pag(b, m.a)), antes = corta(B.pedaco(s, math.max(0, u - 24), u)), achado = B.pedaco(s, u, u + n), depois = corta(B.pedaco(s, u + n, u + n + 60)) } end end end end end
    if M.qk == "tudo" or M.qk == "texto" then for _, b in ipairs(tds) do if #o > 60 then break end if b.kind == "texto" and D.pronto(b.id) then for _, x in ipairs(L.busca(b.id, q, 6)) do o[#o + 1] = { id = b.id, pos = x.pos, a = b.title .. ", página " .. B.num(D.pag(b, x.pos)), antes = x.antes, achado = x.achado, depois = x.depois } end end end end
    M.achados = o; M.pag.buscar = 1; collectgarbage(); self:refaz()
end
function Casa:a_buscar(p)
    self:cab(p, "Buscar"); p:caixa(24, 64, 552, 44, { r = 22, traco = 2 }); p:ico("search", 42, 75, 22); p:txt(78, 92, M.q ~= "" and M.q or "Título, autor, trecho ou anotação", "I5", 18, { max = 470, cor = M.q == "" and T.CINZA or nil })
    p:zona(24, 60, 552, 52, function() campo("Buscar", M.q, "Título, autor, trecho ou anotação", nil, function(v) M.q = v; self:procura() end) end)
    local x = 24; for _, c in ipairs{ { "tudo", "Tudo" }, { "livros", "Livros" }, { "marcas", "Marcações" }, { "texto", "No texto" } } do x = x + 9 + p:chip(x, 120, c[2], M.qk == c[1], function() M.qk = c[1]; self:procura() end) end
    local l = M.achados; if not l then return p:par(24, 172, 552, "A busca olha os títulos, os autores e tudo o que você marcou. Em “No texto”, procura dentro dos livros que já estão neste Kindle.", "I4", 16, { cor = T.CINZA }) end
    if #l == 0 then return p:par(24, 172, 552, "Nada encontrado para “" .. M.q .. "”.", "I4", 16, { cor = T.CINZA }) end
    local por = math.floor((self.H - self.bh - 166 - 46) / 78); local n = math.ceil(#l / por); local a, ir = self:pg("buscar", n)
    for i = 1, por do local r = l[(a - 1) * por + i]; if r then local y = 166 + (i - 1) * 78; p:ret(24, y, 552, 1); C.poe(p, r.id, 24, y + 9, 40); p:txt(78, y + 33, r.a, "I4", 15, { max = 498, cor = T.CINZA })
        if r.b then p:txt(78, y + 54, r.b, "I6", 16.5, { max = 498 }) else local an = r.antes or ""; local w = p:txt(78, y + 54, an, "I4", 16.5, { max = 230 }); local wa = p:largura(r.achado, "I4", 16.5); wa = math.min(wa, 200); p:ret(78 + w, y + 38, wa + 6, 22); p:txt(81 + w, y + 54, r.achado, "I4", 16.5, { cor = T.BRANCO, max = 200 }); p:txt(84 + w + wa, y + 54, r.depois or "", "I4", 16.5, { max = math.max(20, 576 - 84 - w - wa) }) end
        p:zona(24, y, 552, 78, function() if r.pos then self:le(r.id, r.pos) else self:ficha(r.id) end end) end end
    p:pagina(self.H - self.bh - 46, a, n, ir)
end

-- ---------- a aba do livro ----------
local function lerT(b) if D.fisico(b) then return D.situacao(b) == "lendo" and "Atualizar a página" or "Estou lendo" end return D.situacao(b) == "lendo" and "Continuar lendo" or cheia(b.reads) > 0 and "Ler novamente" or "Começar a ler" end
function Casa:le(id, pos) E.aoMudar = function() self:refaz("partial"); K.depois() end; E.abre(id, pos) end
-- ---------- aba do livro: um palco com o livro, que balança ao abrir e vira para mostrar a sinopse ----------
local INCL, VIRADO = -.4, math.pi + .12 -- inclinação de descanso e posição da contracapa
local PALCO, MEXE = { 156, 296 }, { 170, 150, 260, 282 } -- largura da capa e altura do centro; a parte da tela que se mexe
local function palavra(b) local s = D.situacao(b); return s == "lendo" and D.pct(b) .. "%" or s == "lido" and "Lido" or "Novo" end
-- passa o livro por uma lista de giros, um quadro de cada vez, redesenhando só a parte dele. Para sozinho se a tela mudar ou se o Kindle não der conta
function Casa:anima(t, giros, pausa, fim)
    local vez = {}; self.vez = vez; local i, lentos = 0, 0; local time = require("ui/time")
    local function quadro()
        if self.vez ~= vez or M.pilha[#M.pilha] ~= t or K.casa ~= self or not D.livros[t.id] then if self.vez == vez then self.vez = nil end if self.vez == nil then t.virando, t.giro = nil, nil end return end
        i = i + 1; if i > #giros or lentos > 1 or UIManager:getTopmostVisibleWidget() ~= self then self.vez = nil; t.giro = giros[#giros]; return fim() end
        t.giro = giros[i]; local a = time.now()
        if self.img and self.suja == false then C.palco(T.novo(self.img), t.id, palavra(D.livros[t.id].livro), 600, 472, T.cor(0xDA), t.giro, PALCO[1], PALCO[2], MEXE) else self.suja = true end
        if time.to_s(time.now() - a) > .7 then lentos = lentos + 1 end
        local d = Geom:new{ x = T.px(MEXE[1]), y = T.px(MEXE[2]), w = T.px(MEXE[3]), h = T.px(MEXE[4]) }; UIManager:setDirty(self, function() return "ui", d end); UIManager:scheduleIn(pausa, quadro)
    end
    quadro()
end
local function mexe() return B.aj("mexe") ~= false end
function Casa:balanca(t)
    local g = {}; for i = 1, 8 do g[i] = INCL + .14 * math.sin(i / 8 * 2 * math.pi) end
    self:anima(t, g, .34, function() self:refaz("partial") end)
end
function Casa:vira(t)
    if self.vez and t.virando then return end; local ida = not t.verso; local g = {}; for i = 1, 6 do local u = i / 7; u = u * u * (3 - 2 * u); g[i] = ida and INCL + (VIRADO - INCL) * u or VIRADO - (VIRADO - INCL) * u end
    local function fim() t.virando = nil; t.giro = nil; t.verso = ida or nil; self:refaz("full") end; if not mexe() then return fim() end
    t.virando = true; if ida then self:anima(t, g, .28, fim) else t.verso = nil; t.giro = VIRADO; self:refaz("full"); UIManager:scheduleIn(.5, function() self:anima(t, g, .28, fim) end) end
end
function Casa:p_ficha(p, t)
    local id = t.id; local b = D.livros[id].livro; local H = self.H; local l = t.lista or {}; local at; for i, x in ipairs(l) do if x == id then at = i end end
    if t.visto ~= id then t.visto = id; t.verso, t.giro, t.virando = nil, nil, nil; self.vez = nil; if mexe() then UIManager:scheduleIn(.8, function() if t.visto == id and M.pilha[#M.pilha] == t and not t.verso and not t.virando and K.casa == self then self:balanca(t) end end) end end
    local function vz(d) local n = at and l[at + d]; if n and D.livros[n] then t.id = n; self:refaz("full") end end
    self.lado = function(_, d) vz(d) end; self.vertical = function(s, d) if d == "south" then s:volta() elseif d == "north" then s:abre{ t = "info", id = id } end end
    local vs = t.verso; local hs = vs and H - 160 or 432; local rd, li = D.situacao(b) == "lendo", D.situacao(b) == "lido"
    if vs then C.palco(p, id, nil, 600, hs + 40, T.cor(0xDA), VIRADO, math.min(356, (hs - 90) / 1.545), hs / 2 + 2) else C.palco(p, id, palavra(b), 600, hs + 40, T.cor(0xDA), t.giro or INCL, PALCO[1], PALCO[2]) end
    p:zona(vs and 90 or 170, 64, vs and 420 or 260, hs - 64, function() self:vira(t) end)
    p:caixa(0, hs, 600.5, H - hs + 60, { r = 30, fundo = T.BRANCO })
    for _, q in ipairs{ { "x", 20, function() self:volta() end }, { "mark", 488, function() self:pastas(id) end }, { "dots", 540, function() self:opcoes(id) end } } do p:caixa(q[2], 18, 40, 40, { r = 20, fundo = T.BRANCO }); p:ico(q[1], q[2] + 7, 25, 26); p:zona(q[2] - 5, 10, 52, 56, q[3]) end
    local rec = D.recs["c:" .. id]; local acao = lerT(b) .. (not D.pronto(id) and not D.fisico(b) and rec and " (baixar " .. B.tam(rec.tam) .. ")" or ""); local function vaiAutor() M.aut = autor(b); M.gen = nil; M.st = ""; B.aj("vista", "grade"); M.pag.estante = 1; self:vai("estante") end
    if vs then p:txt(300, hs + 42, b.title, "L7", 23, { al = "c", max = 520 }); p:txt(300, hs + 65, autor(b), "I4", 15, { al = "c", max = 520, cor = T.CINZA }); return p:bot(40, hs + 88, 520, 46, acao, function() self:le(id) end, { cheio = true, t = 16.5 }) end
    local tam = 28; while tam > 20 and p:largura(b.title, "L7", tam) > 510 do tam = tam - 1 end; local y = hs + 48
    p:txt(300, y, b.title, "L7", tam, { al = "c", max = 530 }); local w = p:txt(294, y + 27, autor(b), "I5", 16, { al = "c", max = 440 }); p:ico("right", 298 + w / 2, y + 13, 16); p:zona(130, y + 8, 340, 30, vaiAutor)
    local pu = pub(b); local s = junta(pu and B.dec1(pu) .. (V(b.pub.n) and " (" .. B.num(b.pub.n) .. ")" or ""), (b.genres or {})[1], (V(b.nota) or 0) > 0 and "Sua nota: " .. B.notaTxt(b.nota))
    if s ~= "" then w = p:txt(300 + (pu and 11 or 0), y + 52, s, "I4", 15, { al = "c", max = 480, cor = T.CINZA }); if pu then p:ico("star", 300 - w / 2 - 11, y + 39, 16) end end
    -- até três números, sem caixas
    local c, n = D.total(b), D.pag(b, V(b.pos) or 0); local e = {}; local function num(a, x) if a and a ~= "" and #e < 3 then e[#e + 1] = { tostring(a), x } end end
    if rd then
        if c > 0 then num(B.num(n), "página atual"); num(B.num(math.max(0, c - n)), c - n == 1 and "página restante" or "páginas restantes") end
        num(Desc.falta(b), "para terminar"); if c > 0 then num(B.num(c), "páginas no total") end; num(D.pct(b) .. "%", "lido")
    else if c > 0 then num(B.num(c), c == 1 and "página" or "páginas") end; if li and cheia(b.reads) > 0 then num(cheia(b.reads), cheia(b.reads) == 1 and "leitura" or "leituras") end; num(V(b.year), "publicação"); num(V(b.fmt), "arquivo") end
    y = hs + 124; local L = 520 / math.max(1, #e); for i, q in ipairs(e) do local x = 40 + (i - .5) * L; p:txt(x, y + 26, q[1], "I7", 22, { al = "c", max = L - 12 }); p:txt(x, y + 47, q[2], "I4", 13.5, { al = "c", cor = T.CINZA }); if i > 1 then p:ret(40 + (i - 1) * L, y + 8, 1, 38, T.CLARO) end end
    if rd then y = hs + 192; p:caixa(40, y, 520, 6, { r = 3, fundo = T.cor(0xD6) }); p:caixa(40, y, math.max(6, 5.2 * math.min(100, D.pct(b))), 6, { r = 3, fundo = T.PRETO }) end
    y = hs + 218; p:bot(40, y, 520, 48, acao, function() self:le(id) end, { cheio = true, t = 17 }); y = y + 62; local nm = cheia(b.marks) + cheia(b.fitas); local tem = (V(b.nota) or 0) > 0; L = 520 / 3
    for i, q in ipairs{ { "mark", "Marcações" .. (nm > 0 and "  " .. nm or ""), function() self:abre{ t = "marcas", id = id } end }, { "star", tem and "Mudar nota" or "Dar nota", function() self:nota(id) end }, { "book", "Informações", function() self:abre{ t = "info", id = id } end } } do
        local x = 40 + (i - 1) * L; local X = x + (L - p:largura(q[2], "I5", 14.5) - 26) / 2; if q[1] == "star" then p:estrela(X, y + 10, 19, tem and 1 or 0) else p:ico(q[1], X, y + 10, 19) end; p:txt(X + 26, y + 25, q[2], "I5", 14.5); p:zona(x, y - 2, L, 50, q[3]) end
end
function Casa:mexe(id, f) f(D.livros[id].livro); D.salva(id); self:refaz(); K.depois() end
function Casa:pastas(id) local b = D.livros[id].livro; local l = {}; for _, x in ipairs(D.pastas()) do local tem = D.temPasta(b, x.id); l[#l + 1] = { x.n, function() self:mexe(id, function(q) local n = B.lista{}; for _, y in ipairs(q.pastas or {}) do if y ~= x.id then n[#n + 1] = y end end if not tem then n[#n + 1] = x.id end q.pastas = n end) end, tem } end menu("Pôr numa pasta", l) end
function Casa:nota(id) local l = {}; for n = 5, 1, -1 do l[#l + 1] = { string.rep("★", n), function() self:mexe(id, function(b) b.nota = n end) end, D.livros[id].livro.nota == n } end l[#l + 1] = { "Sem nota", function() self:mexe(id, function(b) b.nota = 0 end) end }; menu("Sua nota", l) end
function Casa:opcoes(id)
    local b = D.livros[id].livro; local foi = D.situacao(b) == "lido"; menu(b.title, {
        { lerT(b), function() self:le(id) end }, V(b.pos) and { "Ler do começo", function() self:le(id, 0) end }, { "Dar nota", function() self:nota(id) end },
        not foi and { "Marcar como lido", function() self:mexe(id, function(x) D.termina(x) end) end }, D.situacao(b) == "lendo" and { "Tirar de “Lendo”", function() self:mexe(id, function(x) x.started = false; x.pos = 0; x.opened = B.agora() end) end },
        D.pronto(id) and { "Tirar do Kindle (continua no Drive)", function() D.descarta(id); self:refaz() end }, D.pronto(id) and { "Baixar de novo", function() E.baixa(id, function() self:refaz() end) end } })
end

-- ---------- Mais informações ----------
local VAZIAS = {}; for w in ("sobre entre depois antes quando ainda outros outras muito muitos todos todas nesta neste desta deste seu sua seus suas como para pela pelo mais livro livros historia autor obra anos vida mundo grande tambem onde qual with from that this about their book story"):gmatch("%S+") do VAZIAS[w] = true end
local TERMOS = {}
local function termos(b) local k = b.title .. "|" .. #(V(b.desc) or ""); if TERMOS[k] then return TERMOS[k] end local o = {}; TERMOS[k] = o; for w in B.dobra(b.title .. " " .. (V(b.desc) or "")):gmatch("%w+") do if #w > 4 and not VAZIAS[w] then o[w] = true end end return o end
local function semelhantes(b)
    local n, tds = {}, D.todos(); for _, x in ipairs(tds) do for _, g in ipairs(x.genres or {}) do n[g] = (n[g] or 0) + 1 end end
    local meus, tt, o = {}, termos(b), {}; for _, g in ipairs(b.genres or {}) do meus[g] = true end
    for _, x in ipairs(tds) do if x.id ~= b.id and not (V(b.author) and B.dobra(autor(x)) == B.dobra(autor(b))) then
        local s, c, k = 0, 0, 0; for _, g in ipairs(x.genres or {}) do if meus[g] then c = c + 1; s = s + 2 + math.log(#tds / n[g]) end end for w in pairs(termos(x)) do if tt[w] then k = k + 1 end end
        s = s + math.min(2.4, k * .6); if c > 0 or s >= 1.8 then o[#o + 1] = { x = x, s = s } end end end
    table.sort(o, function(p, q) if p.s ~= q.s then return p.s > q.s end return p.x.id < q.x.id end); return o
end
local function parecidos(b) local r = {}; for i, q in ipairs(semelhantes(b)) do if i > 6 then break end r[i] = q.x end return r end
-- da estante e ainda não lidos, somando a semelhança com cada livro de que a pessoa gostou no ano
function sugeridos(l)
    local base = {}; for _, b in ipairs(l) do if (V(b.nota) or 0) >= 3.5 and #base < 8 then base[#base + 1] = b end end if #base == 0 then for i = 1, math.min(5, #l) do base[i] = l[i] end end
    local s, o = {}, {}; for _, b in ipairs(base) do for _, q in ipairs(semelhantes(b)) do if D.situacao(q.x) == "" and #(q.x.reads or {}) == 0 then if not s[q.x.id] then s[q.x.id] = 0; o[#o + 1] = q.x end s[q.x.id] = s[q.x.id] + q.s * math.max(1, V(b.nota) or 1) end end end
    table.sort(o, function(a, b) if s[a.id] ~= s[b.id] then return s[a.id] > s[b.id] end return a.id < b.id end); return o
end
-- total de páginas da edição de papel, digitado pela pessoa; fica só neste Kindle
function Casa:totalPags(id)
    local b = D.livros[id].livro; local n, meu = D.edicao(b); local function poe(v) local t = B.aj("totais") or B.objeto{}; t[id] = v; B.aj("totais", t); if v then B.aj("paginas", "impressas") end self:refaz() end
    local l = { { "Digitar o total do livro impresso", function() campo("Páginas do livro impresso", n and tostring(math.floor(n)) or "", "Olhe a última página numerada", "number", function(v) v = tonumber(v); if v and v >= 2 then poe(math.min(20000, math.floor(v))) end end) end } }
    if meu then l[#l + 1] = { (V(b.gb) and tonumber(V(b.gb.pags)) or 0) >= 2 and "Voltar ao total do Google Livros: " .. B.num(b.gb.pags) or "Apagar o total digitado", function() poe(B.nulo) end } end
    menu("Páginas de " .. b.title, l)
end
function Casa:p_info(p, t)
    local id = t.id; local b = D.livros[id].livro; self:topo(p, b.title); local v = V(b.nota) or 0
    p:txt(24, 84, v > 0 and "Sua nota: " .. B.notaTxt(v) or "Sua nota", "I4", 15, { cor = T.CINZA }); for i = 1, 5 do p:estrela(24 + (i - 1) * 32, 92, 28, math.max(0, math.min(1, v - i + 1))) end
    p:zona(20, 66, 200, 62, function(g) local x = (g.pos.x / T.escala() - 24) / 32; local n = math.max(.5, math.min(5, math.ceil(x * 2) / 2)); self:mexe(id, function(q) q.nota = q.nota == n and 0 or n end) end)
    p:txt(310, 84, "Nota do público", "I4", 15, { cor = T.CINZA }); local pu = pub(b); if pu then local w = p:txt(310, 114, B.dec1(pu), "I7", 22); p:txt(316 + w, 114, V(b.pub.n) and B.pl(b.pub.n, "voto", "votos") or "de 5", "I4", 15) else p:txt(310, 112, "Sem nota", "I4", 15) end
    local det = {}; local function f(a, x) if x and x ~= "" then det[#det + 1] = { a, tostring(x) } end end
    f("Gênero", table.concat(b.genres or {}, ", ")); f("Formato", V(b.fmt)); if b.kind == "texto" then det[#det + 1] = { "Páginas", D.impressas(b) and B.num(D.total(b)) .. " no livro impresso" or B.num(D.conta(b)) .. " no aplicativo", function() self:totalPags(id) end } elseif D.conta(b) > 0 then f("Páginas", B.num(D.conta(b))) end f("Ano", V(b.year)); f("Leituras", cheia(b.reads)); local rec = D.recs["c:" .. id]; if not D.fisico(b) then f("No Kindle", D.pronto(id) and "Baixado" or rec and "Não baixado, " .. B.tam(rec.tam) or "Não baixado") end
    local yd = self.H - 18 - #det * 32; p:txt(24, yd - 12, "Detalhes", "I7", 17); for i, x in ipairs(det) do local y = yd + (i - 1) * 32; p:ret(24, y, 552, 1); p:txt(24, y + 22, x[1], "I4", 15, { cor = T.CINZA }); p:txt(x[3] and 554 or 576, y + 22, x[2], "I6", 15, { al = "r", max = 380 }); if x[3] then p:ico("right", 558, y + 7, 18); p:zona(24, y, 552, 32, x[3]) end end
    local y, lim = 142, yd - 34; local mesmos = {}; if V(b.author) then for _, x in ipairs(D.todos()) do if x.id ~= id and B.dobra(autor(x)) == B.dobra(autor(b)) then mesmos[#mesmos + 1] = x end end end; local par = parecidos(b); local filas = (#mesmos > 0 and 1 or 0) + (#par > 0 and 1 or 0)
    local sin = V(b.desc); if sin then p:txt(24, y + 14, "Sinopse", "I7", 17); local cab = math.max(2, math.floor((lim - filas * 122 - y - 30) / 23)); y = y + 26 + p:par(24, y + 24, 552, (sin:gsub("%s+", " ")), "L4", 16, { linhas = cab, lh = .42, al = "justify" }) + 14; p:zona(24, 142, 552, y - 142, function() UIManager:show(require("ui/widget/textviewer"):new{ title = "Sinopse", text = sin, justified = true }) end) end
    local function fila(tit, l) if #l == 0 or y + 118 > lim + 12 then return end p:txt(24, y + 14, tit, "I7", 17, { max = 552 }); for i = 1, math.min(l == par and 6 or 6, #l) do local x = l[i]; capa(p, x.id, 24 + (i - 1) * 94, y + 26, 54, function() M.pilha = {}; self:abre{ t = "ficha", id = x.id, lista = { x.id } } end) end if #l == 1 then p:txt(92, y + 72, l[1].title, "I6", 15, { max = 480 }) elseif #l == 2 then p:txt(24 + 94 * 2, y + 60, l[1].title, "I6", 14.5, { max = 360 }); p:txt(24 + 94 * 2, y + 82, l[2].title, "I6", 14.5, { max = 360 }) end y = y + 122 end
    fila("Mais livros de " .. autor(b), mesmos); fila("Livros parecidos", par)
end

-- ---------- Marcações ----------
function Casa:p_marcas(p, t)
    local id = t.id; local b = D.livros[id].livro; self:topo(p, "Marcações"); t.f = t.f or "todas"; local x = 24
    for _, c in ipairs{ { "todas", "Todas" }, { "nota", "Com observação" }, { "fita", "Páginas" } } do x = x + 8 + p:chip(x, 66, c[2], t.f == c[1], function() t.pg = 1; t.f = c[1]; self:refaz() end) end
    local l = {}; if t.f ~= "fita" then for _, m in ipairs(b.marks or {}) do if D.SENTIDO[m.c] and (t.f == "todas" or V(m.nt)) then l[#l + 1] = m end end end
    if t.f == "fita" or t.f == "todas" then for _, f in ipairs(b.fitas or {}) do l[#l + 1] = { a = f, fita = true, s = D.capitulo(b, f) or "Página marcada" } end end
    table.sort(l, function(a, c) if a.a ~= c.a then return a.a < c.a end return tostring(a.id) < tostring(c.id) end)
    if #l == 0 then return p:par(24, 124, 552, "Nada por aqui ainda. Durante a leitura, segure o dedo no texto e arraste para marcar um trecho.", "I4", 16, { cor = T.CINZA }) end
    -- cada cartão tem a altura do próprio texto: descobre em que página cada um cai
    local fim = self.H - 54; local pgs, y = { {} }, 114
    for _, m in ipairs(l) do local a = p:par(0, 0, 516, V(m.s) or "", "L4", 18, { linhas = 6, lh = .4, so = "medir" }); local nt = V(m.nt); local bn = nt and p:par(0, 0, 516, nt, "I6", 15, { linhas = 4, lh = .35, so = "medir" }) or 0; local h = 44 + a + 14 + (nt and bn + 18 or 0); if y + h > fim and #pgs[#pgs] > 0 then pgs[#pgs + 1] = {}; y = 114 end table.insert(pgs[#pgs], { m, y, h, a }); y = y + h + 14 end
    t.pg = math.max(1, math.min(#pgs, t.pg or 1)); local function ir(n) if n >= 1 and n <= #pgs then t.pg = n; self:refaz("partial") end end; self.lado = function(_, d) ir(t.pg + d) end
    for _, q in ipairs(pgs[t.pg]) do local m, Y, h, a = q[1], q[2], q[3], q[4]; p:caixa(24, Y, 552, h, { r = 18, traco = 2 }); p:txt(42, Y + 27, "Página " .. B.num(D.pag(b, m.a)), "I6", 14.5, { cor = T.CINZA }); if m.fita then p:ico("mark", 536, Y + 13, 19) end; p:par(42, Y + 38, 516, V(m.s) or "", "L4", 18, { linhas = 6, lh = .4 })
        if V(m.nt) then p:ret(42, Y + 46 + a, 516, 1); p:par(42, Y + 54 + a, 516, m.nt, "I6", 15, { linhas = 4, lh = .35 }) end; p:zona(24, Y, 552, h, function() self:le(id, m.a) end) end
    p:pagina(self.H - 50, t.pg, #pgs, ir)
end

-- ---------- Google Drive ----------
local DIZ = { ok = "Tudo salvo", sinc = "Sincronizando", espera = "Há mudanças para salvar", fora = "Sem conexão", entrar = "Falta entrar no Google", erro = "Não terminou", conta = "Precisa de você", ["local"] = "Pronto" }
local function lin(p, y, a, v) p:ret(24, y, 552, 1); p:txt(24, y + 31, a, "I4", 16, { cor = T.CINZA }); p:txt(576, y + 31, v, "I6", 16, { al = "r", max = 360 }) end
function Casa:p_drive(p)
    self:topo(p, "Google Drive")
    if not G.ligado() then p:par(24, 76, 552, "Seus livros, marcações, notas e o ponto da leitura vêm do seu Google Drive e ficam iguais em todos os aparelhos em que você entrar com a mesma conta.", "I4", 16.5); p:bot(24, 190, 230, 44, "Entrar com Google", function() self:abre{ t = "google" } end, { cheio = true }); return p:par(24, 256, 552, "O acesso só alcança arquivos criados pelo Livros e pelo Folha, nunca o resto do seu Drive.", "I4", 15, { cor = T.CINZA }) end
    local n = 0; for id in pairs(D.livros) do if S.mudou(id) then n = n + 1 end end
    p:caixa(24, 72, 552, 78, { r = 18, traco = 2, cor = T.CLARO }); p:ico("nuvem", 42, 94, 34); p:txt(92, 106, DIZ[S.st == "ok" and n > 0 and "espera" or S.st] or "Pronto", "I7", 18); p:txt(92, 130, S.passo ~= "" and S.passo or "Última vez: " .. B.quando(B.aj("ultima")), "I4", 15, { max = 470 })
    if S.st == "conta" and S.outra then
        p:par(24, 166, 552, "Este Kindle usa os livros de " .. tostring(S.outra.antiga) .. ". Você entrou com " .. S.outra.email .. ". Nada foi alterado.", "I4", 16); p:bot(24, 226, 220, 42, "Entrar com a de antes", function() G.sai(); self:abre{ t = "google" } end, { cheio = true }); p:bot(256, 226, 200, 42, "Usar esta conta", function()
            UIManager:show(ConfirmBox:new{ text = "Os livros de " .. tostring(S.outra.antiga) .. " saem deste Kindle e entram os de " .. S.outra.email .. ". No Drive, nada muda.", ok_text = "Usar esta conta", cancel_text = "Cancelar", ok_callback = function() local o = S.outra; for id in pairs(D.livros) do C.esquece(id) end D.zera(); G.poeConta(o.id, o.email); S.outra = nil; S.contaOk = nil; K.sinc(true) end }) end); return
    end
    p:bot(24, 168, 210, 44, S.rodando and "Sincronizando…" or "Sincronizar agora", function() K.sinc(true) end, { cheio = true })
    if S.st == "entrar" then p:bot(248, 168, 210, 44, "Entrar com Google", function() self:abre{ t = "google" } end) end
    lin(p, 236, "Conta", G.conta() or "…"); lin(p, 284, "Livros", tostring(#D.todos())); lin(p, 332, "Para salvar", n > 0 and B.pl(n, "livro", "livros") or "Nada"); local on = B.aj("auto") ~= false; lin(p, 380, "Sincronizar sozinho", on and "Ligado" or "Desligado"); p:zona(24, 380, 552, 48, function() B.aj("auto", not on); self:refaz() end); p:ret(24, 428, 552, 1)
    p:par(24, 442, 552, "Sozinho, ele sincroniza ao abrir, ao fechar um livro e quando o Wi‑Fi conecta. Para adicionar ou excluir livros, use o aplicativo no celular ou no computador.", "I4", 15, { cor = T.CINZA })
    p:bot(24, 540, 150, 40, "Desconectar", function() UIManager:show(ConfirmBox:new{ text = "Os livros continuam neste Kindle e no Drive. Só param de se atualizar um com o outro.", ok_text = "Desconectar", cancel_text = "Cancelar", ok_callback = function() if S.rodando then S.parar = true end local id, em = G.contaId(), G.conta(); G.sai(); if id then G.poeConta(id, em) end S.contaOk = nil; S.st = "local"; S.passo = ""; self:refaz() end }) end)
end
local function mesmoPedido(t) for _, x in ipairs(M.pilha) do if x == t then return true end end return false end
function Casa:p_google(p, t)
    self:topo(p, "Entrar com Google")
    if not G.credencial() then
        p:txt(24, 96, "Falta a credencial do Google", "I7", 19); p:par(24, 110, 552, "Ela é um arquivo pequeno, criado uma vez só na sua conta do Google Cloud, no mesmo projeto do Folha.\n\n1. No computador, siga o guia do repositório livros-kindle e baixe o arquivo client_secret….json.\n\n2. Ligue o Kindle ao computador pelo cabo.\n\n3. Copie o arquivo para a pasta koreader/livros do Kindle.\n\n4. Desligue o cabo e toque em Tentar de novo.", "I4", 16.5); p:bot(24, 440, 200, 44, "Tentar de novo", function() self:refaz() end, { cheio = true }); K.qr(p, "https://github.com/eusaturnio/livros-kindle#credencial", 380, 440, 170); return p:txt(465, 636, "Guia no celular", "I4", 14, { al = "c" }) end
    if t.erro then p:par(24, 90, 552, t.erro, "I4", 17); return p:bot(24, 220, 200, 44, "Tentar de novo", function() t.erro = nil; t.pedido = nil; self:refaz() end, { cheio = true }) end
    if not t.pedido then
        p:txt(300, 330, "Pedindo um código ao Google…", "I5", 17, { al = "c" }); p:par(70, 346, 460, "Isto precisa de Wi‑Fi.", "I4", 15, { al = "center", cor = T.CINZA }); p:bot(210, 400, 180, 42, "Tentar de novo", function() t.pedindo = nil; self:refaz() end); if t.pedindo then return end t.pedindo = true
        UIManager:scheduleIn(.2, function() NetworkMgr:runWhenOnline(function()
            if not mesmoPedido(t) then return end
            local ok, r = pcall(G.comeca); t.pedindo = nil; if not ok then t.erro = tostring(r); return self:refaz() end t.pedido = r; self:refaz()
            local function olha()
                if not mesmoPedido(t) or t.pedido ~= r then return end if os.time() > r.fim then t.erro = "O código venceu. Peça outro."; return self:refaz() end
                local ok2, s = pcall(G.confere, r); if not ok2 then if type(s) == "table" and s.k == "rede" then return UIManager:scheduleIn(r.passo + 5, olha) end t.erro = tostring(s); return self:refaz() end
                if s == "ok" then M.pilha = {}; S.contaOk = nil; self:vai("inicio"); return K.sinc(true) end if s == "devagar" then r.passo = r.passo + 5 end UIManager:scheduleIn(r.passo, olha)
            end; UIManager:scheduleIn(r.passo, olha)
        end) end); return
    end
    K.qr(p, t.pedido.url, 190, 72, 220); for i, s in ipairs{ "No celular, aponte a câmera para o QR code ou abra " .. t.pedido.url:gsub("^https?://", ""):gsub("^www%.", ""), "Digite o código abaixo", "Escolha a mesma conta do Livros" } do local y = 318 + (i - 1) * 54; p:caixa(32, y, 38, 38, { r = 19, fundo = T.PRETO }); p:txt(51, y + 25, tostring(i), "I7", 17, { al = "c", cor = T.BRANCO }); local a = p:par(0, 0, 480, s, "I4", 17, { lh = .3, so = "medir" }); p:par(88, y + 19 - a / 2, 480, s, "I4", 17, { lh = .3 }) end
    p:caixa(32, 492, 536, 100, { r = 18, traco = 3 }); p:txt(300, 520, "Seu código", "I4", 15, { al = "c" }); p:txt(300, 570, t.pedido.codigo, "I7", 42, { al = "c" }); p:txt(300, 626, "Esperando a confirmação no celular…", "I4", 15.5, { al = "c" }); p:bot(32, self.H - 66, 536, 42, "Cancelar", function() self:volta() end)
end
function K.qr(p, s, x, y, w) local q = require("ui/widget/qrwidget"):new{ text = s, width = T.px(w), height = T.px(w) }; if q.image then local g = q.image:getWidth(); p.bb:blitFrom(q.image, T.px(x) + math.floor((T.px(w) - g) / 2), T.px(y), 0, 0, g, g) end q:free() end

-- ---------- Ajustes, por categorias ----------
local CATS = { { "conta", "Conta e sincronização", "Google Drive, Wi‑Fi e sincronizar sozinho", "nuvem" }, { "tela", "Tela", "Cards do Início, letra, descanso e barra de baixo", "tela" }, { "livros", "Livros e leitura", "Meta, contagem de páginas, fonte e margens", "book" }, { "sistema", "Sistema", "Atualizações, abrir com o KOReader e sair", "gear" } }
function Casa:p_ajustes(p)
    self:topo(p, "Ajustes"); local y = 76
    if K.nova then p:caixa(24, y, 552, 96, { r = 18, traco = 2, cor = T.CLARO }); p:txt(42, y + 32, "Atualização disponível" .. (K.nova.versao and ": " .. K.nova.versao or ""), "I7", 17); p:txt(42, y + 58, K.nova.nota, "I4", 15, { max = 330 }); p:txt(42, y + 80, "Seus livros e marcações continuam como estão.", "I4", 14, { max = 330, cor = T.CINZA }); p:bot(420, y + 28, 138, 40, "Atualizar", function() K.instala() end, { cheio = true }); y = y + 112 end
    for _, c in ipairs(CATS) do p:caixa(24, y, 552, 88, { r = 18, traco = 2, cor = T.CLARO }); p:caixa(42, y + 20, 48, 48, { r = 24, fundo = T.cor(0xE4) }); p:ico(c[4], 54, y + 32, 24); p:txt(108, y + 40, c[2], "I7", 17.5); p:txt(108, y + 63, c[3], "I4", 14.5, { cor = T.CINZA, max = 420 }); p:ico("right", 540, y + 33, 22); p:zona(24, y, 552, 88, function() self:abre{ t = "cat", c = c } end); y = y + 102 end
    p:txt(300, y + 20, "Livros " .. A.versao().v, "I4", 14, { al = "c", cor = T.CINZA })
end
function Casa:p_cat(p, t)
    self:topo(p, t.c[2]); local y, qual = 76, t.c[1]
    local function l(a, b, f) p:ret(24, y, 552, 1, T.CLARO); p:txt(24, y + 35, a, "I6", 16.5, { max = 380 }); if b then p:txt(f and 552 or 576, y + 35, b, "I4", 15, { al = "r", max = 250, cor = T.CINZA }) end if f then p:ico("right", 556, y + 19, 20); p:zona(24, y, 552, 58, f) end y = y + 58 end
    local function fim(s) p:ret(24, y, 552, 1, T.CLARO); if s then p:par(24, y + 14, 552, s, "I4", 15, { cor = T.CINZA }) end end
    if qual == "conta" then
        local on = B.aj("auto") ~= false; local ok, wf = pcall(function() return NetworkMgr:isWifiOn() end)
        l("Google Drive", G.ligado() and (G.conta() or "Conectado") or "Entrar", function() self:abre{ t = "drive" } end); l("Sincronizar sozinho", on and "Ligado" or "Desligado", function() B.aj("auto", not on); self:refaz() end)
        l("Wi‑Fi", ok and wf and "Ligado" or "Desligado", function() if ok and wf then NetworkMgr:toggleWifiOff(function() self:refaz() end, true) else NetworkMgr:toggleWifiOn(function() self:refaz() end, false, true) end end); fim()
    elseif qual == "tela" then
        if Device:hasFrontlight() then local pw = Device:getPowerDevice(); p.mg = 24; p:regua(y + 28, "Brilho", pw:frontlightIntensity(), pw.fl_min, pw.fl_max, 1, function(v) pw:setIntensity(v); UIManager:scheduleIn(.1, function() self:refaz() end) end); y = y + 58 end
        local q, um = cards(); l("Cards do Início", (q == "dois" and "Os dois, " or q == "meta" and "Só a meta, " or "Só os lidos, ") .. (um and "1×2" or "1×1"), function() self:abre{ t = "cards" } end); l("Livro em movimento", B.aj("mexe") ~= false and "Ligado" or "Desligado", function() B.aj("mexe", B.aj("mexe") == false); self:refaz() end)
        l("Barra de baixo", "Ordem e tamanho", function() self:abre{ t = "barra" } end); l("Tela de descanso", (function() for _, x in ipairs(Desc.MODOS) do if x[1] == Desc.modo() then return x[2] end end end)(), function() self:abre{ t = "descanso" } end)
        l("Letra dos menus", B.aj("letra") or "Inter", function() local m = {}; for _, n in ipairs{ "Inter", "Amazon Ember", "Atkinson", "Lexend" } do if T.arquivo(n) then m[#m + 1] = { n, function() B.aj("letra", n); T.menu(n); self:refaz() end, (B.aj("letra") or "Inter") == n } end end menu("Letra dos menus", m) end)
        l("Letras mais nítidas", B.aj("nitida") ~= false and "Ligado" or "Desligado", function() B.aj("nitida", B.aj("nitida") == false); T.nitida(B.aj("nitida")); self:refaz("full") end); fim()
    elseif qual == "livros" then
        local o = Letra.le(); l("Meta de leitura", (function() local m = D.metas(); return m[m.u] .. (m.u == "pag" and " páginas" or " minutos") .. " por dia" end)(), function() self:meta() end)
        l("Contagem de páginas", B.aj("paginas") ~= "app" and "Livro impresso" or "Aplicativo Livros", function() B.aj("paginas", B.aj("paginas") ~= "app" and "app" or "impressas"); self:refaz() end); l("Texto dos livros", o.fonte .. ", tamanho " .. tostring(o.tam):gsub("%.", ","), function() self:abre{ t = "letra" } end); fim("Fonte, margens, espaços e alinhamento valem para todos os livros de texto. Durante a leitura, a mesma janela abre em Aa.\n\nLivro impresso usa o total de páginas do Google Livros. Se faltar ou for de outra edição, digite o seu em Mais informações, na linha Páginas. A meta diária continua contando como no aplicativo.")
    else
        local md = B.aj("atualizar") or "avisar"; local MD = { avisar = "Avisar antes", sozinho = "Atualizar sozinho", nunca = "Desligado" }
        l("Atualizações pelo GitHub", MD[md], function() local m = {}; for _, k in ipairs{ "avisar", "sozinho", "nunca" } do m[#m + 1] = { MD[k], function() B.aj("atualizar", k); self:refaz() end, md == k } end menu("Quando houver uma versão nova", m) end)
        l("Procurar atualização agora", "Versão " .. A.versao().v, function() K.procura(true) end); l("Abrir junto com o KOReader", B.aj("inicio") ~= false and "Sim" or "Não", function() B.aj("inicio", B.aj("inicio") == false); self:refaz() end)
        l("Sair para o KOReader", nil, function() K.sai() end); fim("Para voltar ao Livros depois de sair, abra o menu do KOReader, na aba da lupa, e toque em Livros.")
    end
end
function Casa:p_barra(p)
    self:topo(p, "Barra de baixo"); local o, tam = barra(); p.mg = 24; p:regua(100, "Tamanho", tam, 1, #BARRA, 1, function(v) poeBarra(o, v); self:refaz() end, tam .. " de " .. #BARRA)
    p:txt(24, 168, "Ordem", "I7", 17); p:txt(576, 168, "Toque nas setas para mover", "I4", 14, { al = "r", cor = T.CINZA }); local y = 184
    local function troca(i, k) o[i], o[k] = o[k], o[i]; poeBarra(o, tam); self:refaz() end
    for i, a in ipairs(o) do p:ret(24, y, 552, 1, T.CLARO); p:txt(34, y + 37, tostring(i), "I7", 16, { cor = T.CINZA }); p:ico(a[3], 66, y + 17, 26); p:txt(108, y + 37, a[2], "I6", 17); if i > 1 then p:ico("cima", 472, y + 16, 28); p:zona(456, y, 60, 60, function() troca(i, i - 1) end) end if i < #o then p:ico("baixo", 534, y + 16, 28); p:zona(518, y, 60, 60, function() troca(i, i + 1) end) end y = y + 60 end
    p:ret(24, y, 552, 1, T.CLARO); p:bot(24, y + 22, 180, 40, "Voltar ao padrão", function() B.aj("barra", B.nulo); self:refaz() end); p:txt(300, y + 108, "A barra abaixo já mostra como fica", "I4", 14.5, { al = "c", cor = T.CINZA }); self:nav(p, true)
end
-- amostra do texto dos livros, com a janela Aa por cima
local AMOSTRA = "Uma noite destas, vindo da cidade para o Engenho Novo, encontrei no trem da Central um rapaz aqui do bairro, que eu conheço de vista e de chapéu. Cumprimentou-me, sentou-se ao pé de mim, falou da lua e dos ministros, e acabou recitando-me versos. A viagem era curta, e os versos pode ser que não fossem inteiramente maus."
function Casa:p_letra(p, t)
    self:topo(p, "Texto dos livros"); local o = Letra.le(); local k = Device.screen:scaleBySize(1000) / 1000 / T.escala(); local mg = o.marg * k
    p:par(mg, 74, 600 - 2 * mg, AMOSTRA, T.arquivo(o.fonte, o.peso >= 4) or T.arquivo(o.fonte) or "L4", o.tam * k, { linhas = math.max(2, math.floor(370 / (o.tam * k * 1.46 * o.linha / 100))), lh = math.max(.05, 1.46 * o.linha / 100 - 1), al = o.alin == "l" and "left" or o.alin == "c" and "center" or "justify" })
    p:bot(24, self.H - 60, 552, 42, "Mudar o texto", function() t.ja = nil; self:refaz() end)
    if not t.ja then t.ja = true; UIManager:nextTick(function() if K.casa and M.pilha[#M.pilha] == t then Letra.abre(nil, function() self:refaz() end, function() self:refaz() end) end end) end
end

-- ---------- Tela de descanso ----------
function Casa:p_descanso(p, t)
    self:topo(p, "Tela de descanso"); p:txt(24, 84, "O que aparece quando o Kindle dorme com o KOReader aberto.", "I4", 15.5, { cor = T.CINZA, max = 552 })
    local id, modo = Desc.livro(), Desc.modo(); local ch = tostring(id) .. T.escala() .. tostring(B.aj("descansoMarcas")); if t.ch ~= ch then t.ch = ch; t.mini = {}; for i, m in ipairs(Desc.MODOS) do t.mini[i] = Desc.miniatura(m[1], id, 158) end end
    local hm = 158 * T.altura() / 600; local hc = hm + 86
    for i, m in ipairs(Desc.MODOS) do local x = 24 + (i - 1) * 189; local on = m[1] == modo; p:caixa(x, 106, 174, hc, { r = 16, traco = on and 4 or 2, cor = on and T.PRETO or T.CLARO }); local g = t.mini[i]; if g then local X, Y = T.px(x + 8), T.px(115); p.bb:blitFrom(g, X, Y, 0, 0, g:getWidth(), g:getHeight()); p.bb:paintBorder(X, Y, g:getWidth(), g:getHeight(), 1, T.CLARO) end
        p:txt(x + 87, 106 + hm + 38, m[2], "I7", 15.5, { al = "c" }); p:txt(x + 87, 106 + hm + 58, m[3], "I4", 13, { al = "c", max = 160, cor = T.CINZA }); if on then p:caixa(x + 144, 94, 28, 28, { r = 14, fundo = T.PRETO }); p:ico("check", x + 149, 99, 18, true) end
        p:zona(x, 100, 174, hc + 6, function() if not on then B.aj("descanso", m[1]); self:refaz() end end) end
    local y = 106 + hc + 22; local mk, sem = B.aj("descansoMarcas") ~= false, B.aj("descansoSem") ~= "ko"
    for _, q in ipairs{ { "Mostrar as últimas marcações", mk and "Sim" or "Não", function() B.aj("descansoMarcas", not mk); self:refaz() end }, { "Quando não houver livro aberto", sem and "Último lido" or "Tela do KOReader", function() B.aj("descansoSem", sem and "ko" or "ultimo"); self:refaz() end } } do p:ret(24, y, 552, 1); p:txt(24, y + 31, q[1], "I6", 16, { max = 370 }); p:txt(552, y + 31, q[2], "I4", 15, { al = "r", max = 200, cor = T.CINZA }); p:ico("right", 556, y + 15, 20); p:zona(24, y, 552, 50, q[3]); y = y + 50 end
    p:ret(24, y, 552, 1); if id and modo ~= "ko" then p:bot(24, y + 18, 170, 40, "Ver como fica", function() Desc.previa(modo, id) end, { cheio = true }); y = y + 58 end
    p:par(24, y + 16, 552, not Desc.pode() and "Este Kindle tem os anúncios da Amazon na tela de bloqueio, e o KOReader não consegue trocar essa tela. A escolha fica guardada, mas só vale sem os anúncios." or "As marcações ficam visíveis para quem pegar o Kindle. O tempo, os dias e o ritmo de cada livro começaram a ser contados na versão 1.2.0.", "I4", 14.5, { cor = T.CINZA })
end

-- ---------- painel e notificações ----------
function K.painel() if K.casa and not N.painel then N.abre{ sincroniza = function(f) K.fimSinc = f; K.sinc(true) end, sincronizando = function() return S.rodando end, ajustes = function() if K.casa then M.pilha = {}; K.casa:abre{ t = "ajustes" } end end, fechou = function() if K.casa then K.casa.suja = true end end } end end
T.aoPuxar = function() if E.lendo() then E.painel() else K.painel() end end
local function naCasa(f) return function(a) if K.casa then M.pilha = {}; f(a) else E.aoAbrirCasa = function() M.pilha = {}; f(a) end; E.sai() end end end
E.aoAjustes = function() naCasa(function() K.casa:abre{ t = "ajustes" } end)() end
N.acao = { novos = naCasa(function(a) if a.id and D.livros[a.id] then K.casa:ficha(a.id) else M.st = ""; M.gen = nil; M.aut = nil; M.foco = 1; B.aj("ordem", "recentes"); K.casa:vai("estante") end end), lido = naCasa(function(a) if D.livros[a.id] then K.casa:ficha(a.id) end end), versao = naCasa(function() K.casa:abre{ t = "ajustes" } end), drive = naCasa(function() K.casa:abre{ t = "drive" } end), meta = naCasa(function() K.casa:vai("inicio") end) }
-- compara a estante antes e depois de sincronizar
local function retrato() local o, n = {}, 0; for id, d in pairs(D.livros) do o[id] = { V(d.livro.pos) or 0, #(d.livro.marks or {}) }; n = n + 1 end return o, n end
local function conta(antes, n)
    if n == 0 then local t = #D.todos(); if t > 0 then N.poe("novos", "novos", "Sua estante chegou", B.pl(t, "livro veio", "livros vieram") .. " do Google Drive.") end return end
    local nv = {}; for _, b in ipairs(D.todos()) do local a = antes[b.id]; if not a then nv[#nv + 1] = b elseif (V(b.pos) or 0) ~= a[1] and D.situacao(b) == "lendo" and not S.mudou(b.id) then N.poe("lido", "lido:" .. b.id, b.title, "Você leu em outro aparelho. Agora está na página " .. B.num(D.pag(b, V(b.pos) or 0)) .. ".", b.id) end end
    if #nv == 1 then N.poe("novos", "novos", "Livro novo na estante", nv[1].title, nv[1].id) elseif #nv > 1 then N.poe("novos", "novos", #nv .. " livros novos na estante", nv[1].title .. ", " .. nv[2].title .. (#nv > 2 and " e mais" or "")) end
end

-- ---------- quem manda ----------
function K.refaz(m) if K.casa then K.casa:refaz(m) end end
local function agenda(f) UIManager:scheduleIn(.03, f) end
local ult = 0
S.aoReceber = function() if K.casa and #M.pilha == 0 then K.refaz() end end
S.aoAndar = function() if K.casa and os.time() - ult >= 3 and (M.aba == "inicio" and #M.pilha == 0 or #M.pilha > 0 and M.pilha[#M.pilha].t == "drive") then ult = os.time(); K.refaz() end end
S.aoTrocarCapa = function(id) C.esquece(id) end
function K.sinc(aMao)
    if S.rodando then return end
    if not G.ligado() then if aMao and K.casa then K.casa:abre{ t = "google" } end return end
    local function vai()
        local antes, quantos = retrato(); UIManager:preventStandby(); if not S.roda(agenda, function(ok, e)
            UIManager:allowStandby(); collectgarbage()
            if ok then N.tira("drive"); conta(antes, quantos) elseif S.st == "entrar" then N.poe("drive", "drive", "Entre com o Google de novo", "O acesso ao Drive venceu ou foi retirado.") elseif S.st == "erro" then N.poe("drive", "drive", "A sincronização não terminou", tostring(e)) end
            if K.fimSinc then local f = K.fimSinc; K.fimSinc = nil; f(ok) end
            K.refaz(); if ok then K.tenta = 0; K.procura() end
            -- alguém gravou no meio do caminho: junta e tenta de novo, com calma
            if not ok and type(e) == "table" and e.k == "depois" and (K.tenta or 0) < 5 then K.tenta = (K.tenta or 0) + 1; UIManager:scheduleIn(4 * K.tenta, function() if K.casa then K.sinc() end end) end
        end) then UIManager:allowStandby() end; K.refaz()
    end
    if aMao then K.tenta = 0; NetworkMgr:runWhenOnline(vai) elseif B.aj("auto") ~= false and E.conectado() then vai() end
end
-- depois de uma mudança feita aqui, espera um pouco para juntar várias num envio só
function K.depois() if K.t then UIManager:unschedule(K.t) end K.t = function() K.t = nil; if K.casa then K.sinc() end end; UIManager:scheduleIn(8, K.t) end

function K.procura(aMao)
    local function vai()
        local ok, n = pcall(A.procura, aMao); R.fecha()
        if not ok then if aMao then E.diz(tostring(n)) end return logger.info("Livros: atualização", tostring(n)) end
        K.nova = n; if n then N.poe("versao", "versao", "Atualização do Livros" .. (n.versao and ": " .. n.versao or ""), n.nota) else N.tira("versao") end K.refaz(); if not n then if aMao then E.diz("O Livros já está na versão mais nova.", 3) end return end
        if not aMao and B.aj("atualizar") == "sozinho" then return K.instala(true) end
        if aMao or B.aj("recusou") ~= n.commit then UIManager:show(ConfirmBox:new{ text = "Há uma atualização do Livros" .. (n.versao and ", a versão " .. n.versao or "") .. ".\n\n" .. n.nota .. "\n\nLeva menos de um minuto, e o KOReader reinicia no fim. Seus livros e marcações continuam como estão.", ok_text = "Atualizar", cancel_text = "Depois", ok_callback = function() K.instala() end, cancel_callback = function() B.aj("recusou", n.commit) end }) end
    end
    if aMao then NetworkMgr:runWhenOnline(vai) elseif B.aj("atualizar") ~= "nunca" and E.conectado() and B.agora() - (B.aj("procurou") or 0) > 6 * 36e5 then UIManager:scheduleIn(1, vai) end
end
function K.instala()
    NetworkMgr:runWhenOnline(function()
        if S.rodando then S.parar = true end
        local m = require("ui/widget/infomessage"):new{ text = "Atualizando o Livros…", dismissable = false }; UIManager:show(m); UIManager:forceRePaint()
        local ok, e = pcall(A.instala, K.nova); UIManager:close(m); if not ok then return E.diz(tostring(e)) end
        UIManager:show(require("ui/widget/infomessage"):new{ text = "Livros atualizado. Reiniciando…" }); UIManager:forceRePaint(); UIManager:scheduleIn(1, function() UIManager:restartKOReader() end)
    end)
end

function K.mostra()
    if K.casa then return end
    if not D.bib then D.carrega() end
    S.st = G.ligado() and (S.st == "local" and "espera" or S.st) or "local"
    K.casa = Casa:new{ fechou = function() K.casa = nil end }; UIManager:show(K.casa, "full"); if E.aoAbrirCasa then local f = E.aoAbrirCasa; E.aoAbrirCasa = nil; UIManager:nextTick(f) end
    local function minuto() if K.casa and K.min == minuto then if UIManager:getTopmostVisibleWidget() == K.casa and #M.pilha == 0 and not S.rodando then K.refaz() end UIManager:scheduleIn(60, minuto) end end; K.min = minuto; UIManager:scheduleIn(60 - os.time() % 60, minuto)
    UIManager:scheduleIn(1, function() if K.casa then K.sinc() end end)
end
function K.fecha() if K.casa then UIManager:close(K.casa) end end
function K.sai() K.saiu = true; K.fecha(); UIManager:setDirty("all", "full") end
return K
