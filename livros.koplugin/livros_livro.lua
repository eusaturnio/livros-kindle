--[[ Livros no Kindle: o livro por dentro.
     O aplicativo guarda o texto em blocos e a leitura como uma posição: letras desde o começo do livro.
     Aqui o texto vira um EPUB em que cada bloco tem lugar conhecido, e um mapa leva da posição do aplicativo
     ao ponto da página do KOReader, e de volta, letra por letra. PDF e quadrinhos usam o número da página. ]]
local bit = require("bit")
local B = require("livros_base")
local D = require("livros_dados")
local J = require("livros_junta")
local Z = require("livros_zip")

local L = { VERSAO = 1 }
local V = B.v

local ESC = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }
local function esc(s) return (s:gsub('[&<>"]', ESC)) end
local NB = "\194\160"
-- espaços repetidos ou nas pontas seriam engolidos e tirariam a contagem do lugar; viram espaços fixos, um por um
local function firme(s)
    s = s:gsub("[%z\1-\31\127]", " ")
    if s:find("  ", 1, true) then s = s:gsub(" ( +)", function(x) return " " .. NB:rep(#x) end) end
    return (s:gsub("^ ", NB):gsub(" $", NB))
end

-- a mesma regra de alinhamento do aplicativo (js/book.js), no modo justificado
local function alinha(b)
    if b.t == "tr" then return "l" end
    local cr = b.al == "c" or b.al == "r"
    if b.t == "h1" or b.t == "h2" then return cr and b.al or "c" end
    return cr and B.u16(b.s) < 140 and b.al or "j"
end

local function titulo(x) return x.t == "h1" or x.t == "h2" end
-- capítulos: a mesma divisão da leitura do aplicativo (js/reader.js)
local function trechos(bl)
    local o, a, n, corpo = {}, 1, 0, false
    for i, x in ipairs(bl) do
        if i > a and (x.t == "h1" and corpo or V(x.nb) and n > 0 or n > 45000) then o[#o + 1] = { a, i - 1 }; a = i; n = 0; corpo = false end
        n = n + #x.s; if not titulo(x) then corpo = true end
    end
    o[#o + 1] = { a, #bl }; return o
end

local TIPO = { ["image/jpeg"] = "jpg", ["image/png"] = "png", ["image/gif"] = "gif", ["image/webp"] = "webp", ["image/svg+xml"] = "svg", ["image/bmp"] = "bmp" }
local CSS = [[
p { margin: 0; text-indent: 0; text-align: justify; }
p.p { text-indent: 1.35em; }
h1 { font-size: 1.5em; margin: 1.6em 0 1.2em; text-align: center; text-indent: 0; font-weight: normal; font-style: italic; hyphens: none; }
h2 { font-size: 1.12em; margin: 1em 0 .5em; text-align: center; text-indent: 0; font-weight: normal; hyphens: none; }
p.q { margin: 0 2.2em .4em; font-size: .94em; }
p.hr { text-align: center; text-indent: 0; margin: .8em 0; }
div.im { text-align: center; text-indent: 0; margin: .6em 0; }
div.im img { max-width: 100%; }
.c { text-align: center !important; text-indent: 0 !important; } .r { text-align: right !important; text-indent: 0 !important; } .l { text-align: left; }
span.i { font-style: italic; } span.b { font-weight: bold; } span.x { font-style: normal; } span.u { font-size: .68em; vertical-align: super; } span.d { font-size: .68em; vertical-align: sub; }
span.i.b { font-style: italic; font-weight: bold; }
p.tr { text-indent: 0; text-align: left; margin: .15em 0; } .cel::before { content: "  |  "; }
a { text-decoration: none; color: inherit; }
]]

-- escreve um bloco e devolve onde ficou cada pedaço: { tipo, ordem, começo, tamanho }
local function bloco(x, n, paginas, destino)
    local s = firme(x.s); local len = B.u16(x.s); local raras
    if #s > 0 and s:find("[\240-\247]") then raras = B.lista{}; local p = 0; for ch in s:gmatch("[%z\1-\127\192-\255][\128-\191]*") do if #ch == 4 then raras[#raras + 1] = p; p = p + 2 else p = p + 1 end end end
    local cortes, vistos = {}, {}
    local function corta(p) p = math.max(0, math.min(len, p)); if not vistos[p] then vistos[p] = true; cortes[#cortes + 1] = p end end
    corta(0); corta(len)
    for _, r in ipairs(x.r or {}) do corta(r[1]); corta(r[2]) end
    for _, k in ipairs(x.k or {}) do corta(k[1]); corta(k[2]) end
    local cel = {}; for i, c in ipairs(x.t == "tr" and x.c or {}) do corta(c); if i > 1 then cel[c] = true end end
    local marco = {}; for _, p in ipairs(paginas) do corta(p[1]); marco[math.max(0, math.min(len, p[1]))] = p[2] end
    table.sort(cortes)
    local o, g, nt, ns, na, texto = {}, B.lista{}, 0, 0, 0, false
    if marco[0] then ns = ns + 1; o[#o + 1] = '<span id="p' .. marco[0] .. '"></span>' end
    -- posições em bytes, andando uma vez só pelo texto
    local ib, pu = 1, 0
    local function anda(ate) local i0 = ib; while pu < ate and ib <= #s do local c = s:byte(ib); if c < 128 then ib = ib + 1; pu = pu + 1 elseif c >= 240 then ib = ib + 4; pu = pu + 2 elseif c >= 224 then ib = ib + 3; pu = pu + 1 else ib = ib + 2; pu = pu + 1 end end return s:sub(i0, ib - 1) end
    for i = 1, #cortes - 1 do
        local a, z = cortes[i], cortes[i + 1]; local t = esc(anda(z)); local st, li = 0, nil
        for _, r in ipairs(x.r or {}) do if a >= r[1] and a < r[2] then st = bit.bor(st, r[3]) end end
        for _, k in ipairs(x.k or {}) do if a >= k[1] and a < k[2] then li = k end end
        local cl = {}
        if st > 0 then
            if bit.band(st, 1) > 0 then cl[#cl + 1] = titulo(x) and "x" or "i" end
            if bit.band(st, 2) > 0 then cl[#cl + 1] = "b" end
            if bit.band(st, 4) > 0 then cl[#cl + 1] = "u" elseif bit.band(st, 8) > 0 then cl[#cl + 1] = "d" end
        end
        if cel[a] then cl[#cl + 1] = "cel" end
        local alvo = li and destino(li[3]); local c = #cl > 0 and ' class="' .. table.concat(cl, " ") .. '"' or ""
        if alvo then
            na = na + 1; texto = false; g[#g + 1] = B.lista{ "a", na, a, z - a }
            o[#o + 1] = '<a' .. c .. (V(li[4]) and ' epub:type="noteref"' or "") .. ' href="' .. esc(alvo) .. '">' .. t .. "</a>"
        elseif c ~= "" then ns = ns + 1; texto = false; g[#g + 1] = B.lista{ "span", ns, a, z - a }; o[#o + 1] = "<span" .. c .. ">" .. t .. "</span>"
        else -- texto corrido: junta com o anterior se nada os separa
            if texto then local u = g[#g]; u[4] = u[4] + z - a else nt = nt + 1; texto = true; g[#g + 1] = B.lista{ "t", nt, a, z - a } end
            o[#o + 1] = t
        end
        if marco[z] and z < len then ns = ns + 1; texto = false; o[#o + 1] = '<span id="p' .. marco[z] .. '"></span>' end
    end
    return table.concat(o), g, raras
end

-- ---------- do pacote .livros ao arquivo de leitura ----------
local function epub(z, id, destino, vez)
    local b = D.livros[id].livro; local d = B.dec(z:pega("textos/" .. id .. ".json")); local bl = d.blocks
    local o = 0; for _, x in ipairs(bl) do x.o = o; o = o + B.u16(x.s) + 1 end
    local function em(pos) local a, c = 1, #bl; while a < c do local m = math.floor((a + c + 1) / 2); if bl[m].o <= pos then a = m else c = m - 1 end end return a end
    local pgs = {}; for i, p in ipairs(b.st or {}) do local n = em(p); pgs[n] = pgs[n] or {}; table.insert(pgs[n], { p - bl[n].o, i + 1 }) end
    local secs, secDe = trechos(bl), {}; for s, r in ipairs(secs) do for i = r[1], r[2] do secDe[i] = s end end
    local function destino_(v)
        if type(v) == "string" then return v end
        if type(v) == "number" then local n = em(v); return "s" .. secDe[n] .. ".xhtml#b" .. n end
    end
    local tipos = z:pega("tipos.json"); tipos = tipos and B.dec(tipos) or {}
    local w = Z.novo(destino); w:poe("mimetype", "application/epub+zip")
    w:poe("META-INF/container.xml", '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="c.opf" media-type="application/oebps-package+xml"/></rootfiles></container>')
    w:poe("e.css", CSS)
    local imgs, itens, mapa, linhas, dobradas = {}, {}, B.lista{}, {}, {}
    for s, r in ipairs(secs) do
        local h, conta, ant = {}, {}, nil
        for i = r[1], r[2] do
            local x = bl[i]; local tag, txt, g, raras = "p", "", B.lista{}, nil
            local function cl(...) local t = {}; for _, c in ipairs{ ... } do if c then t[#t + 1] = c end end return #t > 0 and ' class="' .. table.concat(t, " ") .. '"' or "" end
            if x.t == "img" then
                tag = "div"; local e = imgs[x.src]
                if e == nil then
                    local nome = require("livros_sinc").encNome(id .. ":" .. x.src); local dado = z:pega("blobs/" .. nome)
                    if dado then local mt = tipos["blobs/" .. id .. ":" .. x.src] or ""; e = "i" .. (#itens + 1) .. "." .. (TIPO[mt] or "jpg"); w:poe(e, dado); itens[#itens + 1] = { e, TIPO[mt] and mt or "image/jpeg" } else e = false end
                    imgs[x.src] = e
                end
                txt = '<div class="im" id="b' .. i .. '">' .. (pgs[i] and '<span id="p' .. pgs[i][1][2] .. '"></span>' or "") .. (e and '<img src="' .. e .. '" alt=""/>' or "") .. "</div>"
            elseif x.t == "hr" then txt = '<p class="hr" id="b' .. i .. '">' .. (pgs[i] and '<span id="p' .. pgs[i][1][2] .. '"></span>' or "") .. "* * *</p>"
            else
                local c, al; c, g, raras = bloco(x, i, pgs[i] or {}, destino_); al = alinha(x)
                if titulo(x) then tag = x.t; txt = "<" .. tag .. ' id="b' .. i .. '"' .. cl(al == "r" and "r") .. ">" .. c .. "</" .. tag .. ">"
                else
                    local rec = x.t == "p" and al == "j" and x.s:sub(1, 3) ~= "•" and ant and (ant.t == "p" or ant.t == "q")
                    txt = '<p id="b' .. i .. '"' .. cl(rec and "p" or x.t == "q" and "q" or x.t == "tr" and "tr", al ~= "j" and al ~= "l" and al) .. ">" .. c .. "</p>"
                end
            end
            conta[tag] = (conta[tag] or 0) + 1
            mapa[i] = B.objeto{ o = x.o, s = s, e = tag, n = conta[tag], g = g, u = raras }
            h[#h + 1] = txt; ant = x; linhas[i] = (x.s:gsub("[\r\n]", " ")); dobradas[i] = B.dobra(linhas[i])
        end
        w:poe("s" .. s .. ".xhtml", '<?xml version="1.0" encoding="UTF-8"?>\n<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><head><title></title><link rel="stylesheet" type="text/css" href="e.css"/></head><body>' .. table.concat(h) .. "</body></html>")
        if s % 6 == 0 and vez then vez() end
    end
    local toc, pl = {}, {}
    for _, t in ipairs(b.toc or {}) do local n = em(t.p); toc[#toc + 1] = '<li><a href="s' .. secDe[n] .. ".xhtml#b" .. n .. '">' .. esc(t.t) .. "</a></li>" end
    for i, p in ipairs(b.st or {}) do local n = em(p); pl[#pl + 1] = '<li><a href="s' .. secDe[n] .. ".xhtml#p" .. (i + 1) .. '">' .. (i + 1) .. "</a></li>" end
    w:poe("nav.xhtml", '<?xml version="1.0" encoding="UTF-8"?>\n<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><head><title></title></head><body><nav epub:type="toc"><ol>' .. table.concat(toc) .. '</ol></nav><nav epub:type="page-list"><ol>' .. table.concat(pl) .. "</ol></nav></body></html>")
    local man, sp = { '<item id="n" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/><item id="e" href="e.css" media-type="text/css"/>' }, {}
    for s = 1, #secs do man[#man + 1] = '<item id="s' .. s .. '" href="s' .. s .. '.xhtml" media-type="application/xhtml+xml"/>'; sp[#sp + 1] = '<itemref idref="s' .. s .. '"/>' end
    for i, im in ipairs(itens) do man[#man + 1] = '<item id="i' .. i .. '" href="' .. im[1] .. '" media-type="' .. im[2] .. '"/>' end
    local lang = V(b.lang) or "pt"; if not lang:match("^[%a%-]+$") then lang = "pt" end
    w:poe("c.opf", '<?xml version="1.0" encoding="UTF-8"?>\n<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="u"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="u">livros-' .. id .. "</dc:identifier><dc:title>" .. esc(b.title or "") .. "</dc:title><dc:creator>" .. esc(V(b.author) or "") .. "</dc:creator><dc:language>" .. lang .. "</dc:language></metadata><manifest>" .. table.concat(man) .. "</manifest><spine>" .. table.concat(sp) .. "</spine></package>")
    w:termina()
    local p = B.pasta(B.dir .. "/textos/" .. id)
    B.gravaJson(p .. "/mapa.json", mapa); B.grava(p .. "/texto.txt", table.concat(linhas, "\n") .. "\n"); B.grava(p .. "/dobra.txt", table.concat(dobradas, "\n") .. "\n")
end

local function assinatura(b) return B.sha1(L.VERSAO .. B.canon(B.lista{ b.st or B.nulo, b.len or B.nulo, b.toc or B.nulo })) end
-- pacote: caminho do .livros já baixado
function L.monta(id, pacote, rev, vez)
    local b = D.livros[id].livro; local z = Z.arquivo(pacote); local pasta = B.pasta(B.dir .. "/leitura/" .. id); local nome = B.nome(b.title)
    local ok, e = pcall(function()
        if b.kind == "texto" then nome = nome .. ".epub"; epub(z, id, pasta .. "/" .. nome .. ".parte", vez)
        elseif b.kind == "pdf" then nome = nome .. ".pdf"; if not z:copia("files/" .. require("livros_sinc").encNome(id .. ":0"), pasta .. "/" .. nome .. ".parte") then error("Este PDF foi salvo sem o arquivo original. Adicione-o de novo no aplicativo.", 0) end
        else
            nome = nome .. ".cbz"; local w = Z.novo(pasta .. "/" .. nome .. ".parte"); local tipos = z:pega("tipos.json"); tipos = tipos and B.dec(tipos) or {}
            for i = 0, (V(b.n) or 0) - 1 do local d = z:pega("blobs/" .. require("livros_sinc").encNome(id .. ":p" .. i)); if d then w:poe(string.format("%05d.%s", i + 1, TIPO[tipos["blobs/" .. id .. ":p" .. i]] or "jpg"), d) end if vez and i % 5 == 0 then vez() end end
            w:termina()
        end
        for n in require("libs/libkoreader-lfs").dir(pasta) do if n:match("%.epub$") or n:match("%.pdf$") or n:match("%.cbz$") then os.remove(pasta .. "/" .. n) end end
        os.rename(pasta .. "/" .. nome .. ".parte", pasta .. "/" .. nome)
        pcall(require("livros_sinc").capaDoZip, z, id, rev)
        B.pasta(B.dir .. "/textos/" .. id)
        B.gravaJson(B.dir .. "/textos/" .. id .. "/info.json", B.objeto{ arquivo = nome, rev = rev, sig = assinatura(b), quando = B.agora() })
    end)
    z:fecha(); if not ok then os.remove(pasta .. "/" .. nome .. ".parte"); error(e, 0) end
end
-- o texto daqui ainda é o do Drive?
function L.atual(id) local i = D.pronto(id); if not i then return false end local c = D.recs["c:" .. id]; return (not c or i.rev == c.rev) and i.sig == assinatura(D.livros[id].livro), i end
function L.caminho(id) local i = D.pronto(id); return i and B.dir .. "/leitura/" .. id .. "/" .. i.arquivo end
function L.idDe(arq) return arq and arq:match("/livros/leitura/([^/]+)/[^/]+$") end

-- ---------- posição ↔ ponto da página ----------
local M = {}; M.__index = M
function L.mapa(id)
    local m = B.leJson(B.dir .. "/textos/" .. id .. "/mapa.json"); if not m then return nil end
    local o = setmetatable({ b = m, i = {} }, M)
    for n, x in ipairs(m) do local s = o.i[x.s]; if not s then s = {}; o.i[x.s] = s end s[x.e] = s[x.e] or {}; s[x.e][x.n] = n end
    return o
end
function M:em(pos) local a, z = 1, #self.b; while a < z do local m = math.floor((a + z + 1) / 2); if self.b[m].o <= pos then a = m else z = m - 1 end end return a end
local function raras(x, a, z) local n = 0; for _, p in ipairs(x.u or {}) do if p >= a and p < z then n = n + 1 end end return n end
-- fim: a posição é o fim de um trecho, então vale o pedaço que termina nela
function M:ponto(pos, fim)
    local n = self:em(fim and pos > 0 and pos - 1 or pos); local x = self.b[n]; local c = "/body/DocFragment[" .. x.s .. "]/body/" .. x.e .. "[" .. x.n .. "]"
    local p, g = pos - x.o, nil; if #x.g == 0 then return c end
    for _, q in ipairs(x.g) do if fim and p > q[3] and p <= q[3] + q[4] or not fim and p >= q[3] and p < q[3] + q[4] then g = q; break end end
    if not g then g = x.g[#x.g]; p = math.min(p, g[3] + g[4]) end
    local k = p - g[3]; k = k - raras(x, g[3], p)
    return c .. (g[1] == "t" and "/text()[" .. g[2] .. "]." or "/" .. g[1] .. "[" .. g[2] .. "]/text().") .. k
end
function M:pos(xp)
    if type(xp) ~= "string" then return nil end
    local s, resto = xp:match("^/body/DocFragment%[(%d+)%](.*)$"); if not s then resto = xp:match("^/body/DocFragment(.*)$"); s = 1; if not resto then return nil end end
    s = tonumber(s); local bs = self.i[s]; if not bs then return nil end
    -- caixas criadas pelo leitor não contam
    resto = resto:gsub("/autoBoxing%[?%d*%]?", ""):gsub("/pseudoElem[^/]*", "")
    local t, k, r = resto:match("^/body/(%w+)%[(%d+)%](.*)$"); if not t then t, r = resto:match("^/body/(%w+)(.*)$"); k = 1 end
    local primeiro; for n, x in ipairs(self.b) do if x.s == s then primeiro = x.o; break end end
    local n = t and bs[t] and bs[t][tonumber(k)]; if not n then return primeiro end
    local x = self.b[n]; r = r or ""; if #x.g == 0 then return x.o end
    local off = tonumber(r:match("%.(%d+)$") or 0); local e, i = r:match("^/(%a+)%[?(%d*)%]?"); local text = r:match("^/text%(%)")
    local g
    if text then i = tonumber(r:match("^/text%(%)%[(%d+)%]") or 1); for _, q in ipairs(x.g) do if q[1] == "t" and q[2] == i then g = q; break end end
    elseif e then i = tonumber(i) or 1; for _, q in ipairs(x.g) do if q[1] == e and q[2] == i then g = q; break end end end
    if not g then return x.o end
    -- de letras para a contagem do aplicativo
    local p = g[3]; if x.u then local c = off; while c > 0 do local rara = false; for _, u in ipairs(x.u) do if u == p then rara = true; break end end p = p + (rara and 2 or 1); c = c - 1 end else p = p + off end
    return x.o + math.min(p, g[3] + g[4])
end

-- o texto entre duas posições, como o aplicativo o guarda na marcação
function L.trecho(id, a, z)
    local m = B.leJson(B.dir .. "/textos/" .. id .. "/mapa.json"); local n, o = 0, {}
    for l in io.lines(B.dir .. "/textos/" .. id .. "/texto.txt") do n = n + 1; local x = m[n]; if not x or x.o >= z then break end local len = B.u16(l); if x.o + len > a then local p = B.pedaco(l, math.max(0, a - x.o), z - x.o); if p ~= "" then o[#o + 1] = p end end end
    return (table.concat(o, " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- busca no texto: até `max` achados { pos, antes, achado, depois }
function L.busca(id, q, max)
    local p = B.dir .. "/textos/" .. id; if not B.existe(p .. "/dobra.txt") then return {} end
    local d = B.le(p .. "/dobra.txt"); local o, i = {}, d:find(q, 1, true); if not i then return o end
    local m, txt, ini = B.leJson(p .. "/mapa.json"), {}, {}; for l in io.lines(p .. "/texto.txt") do txt[#txt + 1] = l end
    local n, c = 1, 1; while true do ini[n] = c; local f = d:find("\n", c, true); if not f then break end c = f + 1; n = n + 1 end
    local ult = 0
    while i and #o < max do
        local a, z = 1, #ini; while a < z do local k = math.floor((a + z + 1) / 2); if ini[k] <= i then a = k else z = k - 1 end end
        if a ~= ult and m[a] and txt[a] then local x = B.u16(d:sub(ini[a], i - 1)); local n2 = B.u16(q); ult = a; o[#o + 1] = { pos = m[a].o + x, antes = B.pedaco(txt[a], math.max(0, x - 30), x), achado = B.pedaco(txt[a], x, x + n2), depois = B.pedaco(txt[a], x + n2, x + n2 + 60) } end
        i = d:find(q, i + #q, true)
    end
    return o
end

-- ---------- marcações: aplicativo ↔ KOReader ----------
local COR = { amarelo = "yellow", verde = "green", azul = "blue", vermelho = "red", roxo = "purple", laranja = "orange", rosa = "red" }
local DECOR = { yellow = "amarelo", green = "verde", olive = "verde", blue = "azul", cyan = "azul", red = "vermelho", purple = "roxo", orange = "laranja", gray = "amarelo" }
-- numa tela sem cor, azul ou roxo por cima do texto ficariam quase pretos: ali todas usam o mesmo cinza claro, e a cor certa fica guardada à parte
function L.corTela(c) if require("device").screen:isColorEnabled() then return COR[c] end return "gray" end
local function data(t) return os.date("%Y-%m-%d %H:%M:%S", math.floor((V(t) or B.agora()) / 1000)) end
-- dims(página) → largura e altura, em PDF
function L.paraLeitor(id, mapa, dims)
    local b, o = D.livros[id].livro, {}
    for _, m in ipairs(b.marks or {}) do
        if (m.f == nil or m.f == B.nulo) and type(m.c) == "string" and COR[m.c] then -- fitas adesivas ficam só no aplicativo
            local a = { livros_id = m.id, livros_cor = m.c, drawer = "lighten", color = L.corTela(m.c), text = V(m.s) or "", note = V(m.nt), datetime = data(m.t) }
            if mapa and not V(m.pg) then a.pos0, a.pos1 = mapa:ponto(m.a), mapa:ponto(m.b, true); a.page = a.pos0; o[#o + 1] = a
            elseif dims and V(m.pg) and m.r and #m.r > 0 then
                local w, h = dims(m.pg); a.page = m.pg; a.pboxes = {}
                for _, r in ipairs(m.r) do a.pboxes[#a.pboxes + 1] = { x = r[1] * w, y = r[2] * h, w = r[3] * w, h = r[4] * h } end
                local p, q = a.pboxes[1], a.pboxes[#a.pboxes]
                a.pos0 = { page = m.pg, x = p.x + 1, y = p.y + p.h / 2, zoom = 1, rotation = 0 }; a.pos1 = { page = m.pg, x = q.x + q.w - 1, y = q.y + q.h / 2, zoom = 1, rotation = 0 }; o[#o + 1] = a
            end
        end
    end
    for _, f in ipairs(b.fitas or {}) do o[#o + 1] = { livros_fita = f, page = mapa and mapa:ponto(f) or f + 1, datetime = data(), text = nil } end
    return o
end
-- anotacoes: o que está no KOReader; postas: { ids = {id=true}, fitas = {pos=true} } que foram levadas para lá
function L.doLeitor(id, mapa, anotacoes, postas, dims)
    local b, mudou = D.livros[id].livro, false; local vistas, fitasV, novas, novasF = {}, {}, {}, {}; local por = {}
    for _, m in ipairs(b.marks or {}) do por[m.id] = m end
    for _, a in ipairs(anotacoes) do
        if a.drawer then
            local m = a.livros_id and por[a.livros_id]
            if a.livros_id then vistas[a.livros_id] = true end
            local cor = a.livros_cor; if not cor or L.corTela(cor) ~= a.color then cor = DECOR[a.color] or "amarelo"; a.livros_cor = cor end
            local nota = V(a.note)
            if m then
                if m.c ~= cor then m.c = cor; mudou = true end
                if V(m.nt) ~= nota then m.nt = nota; mudou = true end
                if mapa and not V(m.pg) then -- trecho esticado ou encolhido no Kindle
                    local p, q = mapa:pos(a.pos0), mapa:pos(a.pos1)
                    if p and q and q > p and (mapa:ponto(m.a) ~= mapa:ponto(p) or mapa:ponto(m.b, true) ~= mapa:ponto(q, true)) then m.a, m.b = p, q; m.s = B.pedaco(L.trecho(id, p, q), 0, 600); mudou = true end
                end
            elseif not a.livros_id then
                local n = B.objeto{ id = B.uid(), c = cor, nt = nota, t = B.agora() }
                if mapa then
                    local p, q = mapa:pos(a.pos0), mapa:pos(a.pos1)
                    if p and q and q > p then n.a, n.b = p, q; n.s = B.pedaco(L.trecho(id, p, q), 0, 600) else n = nil end
                elseif dims and a.pboxes and #a.pboxes > 0 then
                    local w, h = dims(a.page); n.pg = a.page; n.a = a.page - 1; n.b = a.page - 1; n.r = B.lista{}; n.s = B.pedaco(a.text or "", 0, 600)
                    local function c5(v) return math.floor(v * 1e5 + .5) / 1e5 end
                    for _, x in ipairs(a.pboxes) do n.r[#n.r + 1] = B.lista{ c5(x.x / w), c5(x.y / h), c5(x.w / w), c5(x.h / h) } end
                else n = nil end
                if n then novas[#novas + 1] = n; a.livros_id = n.id; vistas[n.id] = true; postas.ids[n.id] = true end
            end
        elseif a.livros_fita then fitasV[a.livros_fita] = true
        else local p; if mapa then p = mapa:pos(a.page) else p = tonumber(a.page) and a.page - 1 end if p then novasF[#novasF + 1] = p; a.livros_fita = p; fitasV[p] = true; postas.fitas[p] = true end end
    end
    -- só some do livro o que foi apagado aqui
    local ms = B.lista{}; for _, m in ipairs(b.marks or {}) do if postas.ids[m.id] and not vistas[m.id] then mudou = true; postas.ids[m.id] = nil else ms[#ms + 1] = m end end
    for _, n in ipairs(novas) do ms[#ms + 1] = n; mudou = true end b.marks = ms
    local fs, tem = B.lista{}, {}; for _, f in ipairs(b.fitas or {}) do if postas.fitas[f] and not fitasV[f] then mudou = true; postas.fitas[f] = nil elseif not tem[f] then tem[f] = true; fs[#fs + 1] = f end end
    for _, f in ipairs(novasF) do if not tem[f] then tem[f] = true; fs[#fs + 1] = f; mudou = true end end table.sort(fs); b.fitas = fs
    return mudou
end
return L
