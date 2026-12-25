--[[ Livros no Kindle: a letra da leitura e a janela Aa.
     Como no Kindle: temas, fonte, layout e melhorias, com a página mudando atrás. As escolhas valem para todos os livros de texto. ]]
local ButtonDialog = require("ui/widget/buttondialog")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local FontList = require("fontlist")
local B = require("livros_base")
local T = require("livros_tela")

local A = { aba = "fonte", pg = 1 }
-- o que vale para quem nunca mexeu
local BASE = { fonte = "Literata", tam = 23, peso = 1, marg = 40, linha = 110, par = 0, pal = 2, let = 0, alin = "j", contr = 3, nitid = true, hif = true }
local TEMAS = { { "Padrão", "Equilibrado", {} }, { "Compacto", "Mais texto por página", { tam = 20, marg = 25, linha = 100, par = 0 } }, { "Confortável", "Mais espaço para respirar", { tam = 25, marg = 55, linha = 125, par = 1 } }, { "Letra grande", "Para ler de longe", { tam = 31, marg = 30, linha = 115, par = 1, peso = 2, alin = "l" } } }
local DOTEMA = { "tam", "peso", "marg", "linha", "par", "pal", "let", "alin" }
local PESO = { [0] = 0, .5, 1, 1.5, 2, 3 }
local GAMA = { 15, 20, 25, 30, 36 }
local PALAVRA = { { 95, 75 }, { 112, 88 }, { 130, 100 }, { 150, 115 } }
local ORDEM = { "Bookerly", "Literata", "Amazon Ember", "Lora", "Inter", "Atkinson", "Caecilia", "Palatino", "Baskerville", "Georgia", "Futura", "Helvetica", "Noto Serif", "Lexend", "OpenDyslexic" }

