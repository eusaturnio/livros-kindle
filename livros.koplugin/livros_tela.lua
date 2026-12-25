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

-- ---------- letras ----------
-- as que já vêm em todo Kindle; só são usadas se estiverem lá, nunca copiadas
T.KINDLE = "/usr/java/lib/fonts"
local DOKINDLE = { "^Bookerly", "^Amazon.?Ember", "^Caecilia", "^Palatino", "^Baskerville", "^Georgia", "^Futura", "^Helvetica" }
-- as letras de leitura do aplicativo também aparecem no menu de fontes do KOReader
function T.fontes()
    if T.postas then return end T.postas = true
    local util = require("util"); local l = FontList:getFontList(); local tem = {}; for _, f in ipairs(l) do tem[f:match("[^/]+$")] = true end
    local acha0 = util.findFiles
    local function le(dir, serve)
        if lfs.attributes(dir, "mode") ~= "directory" then return end
        local n = #l; local ok, e = pcall(function()
            util.findFiles = function(d, cb, ...) return acha0(d, function(c, f, at) if not tem[f] and serve(f) then tem[f] = true; cb(c, f, at) end end, ...) end
            FontList:_readList(dir, { cache_dirty = false })
        end); util.findFiles = acha0; if not ok then require("logger").warn("Livros: fontes", tostring(e)) end
        for i = n + 1, #l do for _, v in ipairs(FontList.fontinfo[l[i]] or {}) do FontList.fontnames[v.name] = FontList.fontnames[v.name] or {}; table.insert(FontList.fontnames[v.name], v) end end
    end
    le(PASTA .. "/fontes", function() return true end)
    le(T.KINDLE, function(f) for _, m in ipairs(DOKINDLE) do if f:match(m) then return true end end end)
    table.sort(FontList.fontlist)
end
-- arquivo da letra comum de uma família, ou nil se ela não existe aqui
local achadas = {}
function T.arquivo(nome, negra)
    local k = nome .. (negra and "*" or ""); if achadas[k] ~= nil then return achadas[k] or nil end
    local bom, alt; for _, v in ipairs(FontList.fontnames[nome] or {}) do local n = v.path:match("[^/]+$"):lower(); if not v.italic and not n:find("ital") and not n:find("cond") and not n:find("mono") and lfs.attributes(v.path, "mode") == "file" then alt = alt or v.path
        if negra and v.bold or not negra and not v.bold and not n:find("light") and not n:find("thin") and not n:find("heavy") and (not bom or n:find("regular")) then bom = v.path end end end
    achadas[k] = bom or not negra and alt or false; return achadas[k] or nil
end

--[[ O KOReader desenha as letras dos menus sem ajuste à grade de pixels, e numa tela de 167 ppi os traços finos saem cinza.
     Aqui o traço é assentado na linha e escurecido, como o Kindle faz. Vale também para as janelas do KOReader. ]]
