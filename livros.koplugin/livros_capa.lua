--[[ Livros no Kindle: capas e a estante em 3D.
     As capas ficam de frente, com o vinco da lombada, como em js/covers.js. A estante repete a câmera de js/scene.js:
     livro da frente mais perto, 0,1 rad de inclinação para trás e nenhum giro para os lados. ]]
local BB = require("ffi/blitbuffer")
local RenderImage = require("ui/renderimage")
local ffi = require("ffi")
local logger = require("logger")
local B = require("livros_base")
local D = require("livros_dados")
local T = require("livros_tela")

local C = {}
local mem, ordem = {}, {}
local function cabe(k, bb) mem[k] = bb; ordem[#ordem + 1] = k; while #ordem > 40 do local v = table.remove(ordem, 1); if v ~= k and mem[v] then mem[v]:free(); mem[v] = nil end end return bb end

-- vinco junto à lombada: claros e escuros medidos em livros reais (js/covers.js)
local V = { { 0, -.26 }, { .7, -.16 }, { 1.15, 0 }, { 1.7, .2 }, { 2.3, .12 }, { 2.8, 0 }, { 3.8, -.2 }, { 4.5, -.1 }, { 4.8, 0 }, { 5.3, .16 }, { 6, .05 }, { 7, 0 } }
local function vinco(bb)
    local w, h = bb:getWidth(), bb:getHeight(); local p, st, n = ffi.cast("uint8_t*", bb.data), tonumber(bb.stride), math.max(4, math.floor(w * .07))
    for x = 0, n - 1 do
        local q, v = x / n * 7, 0; for i = 1, #V - 1 do local a, b = V[i], V[i + 1]; if q >= a[1] and q < b[1] then v = a[2] + (b[2] - a[2]) * (q - a[1]) / (b[1] - a[1]); break end end
        if v ~= 0 then for y = 0, h - 1 do local i = y * st + x; local c = p[i]; p[i] = v < 0 and c * (1 + v) or c + (255 - c) * v end end
    end
end
local function feita(id, w, h) -- livro sem capa: título num rótulo, como as capas criadas pelo aplicativo
    local b = D.livros[id].livro; local bb = BB.new(w, h, BB.TYPE_BB8); bb:fill(BB.Color8(0x55)); local k = w / T.escala(); local p = T.novo(bb)
    local x, y, W, H = k * .1, k * .5, k * .8, k * .5; p:caixa(x, y, W, H, { fundo = T.cor(0xF4) }); p:caixa(x + k * .02, y + k * .02, W - k * .04, H - k * .04, { traco = 1, cor = T.CINZA })
    if k > 40 then local a = p:par(x + k * .05, y + k * .07, W - k * .1, b.title, "L7", math.max(7, k * .1), { al = "center", linhas = 3, lh = .2 }); if B.v(b.author) and k > 80 then p:txt(k / 2, y + k * .12 + a + k * .06, b.author, "I5", k * .05, { al = "c", max = W - k * .1 }) end end
    return bb
end
-- capa pronta, em cinza, na largura w (na régua de 600). A altura é sempre uma vez e meia
function C.bb(id, w)
    local W = T.px(w); local H = math.floor(W * 1.5 + .5); local k = id .. "@" .. W; if mem[k] then return mem[k] end
    local arq = B.dir .. "/capas/" .. k; local s = B.le(arq)
    if s and #s == W * H then local bb = BB.new(W, H, BB.TYPE_BB8, nil, W); ffi.copy(bb.data, s, #s); return cabe(k, bb) end
    local org, bb = B.dir .. "/capas/" .. id .. ".img", nil
    if B.existe(org) then
        local ok, im = pcall(RenderImage.renderImageFile, RenderImage, org, false)
        if ok and im then
            local iw, ih = im:getWidth(), im:getHeight(); local r = ih / iw / 1.5; local cw, ch = iw, ih -- pouca diferença de formato estica; muita, corta
            if r > 1.12 then ch = math.floor(iw * 1.5 * 1.12) elseif r < 1 / 1.12 then cw = math.floor(ih / 1.5 * 1.12) end
            local g = BB.new(cw, ch, BB.TYPE_BB8); g:blitFrom(im, 0, 0, math.floor((iw - cw) / 2), math.floor((ih - ch) / 2), cw, ch); im:free()
            bb = RenderImage:scaleBlitBuffer(g, W, H, true)
            if bb and bb:getType() ~= BB.TYPE_BB8 then local o = BB.new(W, H, BB.TYPE_BB8); o:blitFrom(bb, 0, 0, 0, 0, W, H); bb:free(); bb = o end
        else logger.warn("Livros: capa ilegível", id, tostring(im)) end
    end
    local boa = bb ~= nil; bb = bb or feita(id, W, H); vinco(bb)
    if boa then local st = tonumber(bb.stride); local o = {}; for y = 0, H - 1 do o[#o + 1] = ffi.string(ffi.cast("char*", bb.data) + y * st, W) end pcall(B.grava, arq, table.concat(o)) end
    return cabe(k, bb)
end
function C.esquece(id)
    for i = #ordem, 1, -1 do local k = ordem[i]; if k:sub(1, #id + 1) == id .. "@" then if mem[k] then mem[k]:free(); mem[k] = nil end table.remove(ordem, i) end end
    for n in require("libs/libkoreader-lfs").dir(B.dir .. "/capas") do if n:sub(1, #id + 1) == id .. "@" then os.remove(B.dir .. "/capas/" .. n) end end
end
-- desenha com contorno fino e a sombra leve embaixo e à direita
function C.poe(p, id, x, y, w)
    local bb = C.bb(id, w); local X, Y, W, H = T.px(x), T.px(y), bb:getWidth(), bb:getHeight(); local d = p.bb
    for i, c in ipairs{ 0xA8, 0xC8, 0xE6 } do d:paintRect(X + W + i - 1, Y + 4, 1, H - 4 + i, T.cor(c)); d:paintRect(X + 3, Y + H + i - 1, W - 3 + i, 1, T.cor(c)) end
    d:blitFrom(bb, X, Y, 0, 0, W, H); d:paintBorder(X, Y, W, H, 1, T.cor(0x70))
end

-- ---------- estante ----------
local BW, BH, ESP = 2.06 * .95, 3.12 * .95, .34
-- quadrilátero q (4 pontos) preenchido com a imagem im, ou com o tom c
-- im: imagem a projetar; sem ela, a cor c. Com mult, a cor só escurece o que já está ali
local function plano(bb, q, im, c, mult)
    local x0, y0, x1, y1, x2, y2, x3, y3 = q[1], q[2], q[3], q[4], q[5], q[6], q[7], q[8]
    local dx1, dx2, sx = x1 - x2, x3 - x2, x0 - x1 + x2 - x3; local dy1, dy2, sy = y1 - y2, y3 - y2, y0 - y1 + y2 - y3
    local det = dx1 * dy2 - dx2 * dy1; if math.abs(det) < 1e-9 then return end
    local g, h = (sx * dy2 - dx2 * sy) / det, (dx1 * sy - sx * dy1) / det
    local a, b, cc, d, e, f = x1 - x0 + g * x1, x3 - x0 + h * x3, x0, y1 - y0 + g * y1, y3 - y0 + h * y3, y0
    -- inversa da projeção
    local A, D_, G = e - f * h, f * g - d, d * h - e * g; local B_, E, H = cc * h - b, a - cc * g, b * g - a * h; local C_, F, I = b * f - cc * e, cc * d - a * f, a * e - b * d
    local W, HH = bb:getWidth(), bb:getHeight(); local mx, Mx = math.max(0, math.floor(math.min(x0, x1, x2, x3))), math.min(W - 1, math.ceil(math.max(x0, x1, x2, x3))); local my, My = math.max(0, math.floor(math.min(y0, y1, y2, y3))), math.min(HH - 1, math.ceil(math.max(y0, y1, y2, y3)))
    local p, st = ffi.cast("uint8_t*", bb.data), tonumber(bb.stride); local ip, is, iw, ih; if im then ip, is, iw, ih = ffi.cast("uint8_t*", im.data), tonumber(im.stride), im:getWidth(), im:getHeight() end
    for y = my, My do for x = mx, Mx do
        local X, Y = x + .5, y + .5; local w = G * X + H * Y + I; local u, v = (A * X + B_ * Y + C_) / w, (D_ * X + E * Y + F) / w
        if u >= 0 and u < 1 and v >= 0 and v < 1 then
            if ip then -- média de quatro vizinhos
                local fx, fy = u * iw - .5, v * ih - .5; if fx < 0 then fx = 0 end if fy < 0 then fy = 0 end; local i, j = math.floor(fx), math.floor(fy); local i2, j2 = math.min(i + 1, iw - 1), math.min(j + 1, ih - 1); fx, fy = fx - i, fy - j
                p[y * st + x] = (ip[j * is + i] * (1 - fx) + ip[j * is + i2] * fx) * (1 - fy) + (ip[j2 * is + i] * (1 - fx) + ip[j2 * is + i2] * fx) * fy
            elseif mult then p[y * st + x] = p[y * st + x] * c / 255 else p[y * st + x] = c end
        end
    end end
end
-- ids: { esquerda, meio, direita }; x, y, largura e altura na régua de 600
-- sobre: desenha por cima do que já está em p, com a sombra transparente
function C.cena(p, ids, x, y, w, h, sobre)
    local W, H = T.px(w), T.px(h); local bb = sobre and p.bb:viewport(T.px(x), T.px(y), W, H) or BB.new(W, H, BB.TYPE_BB8); if not sobre then bb:fill(T.BRANCO) end
    local k = math.min(W / 600, H / 435); local DIST, F = 13.2, 1478 * k; local cx, cy = W / 2, H * .5 + 2 * k
    local co, si = math.cos(-.1), math.sin(-.1)
    local function pt(o, X, Y, Z) local y2, z2 = Y * co - Z * si, Y * si + Z * co; local s = F / (DIST - (z2 + o.z)); return cx + (X + o.x) * s, cy - (y2 + o.y) * s end
    local function face(o, ps) local q = {}; for _, v in ipairs(ps) do local a, b = pt(o, v[1], v[2], v[3]); q[#q + 1] = a; q[#q + 1] = b end return q end
    local w2, h2 = BW / 2, BH / 2
    for _, i in ipairs{ 1, 3, 2 } do
        local id = ids[i]
        if id then
            local o = i == 2 and { x = 0, y = -.08, z = 1.9 } or { x = (i - 2) * 2.84, y = -.28, z = 0 }
            local capa = C.bb(id, 256); local sx, sy = (i == 2 and 34 or i == 1 and 22 or -8) * k, (i == 2 and 24 or 12) * k
            local s = face(o, { { -w2, h2, -ESP }, { w2, h2, -ESP }, { w2, -h2, -ESP }, { -w2, -h2, -ESP } }); for n = 1, 8, 2 do s[n] = s[n] + sx; s[n + 1] = s[n + 1] + sy end
            if i == 2 then s[1] = s[1] + 12 * k; s[7] = s[7] + 12 * k end
            for q = 3, 0, -1 do local t = {}; for n = 1, 8 do t[n] = s[n] end t[3] = t[3] + q; t[5] = t[5] + q; t[6] = t[6] + q; t[8] = t[8] + q; plano(bb, t, nil, sobre and 0xF1 or ({ 0xCC, 0xD8, 0xE6, 0xF2 })[q + 1], sobre) end
            local tom = ffi.cast("uint8_t*", capa.data)[math.floor(capa:getHeight() * .4) * tonumber(capa.stride) + math.floor(capa:getWidth() * .5)]
            local borda = ffi.cast("uint8_t*", capa.data)[math.floor(capa:getHeight() * .4) * tonumber(capa.stride) + capa:getWidth() - 3]
            plano(bb, face(o, { { w2, h2, 0 }, { w2, h2, -ESP }, { w2, -h2, -ESP }, { w2, -h2, 0 } }), nil, math.floor(borda * .55))
            plano(bb, face(o, { { -w2, h2, -ESP }, { -w2, h2, 0 }, { -w2, -h2, 0 }, { -w2, -h2, -ESP } }), nil, math.floor(tom * .55 + 20))
            local f = face(o, { { -w2, h2, 0 }, { w2, h2, 0 }, { w2, -h2, 0 }, { -w2, -h2, 0 } })
            local g = {}; for n = 1, 8 do g[n] = f[n] end g[1] = g[1] - 1; g[2] = g[2] - 1; g[3] = g[3] + 1; g[4] = g[4] - 1; g[5] = g[5] + 1; g[6] = g[6] + 1; g[7] = g[7] - 1; g[8] = g[8] + 1; plano(bb, g, nil, 0x70); plano(bb, f, capa)
        end
    end
    if sobre then return end p.bb:blitFrom(bb, T.px(x), T.px(y), 0, 0, W, H); bb:free()
end
local QUASE = BB.Color8(0xFE) -- o branco do número: um tom abaixo do branco puro, para se distinguir de uma capa branca
-- o número atrás do livro atravessa a capa: g já tem o livro, lim é a mesma imagem sem ele, com o fundo e a palavra branca.
-- Em capa escura o traço do número clareia; em capa quase branca, escurece, senão sumiria
local function atravessa(g, lim, fundo)
    local a, b, sa, sb, W, H = ffi.cast("uint8_t*", g.data), ffi.cast("uint8_t*", lim.data), tonumber(g.stride), tonumber(lim.stride), g:getWidth(), g:getHeight(); local z = fundo:getColor8().a; local soma, n = 0, 0
    for y = 0, H - 1, 2 do for x = 0, W - 1, 2 do local v, w = a[y * sa + x], b[y * sb + x]; if v ~= w and w > z + 20 then n = n + 1; if v > 200 then soma = soma + 1 end end end end
    local clara = n > 0 and soma / n > .55
    for y = 0, H - 1 do for x = 0, W - 1 do local i = y * sa + x; local v, w = a[i], b[y * sb + x]; if v ~= w and w > z then local f = (w - z) / (255 - z); a[i] = clara and v * (1 - .2 * f) or v + (255 - v) * .5 * f end end end
    lim:free()
end
local function copia(g) local c = BB.new(g:getWidth(), g:getHeight(), BB.TYPE_BB8); c:blitFrom(g, 0, 0, 0, 0, g:getWidth(), g:getHeight()); return c end
-- um livro só, no centro de uma palavra gigante (como 38%), menor que ela para o número continuar à vista.
-- Em telas de poucos pixels, desenha no dobro e reduz, para as bordas ficarem lisas
function C.vitrine(p, id, texto, w, h, fundo)
    local k = T.escala() < 1.5 and 2 or 1; local g = BB.new(T.px(w * k), T.px(h * k), BB.TYPE_BB8); g:fill(fundo); local q = T.novo(g); local base = 200 * k
    local t = math.min(base * (w - 24) * k / q:largura(texto, "I7", base), 300 * k); q:txt(w * k / 2, (h * .48) * k + t * .36, texto, "I7", t, { al = "c", cor = QUASE })
    local lim = copia(g); local a = 236; local L = a * 1.38; C.cena(q, { nil, id, nil }, (w - L) / 2 * k, (h * .48 - a / 2) * k, L * k, a * k, true); atravessa(g, lim, fundo)
    if k > 1 then local r = RenderImage:scaleBlitBuffer(g, T.px(w), T.px(h), true); g = r end
    p.bb:blitFrom(g, 0, 0, 0, 0, g:getWidth(), g:getHeight()); g:free()
end
-- ---------- livro solto, inclinado, de frente ou de costas ----------
local ESPL, TAB, REC, DISTL = .42, .045, .05, 17 -- espessura do livro, capa dura, recuo das folhas e distância da câmera
local function tomDa(id) local c = C.bb(id, 256); return ffi.cast("uint8_t*", c.data)[math.floor(c:getHeight() * .4) * tonumber(c.stride) + c:getWidth() - 3] end
local function dobro() return T.escala() < 1.5 and 2 or 1 end
-- a contracapa fica guardada só para o último livro
local ult = {}
local function guarda(k, f) if ult.k ~= k then if ult.bb then ult.bb:free() end ult.k, ult.bb = k, f() end return ult.bb end
local function verso(id) return guarda(id .. #(B.v(D.livros[id].livro.desc) or ""), function()
    local b, w = D.livros[id].livro, 356 * dobro(); local g = BB.new(T.px(w), T.px(w * 1.5), BB.TYPE_BB8); g:fill(BB.Color8(tomDa(id))); local q, h, m, l = T.novo(g), w * 1.5, w * .06, w * .044
    q:caixa(m, m, w - 2 * m, h - 2 * m, { r = w * .02, fundo = T.BRANCO }); q:txt(m * 2, m * 2 + w * .05, "Sinopse", "I7", w * .042)
    q:par(m * 2, m * 2 + w * .1, w - 4 * m, ((B.v(b.desc) or "Este livro ainda não tem sinopse."):gsub("%s+", " ")), "L4", l, { linhas = math.floor((h - 6 * m - w * .16) / (l * 1.56)), lh = .5, al = "justify" })
    q:txt(m * 2, h - m * 2, B.v(b.author) or "", "I5", w * .04, { cor = T.CINZA, max = w - 4 * m }); return g
end) end
-- desenha o livro em g. ox, oy: centro em pontos; e: pontos por unidade; giro: perto de 0 é a capa, perto de pi a contracapa; sempre com as folhas à vista, à direita (seno negativo)
local function livro(g, id, ox, oy, e, giro)
    local cg, sg, ci, si = math.cos(giro), math.sin(giro), math.cos(-.1), math.sin(-.1); local w2, h2, E, t, m = BW / 2, BH / 2, ESPL, TAB, REC; local tom = tomDa(id)
    -- sombra macia, embaixo e à direita: quanto mais para dentro, mais escura
    local a = math.abs(sg) * E / 2 + math.abs(cg) * w2; local x0, y0, x1, y1 = ox + (-a + .013) * e, oy - (h2 - .053) * e, ox + (a + .307) * e, oy + (h2 + .247) * e; local passo = .013 * e; local esc = {}; for i = 0, 20 do esc[i] = (251.5 / 255) ^ i end
    local d, st, W, H = ffi.cast("uint8_t*", g.data), tonumber(g.stride), g:getWidth(), g:getHeight()
    for y = math.max(0, math.floor(y0)), math.min(H - 1, math.ceil(y1)) do local ny = math.min(y - y0, y1 - y) / passo; for x = math.max(0, math.floor(x0)), math.min(W - 1, math.ceil(x1)) do local n = math.floor(math.min(ny, (x - x0) / passo, (x1 - x) / passo)) + 1; if n > 0 then if n > 20 then n = 20 end local i = y * st + x; d[i] = d[i] * esc[n] end end end
    local function face(...) local r = {}; for _, v in ipairs{ ... } do local X, Y, Z = v[1], v[2], v[3] + E / 2; local px, pz = X * cg + Z * sg, -X * sg + Z * cg; local y2, z2 = Y * ci - pz * si, Y * si + pz * ci; local s = DISTL / (DISTL - z2) * e; r[#r + 1] = ox + px * s; r[#r + 1] = oy - y2 * s end return r end
    local longe = cg > 0 and -E or 0; plano(g, face({ -w2, h2, longe }, { w2, h2, longe }, { w2, -h2, longe }, { -w2, -h2, longe }), nil, math.floor(tom * .5))
    plano(g, face({ w2, h2, -E + t }, { w2, h2, -E }, { w2, -h2, -E }, { w2, -h2, -E + t }), nil, math.floor(tom * .4))
    for i = 0, 8 do local A, F = -t - (E - 2 * t) * i / 9, -t - (E - 2 * t) * (i + 1) / 9; plano(g, face({ w2 - m, h2 - m, A }, { w2 - m, h2 - m, F }, { w2 - m, -h2 + m, F }, { w2 - m, -h2 + m, A }), nil, i == 0 and 0xA8 or i % 2 == 0 and 0xE6 or 0xD0) end
    plano(g, face({ w2, h2, 0 }, { w2, h2, -t }, { w2, -h2, -t }, { w2, -h2, 0 }), nil, math.floor(tom * .6))
    if cg > 0 then plano(g, face({ -w2, h2, 0 }, { w2, h2, 0 }, { w2, -h2, 0 }, { -w2, -h2, 0 }), C.bb(id, 256)) else plano(g, face({ w2, h2, -E }, { -w2, h2, -E }, { -w2, -h2, -E }, { w2, -h2, -E }), verso(id)) end
end
-- palco de w por h: fundo, palavra gigante (se houver) e o livro com a capa na largura bw e o centro em by
function C.palco(p, id, texto, w, h, fundo, giro, bw, by)
    local k = dobro(); local L, A = T.px(w), T.px(h); local g = BB.new(L * k, A * k, BB.TYPE_BB8); g:fill(fundo); local lim
    if texto then local q = T.novo(g); local t = math.min(200 * k * (w - 24) * k / q:largura(texto, "I7", 200 * k), 300 * k); q:txt(w * k / 2, 182 * k + t * .36, texto, "I7", t, { al = "c", cor = QUASE }); lim = copia(g) end
    livro(g, id, T.px(w / 2) * k, T.px(by) * k, T.px(bw) * k / BW, giro); if lim then atravessa(g, lim, fundo) end
    if k > 1 then g = RenderImage:scaleBlitBuffer(g, L, A, true) end
    p.bb:blitFrom(g, 0, 0, 0, 0, L, A); g:free()
end
return C
