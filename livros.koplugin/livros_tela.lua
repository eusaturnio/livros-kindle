--[[ Livros no Kindle: a folha de desenho.
     As telas foram pensadas em 600 × 800. Aqui cada medida é multiplicada pela largura real, e o que sobra de altura é distribuído.
     Cada tela é desenhada uma vez numa imagem guardada; o Kindle só repinta quando algo muda. ]]
local BB = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local FontList = require("fontlist")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local RenderImage = require("ui/renderimage")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local lfs = require("libs/libkoreader-lfs")
local Screen = Device.screen

local PASTA = debug.getinfo(1, "S").source:match("^@(.*)/[^/]+$") or "plugins/livros.koplugin"
if PASTA:sub(1, 1) ~= "/" then PASTA = lfs.currentdir() .. "/" .. PASTA end
local T = { PASTA = PASTA }
T.cor = function(v) return BB.Color8(v) end
T.PRETO, T.BRANCO, T.CINZA, T.CLARO = BB.Color8(0), BB.Color8(255), BB.Color8(0x44), BB.Color8(0xA6)

-- as letras de leitura do aplicativo também aparecem no menu de fontes do KOReader
function T.fontes()
    if T.postas then return end T.postas = true
    local l = FontList:getFontList(); local tem = {}; for _, f in ipairs(l) do tem[f:match("[^/]+$")] = true end
    local marca = { cache_dirty = false }
    if not tem["Literata-Regular.ttf"] then
        pcall(function()
            local n = #l; FontList:_readList(PASTA .. "/fontes", marca)
            for i = n + 1, #l do for _, v in ipairs(FontList.fontinfo[l[i]] or {}) do FontList.fontnames[v.name] = FontList.fontnames[v.name] or {}; table.insert(FontList.fontnames[v.name], v) end end
            table.sort(FontList.fontlist)
        end)
    end
end

local ARQ = { I4 = "Inter-Regular", I5 = "Inter-Medium", I6 = "Inter-SemiBold", I7 = "Inter-Bold", L4 = "Literata-Regular", L7 = "Literata-Bold", R4 = "Lora-Regular", A4 = "Atkinson-Regular" }
local SOBE = ("../"):rep(24)
function T.escala() return Screen:getWidth() / 600 end
local function px(n) return math.floor(n * T.escala() + .5) end
T.px = px
function T.altura() return Screen:getHeight() / T.escala() end
function T.face(f, t) return Font:getFace(SOBE .. PASTA:sub(2) .. "/fontes/" .. ARQ[f] .. ".ttf", (px(t) - .5) / (Screen:scaleBySize(1000) / 1000)) end

-- ---------- pincéis; todas as medidas na régua de 600 ----------
local P = {}; P.__index = P
function T.novo(bb) return setmetatable({ bb = bb, zonas = {} }, P) end
function P:ret(x, y, w, h, c) self.bb:paintRect(px(x), px(y), px(w), math.max(1, px(h)), c or T.PRETO) end
function P:caixa(x, y, w, h, o)
    o = o or {}; local X, Y, W, H, r = px(x), px(y), px(w), px(h), px(o.r or 0); r = math.min(r, math.floor(math.min(W, H) / 2))
    if o.fundo then self.bb:paintRoundedRect(X, Y, W, H, o.fundo, r) end
    if o.traco then self.bb:paintBorder(X, Y, W, H, math.max(1, px(o.traco)), o.cor or T.PRETO, r, 1) end
end
-- y é a linha em que as letras se apoiam. Devolve a largura ocupada
function P:txt(x, y, s, f, t, o)
    o = o or {}; local w = TextWidget:new{ text = s, face = T.face(f, t), max_width = o.max and px(o.max) or nil, fgcolor = o.cor or T.PRETO, padding = 0 }
    local L = w:getSize().w; local X = px(x); if o.al == "c" then X = X - math.floor(L / 2) elseif o.al == "r" then X = X - L end
    w:paintTo(self.bb, X, px(y) - w:getBaseline()); w:free(); return L / T.escala()
end
function P:largura(s, f, t) local w = TextWidget:new{ text = s, face = T.face(f, t), padding = 0 }; local L = w:getSize().w; w:free(); return L / T.escala() end
-- texto em várias linhas, a partir do alto y. Devolve a altura
function P:par(x, y, w, s, f, t, o)
    o = o or {}; local face, lh = T.face(f, t), o.lh or .42; local alt
    if o.linhas then local um = TextBoxWidget:new{ text = "A", face = face, width = px(w), line_height = lh, for_measurement_only = true }; alt = um:getLineHeight() * o.linhas; um:free() end
    -- a altura é a do texto; o limite de linhas só entra quando ele passa dela
    local m = TextBoxWidget:new{ text = s, face = face, width = px(w), line_height = lh, for_measurement_only = true, lang = "pt" }; local h = m:getTextHeight(); m:free()
    if alt and h > alt then h = alt else alt = nil end
    if o.so ~= "medir" then
        local b = TextBoxWidget:new{ text = s, face = face, width = px(w), line_height = lh, height = alt, height_adjust = alt and true, height_overflow_show_ellipsis = alt and true, alignment = o.al or "left", fgcolor = o.cor or T.PRETO, lang = "pt" }
        b:paintTo(self.bb, px(x), px(y)); b:free()
    end
    return h / T.escala()
end
function P:ico(n, x, y, t, branco)
    local k = n .. (branco and "-b" or "") .. px(t); T.icones = T.icones or {}; local b = T.icones[k]
    if not b then b = RenderImage:renderSVGImageFile(PASTA .. "/icones/" .. n .. (branco and "-b" or "") .. ".svg", px(t), px(t)); T.icones[k] = b end
    if b then self.bb:alphablitFrom(b, px(x), px(y), 0, 0, b:getWidth(), b:getHeight()) end