function T.nitida(liga)
    local RT = require("ui/rendertext"); T.nitido = liga ~= false; if T.porIndice then return end
    local ok, e = pcall(function()
        local ffi = require("ffi"); local bit = require("bit"); local ft2 = ffi.loadlib("freetype", "6"); local BLT = BB
        local modo = bit.bor(tonumber(ft2.FT_LOAD_TARGET_LIGHT), tonumber(ft2.FT_LOAD_FORCE_AUTOHINT)); local guarda = require("cache"):new{ slots = 1024, enable_eviction_cb = false }
        local function tabela(g) local t = ffi.new("uint8_t[256]"); for i = 0, 255 do t[i] = math.floor(255 * (i / 255) ^ (1 / g) + .5) end return t end
        local miuda, grande = tabela(1.5), tabela(1.25); local velha = RT.getGlyphByIndex; T.porIndice = velha
        RT.getGlyphByIndex = function(self, face, i, negrito, mais)
            -- negrito fabricado e letras de símbolo continuam como o KOReader faz
            if not T.nitido or (negrito and not face.is_real_bold) or mais or not face.ftsize or tostring(face.realname or face.hash):lower():find("symbol") or tostring(face.realname or face.hash):lower():find("nerd") then return velha(self, face, i, negrito, mais) end
            local k = face.hash .. "|" .. i; local g = guarda:check(k); if g then return g end
            local fz = face.ftsize; if ft2.FT_Activate_Size(fz) ~= 0 or ft2.FT_Load_Glyph(fz.face, i, modo) ~= 0 then return velha(self, face, i, negrito, mais) end
            local gl = fz.face.glyph; ft2.FT_Render_Glyph(gl, ft2.FT_RENDER_MODE_NORMAL); local m = gl.bitmap
            local b = BLT.new(m.width, m.rows, BLT.TYPE_BB8, m.buffer, m.pitch):copy(); local w, h, dst = b:getWidth(), b:getHeight(), ffi.cast("uint8_t*", b.data); local passo = tonumber(b.stride); local tb = (face.size or 20) >= 26 and grande or miuda
            for y = 0, h - 1 do local r = dst + y * passo; for x = 0, w - 1 do r[x] = tb[r[x]] end end
            g = { bb = b, l = gl.bitmap_left, t = gl.bitmap_top, r = tonumber(gl.metrics.horiAdvance / 64), ax = tonumber(gl.advance.x / 64), ay = tonumber(gl.advance.y / 64) }
            guarda:insert(k, g); return g
        end
    end)
    if not ok then require("logger").warn("Livros: letra nítida", tostring(e)) end
end

local ARQ = { I4 = "Inter-Regular", I5 = "Inter-Medium", I6 = "Inter-SemiBold", I7 = "Inter-Bold", L4 = "Literata-Regular", L7 = "Literata-Bold", R4 = "Lora-Regular", A4 = "Atkinson-Regular" }
local SOBE = ("../"):rep(24)
-- medida: { largura, altura } de uma imagem que não é a da tela de agora
function T.escala() return (T.medida and T.medida[1] or Screen:getWidth()) / 600 end
local function px(n) return math.floor(n * T.escala() + .5) end
T.px = px
function T.altura() return (T.medida and T.medida[2] or Screen:getHeight()) / T.escala() end
-- f: uma das letras das telas (I4, L7…) ou o caminho de um arquivo
local MENU -- a letra das telas, quando não é a Inter
function T.menu(nome) MENU = nil; local a = nome and nome ~= "Inter" and T.arquivo(nome); if a then local n = T.arquivo(nome, true) or a; MENU = { I4 = a, I5 = a, I6 = n, I7 = n } end end
function T.face(f, t) local c = f:sub(1, 1) == "/" and f or MENU and MENU[f] or PASTA .. "/fontes/" .. ARQ[f] .. ".ttf"; return Font:getFace(SOBE .. c:sub(2), (px(t) - .5) / (Screen:scaleBySize(1000) / 1000)) end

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
        local b = TextBoxWidget:new{ text = s, face = face, width = px(w), line_height = lh, height = alt, height_adjust = alt and true, height_overflow_show_ellipsis = alt and true, alignment = o.al == "justify" and "left" or o.al or "left", justified = o.al == "justify", fgcolor = o.cor or T.PRETO, lang = "pt" }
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
-- linha com nome, menos, barra, mais e valor. poe(v) recebe o valor novo
function P:regua(y, nome, v, lo, hi, passo, poe, mostra)
    local function por(x) x = math.max(lo, math.min(hi, x)); if x ~= v then poe(x) end end
    self:txt(self.mg or 20, y + 6, nome, "I6", 15.5, { max = 112 }); self:botIco("minus", 138, y - 24, function() por(v - passo) end, 20); self:botIco("plus", 478, y - 24, function() por(v + passo) end, 20)
    self:barra(190, y - 6.5, 282, (v - lo) / (hi - lo) * 100); self:zona(186, y - 22, 290, 44, function(g) por(lo + math.floor((g.pos.x / T.escala() - 190) / 282 * (hi - lo) / passo + .5) * passo) end)
    self:txt(600 - (self.mg or 20), y + 6, mostra or tostring(v), "I6", 15, { al = "r", max = 56 })
