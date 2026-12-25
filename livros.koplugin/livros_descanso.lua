--[[ Livros no Kindle: a Tela de descanso, o que o Kindle mostra enquanto dorme.
     Quem mostra e esconde é o KOReader; aqui só trocamos a imagem dele pela capa do livro atual ou pelas estatísticas da leitura. ]]
local BB = require("ffi/blitbuffer")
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

local MES = { "janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro" }
local SEM = { "dom", "seg", "ter", "qua", "qui", "sex", "sáb" }
local function horas(m) m = math.floor(m + .5); if m < 60 then return math.max(1, m) .. " min" end return math.floor(m / 60) .. "h" .. (m % 60 > 0 and " " .. m % 60 .. "min" or "") end
local function ultimas(b)
    local l = {}; for _, m in ipairs(b.marks or {}) do if V(m.s) and m.s:find("%S") and D.SENTIDO[m.c] then l[#l + 1] = m end end
    table.sort(l, function(x, y) local p, q = V(x.t) or 0, V(y.t) or 0; if p ~= q then return p > q end return (V(x.a) or 0) > (V(y.a) or 0) end); return { l[1], l[2] }
end
-- tempo que falta para terminar o livro, ou nada enquanto a leitura é curta demais para calcular
function R.falta(b)
    local c, n = D.total(b), D.pag(b, V(b.pos) or 0); local r = D.ritmo(b.id); local _, _, lidas = D.semana(b.id); local k = c > 0 and D.conta(b) > 0 and c / D.conta(b) or 1
    if r.min >= 5 and lidas >= 3 and c > n then return horas(r.min / (lidas * k) * (c - n)) end
end
-- três frases sobre a leitura: quando termina, o ritmo e a constância. Datas por extenso, porque a tela fica parada enquanto o Kindle dorme
local function frases(b, k, seguidos, lidas)
    local r = D.ritmo(b.id); local c, n = D.total(b), D.pag(b, V(b.pos) or 0); local falta = math.max(0, c - n); local por = r.porDia and r.porDia * k; local o = {}
    local tempo = r.min >= 5 and lidas >= 3 and falta > 0 and "Faltam cerca de " .. horas(r.min / (lidas * k) * falta)
    if D.situacao(b) == "lido" then o[1] = { "check", "Livro terminado", V(b.nota) and V(b.nota) > 0 and "sua nota: " .. B.notaTxt(b.nota) or "falta dar a sua nota" }
    elseif c < 1 then o[1] = { "mark", "Leitura em andamento", "sem total de páginas" }
    else local d = por and por > 0 and math.ceil(falta / por); if d and d < 330 then local q = os.date("*t", os.time() + d * 86400); o[1] = { "mark", "Termina em " .. (q.day == 1 and "1º" or q.day) .. " de " .. MES[q.month], tempo and tempo:gsub("^F", "f") or "faltam " .. B.pl(falta, "página", "páginas"), "Termina em " .. (q.day == 1 and "1º" or q.day) .. " de " .. MES[q.month]:sub(1, 3) } else o[1] = { "mark", (falta == 1 and "Falta " or "Faltam ") .. B.pl(falta, "página", "páginas"), "a previsão vem com a leitura" } end end
    o[2] = { "book", por and B.pl(math.max(1, math.floor(por + .5)), "página", "páginas") .. " por dia" or "Ritmo ainda sem conta", r.min >= 1 and horas(r.min) .. " de leitura até aqui" or "leia um pouco para começar" }
    o[3] = seguidos > 1 and { "star", seguidos .. " dias seguidos", "lendo este livro" } or { "star", r.dias and B.pl(r.dias, "dia", "dias") .. " com este livro" or "Leitura nova", seguidos == 1 and "um dia seguido até agora" or "a sequência começa hoje" }
    return o
end
-- Vitrine: o livro em 3D na frente da porcentagem gigante; embaixo, a semana, a previsão e as últimas marcações
function R.estat(p, id)
    local b = D.livros[id].livro; local sobra = math.max(0, T.altura() - 797); local hero = 374 + math.min(60, sobra); local pc = D.situacao(b) == "lido" and 100 or D.pct(b)
    C.vitrine(p, id, pc .. "%", 600.5, hero, T.cor(0xDA)); local y = hero - 30; p:caixa(0, y, 601, 60, { r = 26, fundo = T.BRANCO })
    local tam = 27; while tam > 17 and p:largura(b.title, "L7", tam) > 540 do tam = tam - 1 end
    local c, n = D.total(b), D.pag(b, V(b.pos) or 0); p:txt(300, y + 44, b.title, "L7", tam, { al = "c", max = 548 }); p:txt(300, y + 68, pc == 100 and (c > 0 and "Lido, " .. B.pl(c, "página", "páginas") or "Lido") or pc .. "% lido" .. (c > 0 and ", página " .. B.num(n) .. " de " .. B.num(c) or ""), "I6", 15.5, { al = "c" })
    -- páginas de cada dia
    local k = c > 0 and D.conta(b) > 0 and c / D.conta(b) or 1; local dias, seg, lidas = D.semana(id); local mx = 1; for _, d in ipairs(dias) do d.v = d.n > 0 and math.max(1, math.floor(d.n * k + .5)) or 0; mx = math.max(mx, d.v) end
    local base = y + 216; p:txt(24, y + 110, "Páginas na semana", "I7", 15.5)
    for i, d in ipairs(dias) do local x = 24 + (i - 1) * 36; local h = d.v > 0 and math.max(6, d.v / mx * 70) or 3; p:caixa(x, base - h, 26, h, { r = math.min(6, h / 2), fundo = i == 7 and T.PRETO or T.cor(0xB4) }); if d.v > 0 then p:txt(x + 13, base - 6 - h, tostring(d.v), "I6", 13, { al = "c", max = 35 }) end p:txt(x + 13, base + 18, SEM[d.d], i == 7 and "I7" or "I4", 13, { al = "c" }) end
    p:ret(300, y + 96, 1, 138, T.CLARO)
    for i, e in ipairs(frases(b, k, seg, lidas)) do local Y = y + 102 + (i - 1) * 47; p:caixa(322, Y, 34, 34, { r = 17, fundo = T.cor(0xE6) }); p:ico(e[1], 330, Y + 8, 18); p:txt(368, Y + 14, e[4] and p:largura(e[2], "I7", 15.5) > 206 and e[4] or e[2], "I7", 15.5, { max = 212 }); p:txt(368, Y + 32, e[3], "I4", 13.5, { max = 212, cor = T.CINZA }) end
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
