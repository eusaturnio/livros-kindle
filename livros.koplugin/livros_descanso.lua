--[[ Livros no Kindle: a Tela de descanso, o que o Kindle mostra enquanto dorme.
     Quem mostra e esconde é o KOReader; aqui só trocamos a imagem dele pela capa do livro atual ou pelas estatísticas da leitura. ]]
local BB = require("ffi/blitbuffer")
local ffi = require("ffi")
local Device = require("device")
local RenderImage = require("ui/renderimage")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local B = require("livros_base")
local C = require("livros_capa")
local D = require("livros_dados")
local T = require("livros_tela")
local Screen = Device.screen
local V = B.v

local R = {}
R.MODOS = { { "capa", "Livro atual", "A capa em tela cheia" }, { "estat", "Estatísticas", "Progresso e marcações" }, { "ko", "Do KOReader", "Como já estava" } }
function R.modo() return B.aj("descanso") or "ko" end
function R.pode() local ok, v = pcall(function() return not Device.supportsScreensaver or Device:supportsScreensaver() end); return not ok or v end
-- o livro da tela: o aberto agora ou, sem nenhum aberto, o lido por último
function R.livro()
    local E = require("livros_leitura"); local id = E.aberto(); if id then return id end
    local RUI = package.loaded["apps/reader/readerui"]; if RUI and RUI.instance then return end -- lendo algo que não é do Livros
    if B.aj("descansoSem") == "ko" then return end
    local m; for _, b in ipairs(D.todos()) do if D.situacao(b) == "lendo" and (not m or (V(b.opened) or 0) > (V(m.opened) or 0)) then m = b end end
    if not m then for _, b in ipairs(D.todos()) do if (V(b.opened) or 0) > 0 and (not m or (V(b.opened) or 0) > (V(m.opened) or 0)) then m = b end end end
    return m and m.id
end