end
function P:zona(x, y, w, h, f, segura) self.zonas[#self.zonas + 1] = { x = px(x), y = px(y), w = px(w), h = px(h), f = f, segura = segura } end
-- ícone num quadro de 48, que é o tamanho confortável para o dedo
function P:botIco(n, x, y, f, t) t = t or 26; self:ico(n, x + (48 - t) / 2, y + (48 - t) / 2, t); self:zona(x, y, 48, 48, f) end
function P:bot(x, y, w, h, s, f, o)
    o = o or {}; self:caixa(x, y, w, h, { r = h / 2, fundo = o.cheio and T.PRETO or T.BRANCO, traco = 2 })
    self:txt(x + w / 2, y + h / 2 + (o.t or 15.5) * .36, s, "I6", o.t or 15.5, { al = "c", max = w - 12, cor = o.cheio and T.BRANCO or T.PRETO }); if f then self:zona(x, y, w, h, f) end
end
function P:chip(x, y, s, on, f) local w = self:largura(s, "I6", 15) + 28; self:bot(x, y, w, 34, s, f, { cheio = on, t = 15 }); return w end
function P:barra(x, y, w, p) self:caixa(x, y, w, 13, { r = 6.5, traco = 2 }); if p > 0 then local L = math.max(8, (w - 4) * math.min(100, p) / 100); self:caixa(x + 1, y + 1, L + 1, 11, { r = 5.5, fundo = T.PRETO }) end end
function P:estrela(x, y, t, v) self:ico("star", x, y, t); if v < 1 then -- o que falta da estrela fica só no contorno
    local X, Y, W, H = px(x), px(y), px(t), px(t); local de = v <= 0 and 0 or math.floor(W / 2); local w, h = W - de, H; local bb = self.bb
    local antes = {}; for j = 0, h - 1 do antes[j] = {}; for i = 0, w - 1 do antes[j][i] = bb:getPixel(X + de + i, Y + j):getColor8().a end end
    for j = 1, h - 2 do for i = 0, w - 1 do local function e(a, b) local l = antes[b]; return l and (l[a] or (a < 0 and 0 or 255)) or 255 end
        if antes[j][i] < 100 and e(i - 1, j) < 100 and e(i + 1, j) < 100 and e(i, j - 1) < 100 and e(i, j + 1) < 100 then bb:setPixel(X + de + i, Y + j, T.BRANCO) end end end end end
function P:pagina(y, a, n, f) if n < 2 then return end
    if a > 1 then self:botIco("left", 212, y, function() f(a - 1) end, 24) end if a < n then self:botIco("right", 340, y, function() f(a + 1) end, 24) end
    self:txt(300, y + 30, a .. " de " .. n, "I6", 16, { al = "c" }) end

-- ---------- a janela ----------
T.Janela = InputContainer:extend{ covers_fullscreen = true, modal = false }
function T.Janela:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    if Device:isTouchDevice() then
        local function g(n) return { GestureRange:new{ ges = n, range = function() return self.dimen end } } end
        self.ges_events = { Tap = g("tap"), Swipe = g("swipe"), Hold = g("hold") }
    end
    if Device:hasKeys() then self.key_events = { Volta = { { Device.input.group.Back } }, Prox = { { Device.input.group.PgFwd } }, Ante = { { Device.input.group.PgBack } } } end
end
function T.Janela:refaz(modo)
    self.suja = true; UIManager:setDirty(self, function() return modo or "ui", self.dimen end)
end
function T.Janela:pinta()
    local W, H = Screen:getWidth(), Screen:getHeight()
    if not self.img or self.img:getWidth() ~= W or self.img:getHeight() ~= H then if self.img then self.img:free() end self.img = BB.new(W, H, BB.TYPE_BB8); self.dimen.w, self.dimen.h = W, H end
    self.img:fill(T.BRANCO); local p = T.novo(self.img); self.arrastos = {}; self:desenha(p); self.zonas = p.zonas; self.suja = false
end
function T.Janela:paintTo(bb, x, y) if self.suja ~= false then self:pinta() end bb:blitFrom(self.img, x, y, 0, 0, self.img:getWidth(), self.img:getHeight()) end
local function acha(z, p) for i = #z, 1, -1 do local q = z[i]; if p.x >= q.x and p.x < q.x + q.w and p.y >= q.y and p.y < q.y + q.h then return q end end end
function T.Janela:onTap(_, g) local z = acha(self.zonas or {}, g.pos); if z and z.f then z.f(g) end return true end
function T.Janela:onHold(_, g) local z = acha(self.zonas or {}, g.pos); if z then if z.segura then z.segura(g) elseif z.f then z.f(g) end end return true end
function T.Janela:onSwipe(_, g)
    local d = g.direction == "west" and 1 or g.direction == "east" and -1; if not d then if self.vertical then self:vertical(g.direction, g) end return true end
    local z = acha(self.arrastos or {}, g.pos); if z then z.f(d) elseif self.lado then self:lado(d) end return true
end
function T.Janela:arrasto(x, y, w, h, f) self.arrastos[#self.arrastos + 1] = { x = px(x), y = px(y), w = px(w), h = px(h), f = f } end
function T.Janela:onProx() if self.lado then self:lado(1) end return true end
function T.Janela:onAnte() if self.lado then self:lado(-1) end return true end
function T.Janela:onVolta() if self.volta then self:volta() end return true end
function T.Janela:onSetRotationMode() self.suja = true; self.dimen.w, self.dimen.h = Screen:getWidth(), Screen:getHeight() end
function T.Janela:onCloseWidget() if self.img then self.img:free(); self.img = nil end if self.fechou then self:fechou() end end
return T
