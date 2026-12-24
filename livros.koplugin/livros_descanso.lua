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

local MES = { "jan.", "fev.", "mar.", "abr.", "maio", "jun.", "jul.", "ago.", "set.", "out.", "nov.", "dez." }
local TOM = { amarelo = 0xD8, azul = 0x8C, rosa = 0xB8, verde = 0xA0, roxo = 0x78, vermelho = 0x60, laranja = 0xC4 }
local function numeros(b)
    local r = D.ritmo(b.id); local c, n = D.conta(b), D.paginaDe(b, V(b.pos) or 0); local lido = D.situacao(b) == "lido"; local falta = lido and 0 or math.max(0, c - n)
    local fim = "–"; if lido then fim = "Lido" elseif c > 0 and r.porDia and r.porDia > 0 then local d = math.ceil(falta / r.porDia); if d < 1 then fim = "Hoje" elseif d == 1 then fim = "Amanhã" elseif d < 330 then local q = os.date("*t", os.time() + d * 86400); fim = q.day .. " de " .. MES[q.month] end end
    local m = math.floor(r.min); local tempo = m < 1 and "–" or m < 60 and m .. " min" or math.floor(m / 60) .. "h" .. (m % 60 > 0 and " " .. m % 60 .. "min" or "")
    return { { tostring(r.hoje), r.hoje == 1 and "página hoje" or "páginas hoje" }, { r.porDia and B.num(math.max(1, math.floor(r.porDia + .5))) or "–", "páginas por dia" }, { c > 0 and B.num(falta) or "–", falta == 1 and "página restante" or "páginas restantes" },
        { tempo, "de leitura" }, { r.dias and B.pl(r.dias, "dia", "dias") or "–", "com este livro" }, { fim, "fim previsto" } }, n, c
end
local function ultimas(b)
    local l = {}; for _, m in ipairs(b.marks or {}) do if V(m.s) and m.s:find("%S") and D.SENTIDO[m.c] then l[#l + 1] = m end end
    table.sort(l, function(x, y) local p, q = V(x.t) or 0, V(y.t) or 0; if p ~= q then return p > q end return (V(x.a) or 0) > (V(y.a) or 0) end); return { l[1], l[2] }
end
function R.estat(p, id)
    local b = D.livros[id].livro; local sobra = math.max(0, T.altura() - 797); local y = math.min(12, sobra / 3)
    C.sozinho(p, id, 0, y, 600, 318); y = y + 354
    local tam = 24; while tam > 17 and p:largura(b.title, "L7", tam) > 540 do tam = tam - 1 end
    p:txt(300, y, b.title, "L7", tam, { al = "c", max = 548 }); p:txt(300, y + 22, V(b.author) or "Autor desconhecido", "I4", 15.5, { al = "c", max = 500 })
    local num, n, c = numeros(b); local pc = D.situacao(b) == "lido" and 100 or D.pct(b); p:barra(24, y + 38, 552, pc); p:txt(24, y + 72, pc .. "% lido", "I7", 15); if c > 0 then p:txt(576, y + 72, pc == 100 and B.pl(c, "página", "páginas") or "Página " .. B.num(n) .. " de " .. B.num(c), "I5", 15, { al = "r" }) end
    y = y + 86; p:caixa(24, y, 552, 132, { r = 18, traco = 2, cor = T.CLARO })
    for i, e in ipairs(num) do local k, l = (i - 1) % 3, math.floor((i - 1) / 3); local cx, Y = 116 + k * 184, y + l * 64; p:txt(cx, Y + 33, e[1], "I7", 21, { al = "c", max = 172 }); p:txt(cx, Y + 53, e[2], "I4", 13.5, { al = "c", max = 172, cor = T.CINZA }); if k > 0 then p:ret(24 + k * 184, Y + 18, 1, 34, T.CLARO) end end
    y = y + 162; local m = B.aj("descansoMarcas") ~= false and ultimas(b) or {}
    if #m > 0 then
        p:txt(24, y, #m == 1 and "Última marcação" or "Últimas marcações", "I7", 16); y = y + 14
        for _, x in ipairs(m) do local s = "“" .. x.s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "") .. "”"; local h = p:par(42, y, 534, s, "L4", 16, { linhas = #m == 1 and 5 or 2, lh = .36 }); p:caixa(24, y + 3, 6, h + 18, { r = 3, fundo = T.cor(TOM[x.c] or 0xA0) }); p:txt(42, y + h + 17, D.corNome(x.c) .. " · página " .. B.num(D.paginaDe(b, b.kind == "texto" and x.a or (V(x.pg) or x.a + 1) - 1)), "I4", 13.5, { cor = T.CINZA }); y = y + h + 32 end
    elseif V(b.desc) then p:txt(24, y, "Sinopse", "I7", 16); p:par(24, y + 14, 552, (b.desc:gsub("%s+", " ")), "L4", 16, { linhas = 6, lh = .36 }) end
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