local SEM = { "dom", "seg", "ter", "qua", "qui", "sex", "sáb" }
local function horas(m) m = math.floor(m + .5); if m < 60 then return math.max(1, m) .. " min" end return math.floor(m / 60) .. "h" .. (m % 60 > 0 and " " .. m % 60 .. "min" or "") end
local function ultimas(b)
    local l = {}; for _, m in ipairs(b.marks or {}) do if V(m.s) and m.s:find("%S") and D.SENTIDO[m.c] then l[#l + 1] = m end end
    table.sort(l, function(x, y) local p, q = V(x.t) or 0, V(y.t) or 0; if p ~= q then return p > q end return (V(x.a) or 0) > (V(y.a) or 0) end); return { l[1], l[2] }
end
-- minutos que faltam para terminar o livro, pela velocidade da própria pessoa, ou nada enquanto a leitura é curta demais para calcular
local function resta(b, r, lidas, k) local c, n = D.total(b), D.pag(b, V(b.pos) or 0); if r.min >= 10 and lidas * k >= 5 and c > n then return r.min / (lidas * k) * (c - n) end end
local function escala(b) local c = D.total(b); return c > 0 and D.conta(b) > 0 and c / D.conta(b) or 1 end
function R.falta(b) local _, _, lidas = D.semana(b.id); local m = resta(b, D.ritmo(b.id), lidas, escala(b)); return m and horas(m) end
-- três frases sobre a leitura: quanto falta, a velocidade e a constância. Sem data de término: dias parados jogavam o prazo para meses à frente
local function frases(b, k, seguidos, lidas)
    local r = D.ritmo(b.id); local c, n = D.total(b), D.pag(b, V(b.pos) or 0); local falta = math.max(0, c - n); local o = {}; local m = resta(b, r, lidas, k)
    if D.situacao(b) == "lido" then o[1] = { "check", "Livro terminado", V(b.nota) and V(b.nota) > 0 and "sua nota: " .. B.notaTxt(b.nota) or "falta dar a sua nota" }
    elseif c < 1 then o[1] = { "mark", "Leitura em andamento", "sem total de páginas" }
    elseif m then
        local ds = (r.lidos or 0) >= 2 and r.media and math.ceil(falta / (r.media * k)); local mm = math.floor(m + .5)
        o[1] = { "mark", ((mm < 2 or mm >= 60 and mm < 120) and "Falta " or "Faltam ") .. horas(m), ds and ds <= 60 and (ds <= 1 and "dá para terminar no próximo dia" or "cerca de " .. ds .. " dias de leitura") or "de leitura, no seu ritmo" }
    else o[1] = { "mark", (falta == 1 and "Falta " or "Faltam ") .. B.pl(falta, "página", "páginas"), falta > 0 and r.min < 10 and "tempo após 10 min de leitura" or falta > 0 and "tempo depois de mais páginas" or "para terminar" } end
    local ph = r.min >= 10 and lidas * k >= 5 and lidas * k / r.min * 60; o[2] = { "book", ph and B.pl(math.max(1, math.floor(ph + .5)), "página", "páginas") .. " por hora" or "Conhecendo o seu ritmo", r.min >= 1 and horas(r.min) .. " de leitura até aqui" or "leia um pouco para começar" }
    o[3] = seguidos > 1 and { "star", seguidos .. " dias seguidos", "lendo este livro" } or { "star", r.dias and B.pl(r.dias, "dia", "dias") .. " com este livro" or "Leitura nova", seguidos == 1 and "um dia seguido até agora" or "a sequência começa hoje" }
    return o
end
-- Vitrine: o livro em 3D na frente da porcentagem gigante; embaixo, a semana, a previsão e as últimas marcações
-- linha suave pelos valores v, com a área embaixo em cinza e um ponto em cada um; o último, cheio, é hoje.
-- Desenhada no triplo e reduzida, para ficar lisa
local function curva(p, x, y, w, h, v, topo, borda)
    local k, m, n = 3, 8, #v; local W, H = T.px(w), T.px(h + 2 * m); local g = BB.new(W * k, H * k, BB.TYPE_BB8); g:fill(T.BRANCO); local d, st = ffi.cast("uint8_t*", g.data), tonumber(g.stride); local e, passo = T.escala() * k, (w - 2 * borda) / (n - 1)
    local Y, s, t = {}, {}, {}; for i = 1, n do Y[i] = m + h - v[i] / topo * h end; for i = 1, n - 1 do s[i] = Y[i + 1] - Y[i] end
    t[1], t[n] = s[1], s[n - 1]; for i = 2, n - 1 do t[i] = s[i - 1] * s[i] <= 0 and 0 or 2 * s[i - 1] * s[i] / (s[i - 1] + s[i]) end -- assim a curva nunca passa dos pontos
    local function em(q) q = math.max(0, math.min(n - 1, q)); local i = math.min(n - 1, math.floor(q) + 1); local u = q - i + 1; local u2, u3 = u * u, u * u * u; return (2 * u3 - 3 * u2 + 1) * Y[i] + (u3 - 2 * u2 + u) * t[i] + (3 * u2 - 2 * u3) * Y[i + 1] + (u3 - u2) * t[i + 1] end
    for i = math.max(0, math.floor((borda - 1) * e)), math.min(W * k - 1, math.ceil((w - borda + 1) * e)) do local q = (i / e - borda) / passo; local c, inc = em(q), (em(q + .02) - em(q - .02)) / (.04 * passo); local z = 1.6 * math.sqrt(1 + inc * inc)
        for j = 0, H * k - 1 do local yy = j / e; if yy >= c - z and yy <= c + z then d[j * st + i] = 0 elseif yy > c and yy <= m + h then d[j * st + i] = 0xE0 end end end
    g = RenderImage:scaleBlitBuffer(g, W, H, true); p.bb:blitFrom(g, T.px(x), T.px(y - m), 0, 0, W, H); g:free(); p:ret(x, y + h, w, 1.5, T.CLARO)
    for i = 1, n do local r = i == n and 6 or 4; p:caixa(x + borda + (i - 1) * passo - r, y - m + Y[i] - r, r * 2, r * 2, { r = r, fundo = i == n and T.PRETO or T.BRANCO, traco = i ~= n and 2 or nil }) end
end
function R.estat(p, id)
    local b = D.livros[id].livro; local sobra = math.max(0, T.altura() - 797); local hero = 374 + math.min(60, sobra); local pc = D.situacao(b) == "lido" and 100 or D.pct(b)
    C.vitrine(p, id, pc .. "%", 600.5, hero, T.cor(0xDA)); local y = hero - 30; p:caixa(0, y, 601, 60, { r = 26, fundo = T.BRANCO })
    local tam = 27; while tam > 17 and p:largura(b.title, "L7", tam) > 540 do tam = tam - 1 end
    local c, n = D.total(b), D.pag(b, V(b.pos) or 0); p:txt(300, y + 44, b.title, "L7", tam, { al = "c", max = 548 }); p:txt(300, y + 68, pc == 100 and (c > 0 and "Lido, " .. B.pl(c, "página", "páginas") or "Lido") or pc .. "% lido" .. (c > 0 and ", página " .. B.num(n) .. " de " .. B.num(c) or ""), "I6", 15.5, { al = "c" })
    -- páginas de cada dia
    local k = c > 0 and D.conta(b) > 0 and c / D.conta(b) or 1; local dias, seg, lidas = D.semana(id); local mx = 1; for _, d in ipairs(dias) do d.v = d.n > 0 and math.max(1, math.floor(d.n * k + .5)) or 0; mx = math.max(mx, d.v) end
    local base = y + 216; p:txt(24, y + 110, "Páginas por dia", "I7", 15.5); local v, alto = {}, nil; for i, d in ipairs(dias) do v[i] = d.v; if d.v == mx and d.v > 0 then alto = i end end
    curva(p, 24, base - 66, 250, 66, v, mx, 13); for i, d in ipairs(dias) do local x = 37 + (i - 1) * 224 / 6; p:txt(x, base + 18, SEM[d.d], i == 7 and "I7" or "I4", 13, { al = "c" }); if i == alto or i == 7 then p:txt(x, base - 66 * d.v / mx - 13, tostring(d.v), "I7", 13.5, { al = "c" }) end end
    p:ret(300, y + 96, 1, 138, T.CLARO)
    for i, e in ipairs(frases(b, k, seg, lidas)) do local Y = y + 102 + (i - 1) * 47; p:caixa(322, Y, 34, 34, { r = 17, fundo = T.cor(0xE6) }); p:ico(e[1], 330, Y + 8, 18); p:txt(368, Y + 14, e[2], "I7", 15.5, { max = 212 }); p:txt(368, Y + 32, e[3], "I4", 13.5, { max = 212, cor = T.CINZA }) end
    p:ret(24, y + 254, 552, 1, T.CLARO); y = y + 268; local m = B.aj("descansoMarcas") ~= false and ultimas(b) or {}
    if #m > 0 then
        for _, x in ipairs(m) do local s = "“" .. x.s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "") .. "”"; local h = p:par(42, y, 534, s, "L4", 16, { linhas = #m == 1 and 5 or 2, lh = .36 }); p:caixa(24, y + 3, 5, h + 17, { r = 2.5, fundo = T.cor(0xB4) }); p:txt(42, y + h + 16, "Página " .. B.num(D.pag(b, b.kind == "texto" and x.a or (V(x.pg) or x.a + 1) - 1)), "I4", 13.5, { cor = T.CINZA }); y = y + h + 33 end
    elseif V(b.desc) then p:txt(24, y + 18, "Sinopse", "I7", 16); p:par(24, y + 30, 552, (b.desc:gsub("%s+", " ")), "L4", 16, { linhas = 5, lh = .36, al = "justify" }) end
end
function R.capa(p, id)
    local b = D.livros[id].livro; local H = T.altura(); p:ret(0, 0, 601, H + 1, T.cor(0x3A)); local w = math.min(600, H / 1.5); local bb = C.bb(id, w); p.bb:blitFrom(bb, T.px(300 - w / 2), math.floor((T.px(H) - bb:getHeight()) / 2), 0, 0, bb:getWidth(), bb:getHeight())
    local fim = "  ·  " .. (D.situacao(b) == "lido" and "Lido" or D.pct(b) .. "%"); local lf = p:largura(fim, "I6", 15.5); local lt = math.min(420, p:largura(b.title, "I6", 15.5)); local L = lt + lf + 44; local x = 300 - L / 2
    p:caixa(x, H - 62, L, 38, { r = 19, fundo = T.BRANCO, traco = 2 }); p:txt(x + 22, H - 37.5, b.title, "I6", 15.5, { max = lt + 1 }); p:txt(x + L - 22, H - 37.5, fim, "I6", 15.5, { al = "r" })
end
-- a tela inteira numa imagem, sempre em pé, mesmo com a leitura deitada
function R.imagem(modo, id)
    local W, H = Screen:getWidth(), Screen:getHeight(); if W > H then W, H = H, W end
    T.medida = { W, H }; local bb = BB.new(W, H, BB.TYPE_BB8); bb:fill(T.BRANCO); local ok, e = pcall(R[modo], T.novo(bb), id); T.medida = nil
    if not ok then bb:free(); logger.warn("Livros: tela de descanso", tostring(e)); return end return bb
end
function R.miniatura(modo, id, w)
    local bb; if modo == "ko" or not id then local W = 600 * T.escala(); bb = BB.new(math.floor(W), math.floor(T.altura() * T.escala()), BB.TYPE_BB8); bb:fill(T.cor(0xE4)); T.novo(bb):ico("power", 230, T.altura() / 2 - 70, 140) else bb = R.imagem(modo, id) end
    if not bb then return end local L = T.px(w); return RenderImage:scaleBlitBuffer(bb, L, math.floor(L * bb:getHeight() / bb:getWidth()), true)
end
function R.liga()
    local S = require("ui/screensaver"); if S.livros_setup then return end S.livros_setup = S.setup
    S.setup = function(self, evento, ...)
        local r = S.livros_setup(self, evento, ...)
        -- ao desligar ou reiniciar, os avisos do KOReader continuam
        if evento or R.modo() == "ko" then return r end
        local ok, e = pcall(function()
            local id = R.livro(); local bb = id and R.imagem(R.modo(), id); if not bb then return end
            if self.image and self.image.free then self.image:free() end
            self.screensaver_type = "cover"; self.image = bb; self.image_file = nil; self.show_message = false; self.overlay_message = nil; self.screensaver_background = "white"
        end); if not ok then logger.warn("Livros: tela de descanso", tostring(e)) end
        return r
    end
end
local Previa = T.Janela:extend{ name = "livros_previa", semPainel = true }
function Previa:desenha(p) R[self.modo](p, self.id) end
function Previa:onTap() UIManager:close(self, "full"); return true end
Previa.onSwipe, Previa.onHold, Previa.onVolta, Previa.onProx, Previa.onAnte = Previa.onTap, Previa.onTap, Previa.onTap, Previa.onTap, Previa.onTap
function R.previa(modo, id) UIManager:show(Previa:new{ modo = modo, id = id }, "full") end
return R