-- desligado (false) e zero são escolhas da pessoa; só o que falta volta ao padrão
local function dado(x) if x ~= B.nulo then return x end end
function A.le() local a, o = B.aj("leitura") or {}, {}; for k, v in pairs(BASE) do local x = dado(a[k]); if type(x) ~= type(v) then x = v end o[k] = x end if not T.arquivo(o.fonte) then o.fonte = BASE.fonte end return o end
local function lembra(t) local a = B.aj("leitura") or B.objeto{}; for k, v in pairs(t) do a[k] = v end B.aj("leitura", a) end
-- o que o KOReader não tem como botão vai como estilo do livro
function A.css(o)
    local c = {}; local function p(s) c[#c + 1] = s end
    if o.alin == "l" then p("p { text-align: left !important; }") elseif o.alin == "c" then p("p, p.p { text-align: center !important; text-indent: 0 !important; }") end
    if o.par > 0 then p(("p { margin-bottom: %.2fem !important; }"):format(o.par * .3)) end
    if o.let > 0 then p(("p { letter-spacing: %.2fem !important; }"):format(o.let * .02)) end
    if not o.hif then p("* { hyphens: none !important; }") end
    return table.concat(c, "\n")
end
-- antes de abrir: grava tudo nas opções do livro
function A.poe(ds)
    local o = A.le(); ds:saveSetting("font_face", o.fonte); ds:saveSetting("copt_font_size", o.tam); ds:saveSetting("copt_h_page_margins", { o.marg, o.marg }); ds:saveSetting("copt_line_spacing", o.linha)
    ds:saveSetting("copt_font_base_weight", PESO[o.peso] or 0); ds:saveSetting("copt_font_gamma", GAMA[o.contr] or 15); ds:saveSetting("copt_font_hinting", o.nitid and 2 or 0); ds:saveSetting("copt_font_kerning", 3); ds:saveSetting("copt_word_spacing", PALAVRA[o.pal] or PALAVRA[2])
    ds:saveSetting("book_style_tweak", A.css(o)); ds:saveSetting("book_style_tweak_enabled", true)
end
-- com o livro aberto: muda só o que é diferente
local function aplica(ui, novo)
    local v = A.le(); lembra(novo); if not ui then return end local o = A.le(); local function ev(...) ui:handleEvent(Event:new(...)) end
    if o.fonte ~= v.fonte then ev("SetFont", o.fonte) end
    if o.tam ~= v.tam then ev("SetFontSize", o.tam) end
    if o.linha ~= v.linha then ev("SetLineSpace", o.linha) end
    if o.marg ~= v.marg then local m = { o.marg, o.marg }; ui.document.configurable.h_page_margins = m; ev("SetPageHorizMargins", m) end
    if o.peso ~= v.peso then ev("SetFontBaseWeight", PESO[o.peso]) end
    if o.contr ~= v.contr then ev("SetFontGamma", GAMA[o.contr]) end
    if o.nitid ~= v.nitid then ev("SetFontHinting", o.nitid and 2 or 0) end
    if o.pal ~= v.pal then ev("SetWordSpacing", PALAVRA[o.pal]) end
    local c = A.css(o); if c ~= A.css(v) then ui.styletweak.book_style_tweak = c; ui.styletweak.book_style_tweak_enabled = true; ui.styletweak:updateCssText(true) end
end

local function fontes() local l = {}; for _, n in ipairs(ORDEM) do if T.arquivo(n) then l[#l + 1] = n end end return l end
function A.maisFontes(escolhe)
    local d, bs, ns = nil, {}, {}; local eh = {}; for _, n in ipairs(ORDEM) do eh[n] = true end
    for n in pairs(FontList.fontnames) do if not eh[n] and T.arquivo(n) and not n:find("Symbol") and not n:find("Icon") and not n:find("Nerd") then ns[#ns + 1] = n end end table.sort(ns)
    for _, n in ipairs(ns) do bs[#bs + 1] = { { text = n, align = "left", callback = function() UIManager:close(d); escolhe(n) end } } end
    d = ButtonDialog:new{ title = "Outras fontes do KOReader", title_align = "center", buttons = bs, rows_per_page = { 8, 6 } }; UIManager:show(d)
end

local ABAS = { { "temas", "Temas" }, { "fonte", "Fonte" }, { "layout", "Layout" }, { "melhora", "Melhorias" } }
-- sem livro aberto (ui nil), só guarda as escolhas e avisa em mudou()
function A.abre(ui, fechou, mudou)
    local j; local function muda(n) aplica(ui, n); if mudou then mudou() end UIManager:scheduleIn(.1, function() if j.img then j:refaz() end end) end
    local function um(k, v) muda{ [k] = v } end
    j = T.Faixa:new{ aoFechar = fechou, desenha = function(self, p)
        local H, alt = T.altura(), 334; local y = H - alt; local o = A.le(); self.partes = { { 0, y, 600, alt } }; p:ret(0, y, 600, 2)
        for i, a in ipairs(ABAS) do local x = 12 + (i - 1) * 132; local on = A.aba == a[1]; p:txt(x + 66, y + 31, a[2], on and "I7" or "I5", 16, { al = "c" }); if on then p:ret(x + 16, y + 43, 100, 4) end p:zona(x, y, 132, 48, function() A.aba = a[1]; self:refaz() end) end
        p:botIco("x", 546, y, function() self:tchau() end, 22); p:ret(0, y + 47, 600, 1, T.CLARO); y = y + 48
        if A.aba == "temas" then
            local at = {}; for i, t in ipairs(TEMAS) do at[i] = true; for _, k in ipairs(DOTEMA) do local x = t[3][k]; if x == nil then x = BASE[k] end if o[k] ~= x then at[i] = false end end end
            for i, t in ipairs(TEMAS) do local x, Y = 20 + ((i - 1) % 2) * 284, y + 16 + math.floor((i - 1) / 2) * 82; p:caixa(x, Y, 276, 72, { r = 14, traco = at[i] and 4 or 2 }); p:txt(x + 38, Y + 47, "Aa", "L4", 16 + (i == 1 and 6 or i == 2 and 2 or i == 3 and 8 or 13), { al = "c" }); p:txt(x + 76, Y + 32, t[1], "I7", 15.5, { max = 190 }); p:txt(x + 76, Y + 53, t[2], "I4", 13.5, { max = 192 })
                p:zona(x, Y, 276, 72, function() local n = {}; for _, k in ipairs(DOTEMA) do local v = t[3][k]; if v == nil then v = BASE[k] end n[k] = v end muda(n) end) end
            local meu = B.aj("tema"); local Y = y + 188; p:ret(20, Y, 560, 1, T.CLARO); p:txt(20, Y + 40, "Meu tema", "I6", 15.5)
            p:bot(300, Y + 16, 136, 38, meu and "Usar" or "Vazio", meu and function() local n = {}; for k in pairs(BASE) do local v = dado(meu[k]); if v ~= nil then n[k] = v end end muda(n) end)
            p:bot(444, Y + 16, 136, 38, "Salvar atual", function() local n = B.objeto{}; for k, v in pairs(o) do n[k] = v end B.aj("tema", n); self:refaz() end)
            p:txt(20, Y + 74, "O seu tema guarda também a fonte e as melhorias.", "I4", 13.5, { cor = T.CINZA })
        elseif A.aba == "fonte" then
            local l = fontes(); local n = math.ceil((#l + 1) / 6); A.pg = math.max(1, math.min(n, A.pg)); self.lado = function(_, d) local q = A.pg + d; if q >= 1 and q <= n then A.pg = q; self:refaz() end end
            for i = 1, 6 do local k = (A.pg - 1) * 6 + i; local x, Y = 20 + ((i - 1) % 3) * 189, y + 14 + math.floor((i - 1) / 3) * 54; if l[k] then local on = o.fonte == l[k]; p:caixa(x, Y, 181, 46, { r = 12, traco = 2, fundo = on and T.PRETO or T.BRANCO }); p:txt(x + 90.5, Y + 30, l[k], T.arquivo(l[k]), 18, { al = "c", max = 168, cor = on and T.BRANCO or T.PRETO }); p:zona(x, Y - 4, 181, 54, function() if not on then um("fonte", l[k]) end end)
                elseif k == #l + 1 then p:caixa(x, Y, 181, 46, { r = 12, traco = 2, cor = T.CLARO }); p:txt(x + 90.5, Y + 28.5, "Outras…", "I6", 15, { al = "c" }); p:zona(x, Y - 4, 181, 54, function() A.maisFontes(function(f) um("fonte", f) end) end) end end
            if n > 1 then if A.pg > 1 then p:botIco("left", 200, y + 116, function() self:lado(-1) end, 20) end if A.pg < n then p:botIco("right", 352, y + 116, function() self:lado(1) end, 20) end p:txt(300, y + 145, A.pg .. " de " .. n, "I6", 14.5, { al = "c" }) end
            p:regua(y + 192, "Tamanho", o.tam, 12, 44, 1, function(v) um("tam", v) end); p:regua(y + 246, "Negrito", o.peso, 0, 5, 1, function(v) um("peso", v) end)
        elseif A.aba == "layout" then
            p:txt(20, y + 38, "Alinhar", "I6", 15.5); p:escolha(138, y + 14, 442, { { "j", "Justificado", "aj" }, { "l", "Esquerda", "al" }, { "c", "Centro", "ac" } }, o.alin, function(v) um("alin", v) end)
            p:regua(y + 80, "Margens", o.marg, 0, 100, 5, function(v) um("marg", v) end); p:regua(y + 126, "Linhas", o.linha, 80, 160, 5, function(v) um("linha", v) end, o.linha .. "%"); p:regua(y + 172, "Parágrafos", o.par, 0, 5, 1, function(v) um("par", v) end)
            p:regua(y + 218, "Palavras", o.pal, 1, 4, 1, function(v) um("pal", v) end); p:regua(y + 260, "Letras", o.let, 0, 5, 1, function(v) um("let", v) end)
        else
            local SN = { { true, "Ligado" }, { false, "Desligado" } }
            p:regua(y + 36, "Contraste", o.contr, 1, 5, 1, function(v) um("contr", v) end); p:regua(y + 86, "Negrito", o.peso, 0, 5, 1, function(v) um("peso", v) end)
            p:txt(20, y + 144, "Traço mais nítido", "I6", 15.5); p:escolha(330, y + 120, 250, SN, o.nitid, function(v) um("nitid", v) end)
            p:txt(20, y + 194, "Dividir palavras no fim da linha", "I6", 15.5, { max = 300 }); p:escolha(330, y + 170, 250, SN, o.hif, function(v) um("hif", v) end)
            p:ret(20, y + 226, 560, 1, T.CLARO); p:bot(20, y + 238, 230, 38, "Voltar ao padrão", function() local n = {}; for k, v in pairs(BASE) do n[k] = v end muda(n) end)
        end
    end }
    function j:onSwipe(_, g) local d = g.direction == "west" and 1 or g.direction == "east" and -1; if d and A.aba == "fonte" and self.lado then self:lado(d) elseif g.direction == "south" then self:tchau() end return true end
    UIManager:show(j); return j
end
return A