end
-- escolha entre poucas opções, lado a lado. ops: { { valor, texto, ícone } }
function P:escolha(x, y, w, ops, atual, poe)
    local L = w / #ops; self:caixa(x, y, w, 38, { r = 12, traco = 2, fundo = T.BRANCO })
    for i, o in ipairs(ops) do local on, X = o[1] == atual, x + (i - 1) * L; if on then self:caixa(X, y, L, 38, { r = 12, fundo = T.PRETO }) elseif i > 1 and ops[i - 1][1] ~= atual then self:ret(X, y + 9, 1.5, 20, T.CLARO) end
        local lt = self:largura(o[2], "I6", 14.5); local ic = o[3] and 26 or 0; if ic > 0 then self:ico(o[3], X + (L - lt - ic) / 2, y + 9, 20, on) end
        self:txt(X + (L - lt + ic) / 2, y + 24.5, o[2], "I6", 14.5, { max = L - 6, cor = on and T.BRANCO or T.PRETO }); self:zona(X, y - 4, L, 46, function() if not on then poe(o[1]) end end) end
end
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
        self.ges_events = { Tap = g("tap"), Swipe = g("swipe"), Hold = g("hold"), Puxa = g("pan") }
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
-- o dedo ainda descendo do alto já abre o painel, mesmo devagar
function T.Janela:onPuxa(_, g) if g.direction == "south" and T.aoPuxar and not self.semPainel and g.pos.y - (g.relative and g.relative.y or 0) < Screen:getHeight() * .12 then T.aoPuxar() end return true end
function T.Janela:onSwipe(_, g)
    if g.direction == "south" and T.aoPuxar and not self.semPainel and g.pos.y < Screen:getHeight() * .12 then T.aoPuxar(); return true end
    local d = g.direction == "west" and 1 or g.direction == "east" and -1; if not d then if self.vertical then self:vertical(g.direction, g) end return true end
    local z = acha(self.arrastos or {}, g.pos); if z then z.f(d) elseif self.lado then self:lado(d) end return true
end
function T.Janela:arrasto(x, y, w, h, f) self.arrastos[#self.arrastos + 1] = { x = px(x), y = px(y), w = px(w), h = px(h), f = f } end
function T.Janela:onProx() if self.lado then self:lado(1) end return true end
function T.Janela:onAnte() if self.lado then self:lado(-1) end return true end
function T.Janela:onVolta() if self.volta then self:volta() end return true end
function T.Janela:onSetRotationMode() self.suja = true; self.dimen.w, self.dimen.h = Screen:getWidth(), Screen:getHeight() end
function T.Janela:onCloseWidget() if self.img then self.img:free(); self.img = nil end if self.fechou then self:fechou() end end

-- janela que cobre só uma parte da tela; tocar fora fecha. partes: { { x, y, w, h } }
T.Faixa = T.Janela:extend{ covers_fullscreen = false, semPainel = true }
function T.Faixa:init()
    T.Janela.init(self); self:pinta()
end
function T.Faixa:paintTo(bb) if self.suja ~= false then self:pinta() end for _, p in ipairs(self.partes) do bb:blitFrom(self.img, T.px(p[1]), T.px(p[2]), T.px(p[1]), T.px(p[2]), T.px(p[3]), T.px(p[4])) end end
function T.Faixa:onTap(_, g)
    for _, p in ipairs(self.partes) do if g.pos.x >= T.px(p[1]) and g.pos.x < T.px(p[1] + p[3]) and g.pos.y >= T.px(p[2]) and g.pos.y < T.px(p[2] + p[4]) then return T.Janela.onTap(self, _, g) end end
    self:tchau(); return true
end
function T.Faixa:onSwipe() self:tchau(); return true end
function T.Faixa:onVolta() self:tchau(); return true end
function T.Faixa:tchau() UIManager:close(self, "ui"); if self.aoFechar then self.aoFechar() end end
function T.Faixa:onCloseWidget() UIManager:setDirty(nil, "ui"); T.Janela.onCloseWidget(self) end
function T.Faixa:onShow() UIManager:setDirty(self, function() return "ui", self.dimen end); return true end
return T
