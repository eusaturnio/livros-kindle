--[[ Livros no Kindle: a leitura.
     Quem mostra as páginas é o leitor do KOReader. Este arquivo abre o livro no ponto certo, leva e traz as marcações,
     conta páginas e minutos para as metas, e põe por cima os controles e a janela de marcar do Livros. ]]
local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local Device = require("device")
local DocSettings = require("docsettings")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local NetworkMgr = require("ui/network/manager")
local Notification = require("ui/widget/notification")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local B = require("livros_base")
local C = require("livros_capa")
local D = require("livros_dados")
local G = require("livros_google")
local L = require("livros_livro")
local R = require("livros_rede")
local S = require("livros_sinc")
local T = require("livros_tela")
local Screen = Device.screen
local V = B.v

local E = {}
local r -- o livro aberto agora: { id, ui, mapa, postas, … }
S.noLivro = function(id) return r ~= nil and r.id == id end
function E.lendo() return r ~= nil end

function E.diz(t, s) UIManager:show(InfoMessage:new{ text = t, timeout = s }) end
local function espera(t) local m = InfoMessage:new{ text = t, dismissable = false }; UIManager:show(m); UIManager:forceRePaint(); return m end
function E.conectado() local ok, v = pcall(function() return NetworkMgr:isConnected() end); return ok and v end

-- ---------- abrir ----------
local function prepara(id, pos)
    local b, arq = D.livros[id].livro, L.caminho(id); local ds = DocSettings:open(arq); local a = B.aj("leitura") or {}
    if b.kind == "texto" then
        local m = L.mapa(id); ds:saveSetting("last_xpointer", m:ponto(pos)); ds:delSetting("last_percent")
        -- livro novo para o KOReader: sem isto ele o trataria como um arquivo de versões antigas
        if ds:hasNot("cre_dom_version") then ds:saveSetting("cre_dom_version", require("document/credocument"):engineInit().getLatestDomVersion()) end
        if ds:hasNot("copt_block_rendering_mode") then ds:saveSetting("copt_block_rendering_mode", 3) end
        ds:saveSetting("pagemap_use_page_labels", true); ds:saveSetting("pagemap_show_page_labels", false)
        ds:saveSetting("font_face", a.fonte or "Literata")
        ds:saveSetting("copt_font_size", a.tam or 23); local mg = a.marg or 40; ds:saveSetting("copt_h_page_margins", { mg, mg })
        if ds:hasNot("livros_visto") then ds:saveSetting("livros_visto", true); ds:saveSetting("copt_t_page_margin", 30); ds:saveSetting("copt_b_page_margin", 28); ds:saveSetting("copt_line_spacing", 110) end
    else
        ds:saveSetting("last_page", pos + 1)
        if b.kind == "imagens" and ds:hasNot("livros_visto") then ds:saveSetting("livros_visto", true); ds:saveSetting("zoom_mode", "page"); ds:saveSetting("kopt_zoom_mode_genus", 4); ds:saveSetting("kopt_zoom_mode_type", 2); ds:saveSetting("kopt_page_scroll", 0) end
    end
    ds:saveSetting("annotations", {}); ds:flush(); return arq
end
local function abreJa(id, pos)
    local d = D.livros[id]; local b = d.livro; if not pos then pos = V(b.done) and 0 or V(b.pos) or 0 end
    if S.rodando then S.parar = true end
    local ok, arq = pcall(prepara, id, pos); if not ok then logger.warn("Livros: abrir", arq); return E.diz("Não consegui abrir este livro. Tire-o do Kindle e baixe de novo.\n\n" .. tostring(arq)) end
    E.pedido = { id = id, pos = pos }; E.voltar = true
    require("apps/reader/readerui"):showReader(arq)
end
-- baixa e monta. depois() só é chamada se deu certo
function E.baixa(id, depois)
    local c = D.recs["c:" .. id]; if not c then return E.diz("Este livro ainda não terminou de chegar ao Drive. Sincronize de novo daqui a pouco.") end
    NetworkMgr:runWhenOnline(function()
        if S.rodando then S.parar = true end
        local b = D.livros[id].livro; local m = espera("Baixando “" .. b.title .. "”…"); local ult = 0
        local tmp = B.dir .. "/tmp/" .. id .. ".livros"
        local ok, e = pcall(function()
            G.baixaPara({ id = c.id, size = tostring(c.tam), sha256Checksum = c.sha }, tmp, function(l, t)
                local p = t and t > 0 and math.floor(l * 100 / t) or 0
                if t and t > 1.5e6 and p >= ult + 20 then ult = p; UIManager:close(m); m = espera("Baixando “" .. b.title .. "”…  " .. p .. "%") end
            end)
            UIManager:close(m); m = espera("Preparando “" .. b.title .. "” para a leitura…"); L.monta(id, tmp, c.rev)
        end)
        UIManager:close(m); os.remove(tmp); R.fecha(); C.esquece(id); collectgarbage()
        if not ok then
            if type(e) == "table" and e.k == "sumiu" then e = "O livro mudou no Drive. Sincronize e tente de novo." end
            logger.warn("Livros: baixar", tostring(e)); return E.diz(tostring(e))
        end
        depois()
    end)
end
function E.abre(id, pos)
    local d = D.livros[id]; if not d then return end
    if D.fisico(d.livro) then return E.fisico(id) end
    if not D.pronto(id) then return E.baixa(id, function() E.abre(id, pos) end) end
    -- com internet, confere antes se outro aparelho já leu mais adiante
    if G.ligado() and E.conectado() and D.recs["b:" .. id] and not S.rodando then
        local m = espera("Buscando o ponto da leitura…"); local antes = R.espera; R.espera = 6
        local ok, e = pcall(function() if S.mudou(id) then S.empurra(id) else S.puxa(id) end end); R.espera = antes; UIManager:close(m)
        if not ok then logger.info("Livros: sem o ponto mais novo", tostring(e)); R.fecha() end
        if not L.atual(id) then return E.baixa(id, function() abreJa(id, pos) end) end
    end
    abreJa(id, pos)
end
-- livro de papel: só anota a página
function E.fisico(id)
    local b = D.livros[id].livro; local dlg
    dlg = require("ui/widget/inputdialog"):new{ title = "Em que página você está?", input = V(b.started) and tostring((V(b.pos) or 0) + 1) or "", input_type = "number", buttons = { { { text = "Cancelar", id = "close", callback = function() UIManager:close(dlg) end }, { text = "Salvar", is_enter_default = true, callback = function()
        local n = tonumber(dlg:getInputText()); UIManager:close(dlg); if not n or n < 1 then return end
        if V(b.n) then n = math.min(n, b.n) end; local antes = V(b.pos) or 0
        if n - 1 > antes and V(b.started) then D.contaPaginas(id, antes + 2, n); D.salvaDias() end
        b.pos = n - 1; b.started = true; b.done = false; b.opened = B.agora(); D.salva(id); if E.aoMudar then E.aoMudar(true) end
    end } } } }
    UIManager:show(dlg); dlg:onShowKeyboard()
end

-- ---------- enquanto o livro está aberto ----------
local function dims() local doc = r.ui.document; return function(pg) local d = doc:getNativePageDimensions(pg); return d.w, d.h end end
local function posAgora()
    if r.mapa then return r.mapa:pos(r.ui.document:getXPointer()) end
    return r.ui:getCurrentPage() - 1
end
local function noFim() local ui = r.ui; return ui:getCurrentPage() >= ui.document:getPageCount() - (ui.rolling and ui.document:getVisiblePageCount() - 1 or 0) end
-- as mesmas contas de place() em js/reader.js
local function lugar()
    local b = D.livros[r.id].livro; local cur = posAgora(); if not cur then return end
    local fim = noFim(); local c = D.conta(b)
    if V(b.done) and not fim and cur > 0 then b.done = false end
    if not V(b.done) then if cur > 0 then b.started = true end b.pos = fim and math.max(cur, D.posDe(b, c)) or cur end
    b.opened = B.agora(); r.cur = cur
    local n = D.paginaDe(b, cur); if b.kind ~= "texto" then return n, n end
    local e; if fim then e = c + 1 else local x = r.ui.document:getPageXPointer(r.ui:getCurrentPage() + (r.ui.document:getVisiblePageCount() or 1)); local p = x and r.mapa:pos(x); e = p and D.paginaDe(b, p) or n + 1 end
    local s0 = D.posDe(b, n) >= cur - 2 and n or n + 1; if e - 1 >= s0 then return s0, e - 1 end return n, n
end
function E.guarda()
    if not r then return end
    local ok, e = pcall(function() L.doLeitor(r.id, r.mapa, r.ui.annotation.annotations, r.postas, not r.mapa and dims() or nil) end); if not ok then logger.warn("Livros: marcações", tostring(e)) end
    D.salva(r.id); D.salvaDias()
end
local function salvaLogo() if r and not r.vai then r.vai = true; UIManager:scheduleIn(4, function() if r then r.vai = nil; E.guarda() end end) end end

function E.virou()
    if not r or not r.pronto then return end
    local t = os.time(); if r.t then D.contaMinutos(math.min(t - r.t, 180) / 60) end r.t = t
    if r.primeira then r.primeira = nil; D.livros[r.id].livro.opened = B.agora(); return end
    local ok, a, z = pcall(lugar); if not ok then return logger.warn("Livros: lugar", tostring(a)) end
    if a then
        -- a página conta quando fica alguns segundos na tela
        if r.conta then UIManager:unschedule(r.conta) end; local id = r.id
        r.conta = function() if r and r.id == id then r.conta = nil; if D.contaPaginas(id, a, z) then local m = D.metas(); Notification:notify("Meta batida! Você leu " .. B.pl(D.lido(B.dia()), m.u == "pag" and "página" or "minuto", m.u == "pag" and "páginas" or "minutos") .. " hoje.") end end end
        UIManager:scheduleIn(2.6, r.conta)
    end
    r.viradas = (r.viradas or 0) + 1; if r.viradas % 15 == 0 then salvaLogo() end
end

-- o rodapé do KOReader conta as páginas de outro jeito; aqui ele mostra a mesma página do aplicativo
local function rodape(f)
    f.paintTo = function(_, bb, x)
        if not r then return end
        local ok, e = pcall(function()
            local b = D.livros[r.id].livro; local h = math.max(f:getHeight(), T.px(26)); local W, H = Screen:getWidth(), Screen:getHeight(); bb:paintRect(x or 0, H - h, W, h, T.BRANCO)
            local pos = posAgora() or 0; if r.primeira and r.cur then pos = r.cur end; local mg = r.mapa and Screen:scaleBySize(r.ui.document.configurable.h_page_margins[1]) or T.px(24)
            local p = T.novo(bb); local k = T.escala(); local y = H / k - 10; local c = D.conta(b); local n = D.paginaDe(b, pos); if noFim() then n = c end
            p:txt(mg / k, y, "Página " .. B.num(n) .. " de " .. B.num(c), "I4", 14, { cor = T.CINZA })
            local pc = noFim() and 100 or b.kind == "texto" and pos / math.max(1, b.len) * 100 or pos / math.max(1, c - 1) * 100; p:txt((W - mg) / k, y, math.floor(pc + .5) .. "%", "I4", 14, { al = "r", cor = T.CINZA })
        end); if not ok then logger.dbg("Livros: rodapé", e) end
    end
    UIManager:setDirty(r.ui.dialog, "ui")
end
function E.liga(ui)
    local id = L.idDe(ui.document.file); if not id or not D.livros[id] then return false end
    r = { id = id, ui = ui, mapa = D.livros[id].livro.kind == "texto" and L.mapa(id) or nil, postas = { ids = {}, fitas = {} }, primeira = true, cur = E.pedido and E.pedido.id == id and E.pedido.pos or nil, t = os.time() }
    local l = L.paraLeitor(id, r.mapa, not r.mapa and dims() or nil); local bons = {}
    for _, a in ipairs(l) do if not r.mapa or ui.document:isXPointerInDocument(a.page) and (not a.pos1 or ui.document:isXPointerInDocument(a.pos1)) then bons[#bons + 1] = a; if a.livros_id then r.postas.ids[a.livros_id] = true else r.postas.fitas[a.livros_fita] = true end end end
    ui.annotation.annotations = bons; pcall(ui.annotation.updateAnnotations, ui.annotation, true, true); if ui.view.resetHighlightBoxesCache then ui.view:resetHighlightBoxesCache() end
    local b = D.livros[id].livro; b.opened = B.agora(); if (V(b.pos) or 0) > 0 and not V(b.done) then b.started = true end

    -- fim do livro: a pergunta do aplicativo no lugar da do KOReader
    ui.status.onEndOfBook = function() E.fim(); return true end
    -- marcar
    local h = ui.highlight; local menu0 = h.onShowHighlightMenu
    h.onShowHighlightMenu = function(s, i) if i then return menu0(s, i) end if s.selected_text then E.marcar(s, nil, menu0) end end
    local dlg0 = h.showHighlightDialog; h.showHighlightDialog = function(s, i) E.marcar(s, i, function(s2) return dlg0(s2, i) end); return true end
    -- toque no meio: controles
    ui:registerTouchZones{ { id = "livros_controles", ges = "tap", screen_zone = { ratio_x = .3, ratio_y = .2, ratio_w = .4, ratio_h = .6 }, overrides = { "readerhighlight_tap", "tap_link", "tap_forward", "tap_backward" }, handler = function(g)
        if h.hold_pos or h.select_mode then return h:onTap(nil, g) end
        if h:onTap(nil, g) then return true end
        if ui.link and ui.link:onTap(nil, g) then return true end
        E.controles(); return true
    end } }
    r.pronto = true; if ui.view.footer then rodape(ui.view.footer) end return true
end
function E.fecha() if not r then return end if r.conta then UIManager:unschedule(r.conta) end if r.t then D.contaMinutos(math.min(os.time() - r.t, 180) / 60) end E.guarda(); r = nil; E.voltar = true end
function E.anotou() if r and r.pronto then UIManager:setDirty(nil, "ui"); salvaLogo() end end
function E.dormiu()
    if not r then return end
    E.guarda(); r.t = nil
    if G.ligado() and E.conectado() and B.aj("auto") ~= false then local a = R.espera; R.espera = 4; local id = r.id; local x = r; r = nil; local ok, e = pcall(S.empurra, id); r = x; R.espera = a; R.fecha(); if not ok then logger.info("Livros: fica para depois", tostring(e)) end end
end
function E.acordou() if r then r.t = os.time() end end
local function sai() local ui = r and r.ui; if not ui then return end local f = ui.document.file; ui:handleEvent(Event:new("CloseReaderMenu")); ui:onClose(); ui:showFileManager(f) end
E.sai = sai

function E.fim()
    local id = r.id; local b = D.livros[id].livro; local d
    local function pronto(n) UIManager:close(d); D.termina(b, n); r.terminou = true; local x = r; sai(); if x then D.salva(id) end E.diz("Livro lido! Ele entrou na conta do ano.", 3) end
    local function est(n) return { text = string.rep("★", n), callback = function() pronto(n) end } end
    d = ButtonDialog:new{ title = "Você terminou o livro?\nQue nota você dá para “" .. b.title .. "”?", title_align = "center", buttons = { { est(5) }, { est(4) }, { est(3) }, { est(2) }, { est(1) }, { { text = "Ainda não", callback = function() UIManager:close(d) end }, { text = "Lido, sem nota", callback = function() pronto() end } } } }
    UIManager:show(d)
end

-- ---------- janelas por cima da página ----------
local Faixa = T.Janela:extend{ covers_fullscreen = false }
function Faixa:init()
    T.Janela.init(self); self:pinta()
end
function Faixa:paintTo(bb) if self.suja ~= false then self:pinta() end for _, p in ipairs(self.partes) do bb:blitFrom(self.img, T.px(p[1]), T.px(p[2]), T.px(p[1]), T.px(p[2]), T.px(p[3]), T.px(p[4])) end end
function Faixa:onTap(_, g)
    for _, p in ipairs(self.partes) do if g.pos.x >= T.px(p[1]) and g.pos.x < T.px(p[1] + p[3]) and g.pos.y >= T.px(p[2]) and g.pos.y < T.px(p[2] + p[4]) then return T.Janela.onTap(self, _, g) end end
    self:tchau(); return true
end
function Faixa:onSwipe() self:tchau(); return true end
function Faixa:onVolta() self:tchau(); return true end
function Faixa:tchau() UIManager:close(self, "ui"); if self.aoFechar then self.aoFechar() end end
function Faixa:onCloseWidget() UIManager:setDirty(nil, "ui"); T.Janela.onCloseWidget(self) end
function Faixa:onShow() UIManager:setDirty(self, function() return "ui", self.dimen end); return true end

local FONTES = { { "Literata", "L4" }, { "Inter", "I4" }, { "Lora", "R4" }, { "Atkinson", "A4" } }
function E.controles()
    local ui, id = r.ui, r.id; local b = D.livros[id].livro; local pw = Device:hasFrontlight() and Device:getPowerDevice(); local texto = r.mapa ~= nil; local cfg = ui.document.configurable; local j
    local function ev(n, ...) ui:handleEvent(Event:new(n, ...)) end
    local function lembra(k, v) local a = B.aj("leitura") or B.objeto{}; a[k] = v; B.aj("leitura", a) end
    j = Faixa:new{ desenha = function(self, p)
        local H = T.altura(); local pos = r.cur or V(b.pos) or posAgora() or 0; local n, c = D.paginaDe(b, pos), D.conta(b); local linhas = (texto and 2 or 0) + (pw and 1 or 0); local alt = 72 + linhas * 54 + (texto and 70 or 12)
        self.partes = { { 0, 0, 600, 60 }, { 0, H - alt, 600, alt } }
        p:ret(0, 59, 600, 2); p:botIco("left", 8, 6, function() UIManager:close(j, "full"); sai() end)
        p:txt(58, 37, b.title, "I6", 17, { max = 290 })
        p:botIco("search", 358, 6, function() j:tchau(); ui.search:onShowFulltextSearchInput() end); p:botIco("menu", 406, 6, function() j:tchau(); ui.toc:onShowToc() end)
        p:botIco("mark", 454, 6, function() j:tchau(); ui.bookmark:onToggleBookmark(); salvaLogo() end); p:botIco("dots", 502 + 38, 6, function() j:tchau(); ev("ShowMenu") end)
        local y = H - alt; p:ret(0, y, 600, 2); y = y + 34
        local function vai(m) m = math.max(1, math.min(c, m)); local q = D.posDe(b, m); if texto then ev("GotoXPointer", r.mapa:ponto(q)) else ev("GotoPage", m) end r.cur = q; self:refaz() end
        p:botIco("left", 12, y - 24, function() vai(n - 1) end, 24); p:botIco("right", 448, y - 24, function() vai(n + 1) end, 24)
        local x0, w = 72, 366; p:caixa(x0, y - 3, w, 6, { r = 3, fundo = T.cor(0xBB) }); local xs = x0 + (n - 1) / math.max(1, c - 1) * w; p:caixa(x0, y - 3, math.max(6, xs - x0), 6, { r = 3, fundo = T.PRETO }); p:caixa(xs - 14, y - 14, 28, 28, { r = 14, fundo = T.PRETO })
        p:zona(x0 - 10, y - 24, w + 20, 48, function(g) vai(math.floor((g.pos.x / T.escala() - x0) / w * (c - 1) + 1.5)) end)
        p:txt(576, y + 6, B.num(n) .. " de " .. B.num(c), "I6", 15, { al = "r" }); y = y + 54
        local function linha(nome, v, lo, hi, passo, poe, mostra)
            local function por(x) x = math.max(lo, math.min(hi, x)); poe(x); UIManager:scheduleIn(.1, function() if self.img then self:refaz() end end) end
            p:txt(20, y + 6, nome, "I6", 16); p:botIco("minus", 134, y - 24, function() por(v - passo) end, 22); p:botIco("plus", 480, y - 24, function() por(v + passo) end, 22)
            p:barra(190, y - 6.5, 282, (v - lo) / (hi - lo) * 100); p:zona(186, y - 22, 290, 44, function(g) por(lo + math.floor((g.pos.x / T.escala() - 190) / 282 * (hi - lo) / passo + .5) * passo) end)
            p:txt(576, y + 6, mostra or tostring(v), "I6", 16, { al = "r" }); y = y + 54
        end
        if pw then linha("Luz", pw:frontlightIntensity(), pw.fl_min, pw.fl_max, 1, function(v) pw:setIntensity(v) end) end
        if texto then
            linha("Tamanho", cfg.font_size, 12, 44, 1, function(v) ev("SetFontSize", v); lembra("tam", v) end, (tostring(cfg.font_size):gsub("%.", ",")))
            local mg = cfg.h_page_margins[1]; linha("Margens", mg, 0, 100, 5, function(v) cfg.h_page_margins = { v, v }; ev("SetPageHorizMargins", { v, v }); lembra("marg", v) end)
            for i, f in ipairs(FONTES) do local on = ui.font.font_face == f[1]; local x = 20 + (i - 1) * 142.5; p:caixa(x, y - 18, 132, 46, { r = 12, traco = 2, fundo = on and T.PRETO or T.BRANCO }); p:txt(x + 66, y + 11, f[1], f[2], 18, { al = "c", cor = on and T.BRANCO or T.PRETO }); p:zona(x, y - 18, 132, 46, function() ev("SetFont", f[1]); lembra("fonte", f[1]); UIManager:scheduleIn(.1, function() if self.img then self:refaz() end end) end) end
        end
    end }
    UIManager:show(j)
end

local TOM = { amarelo = 0xE4, azul = 0xCF, rosa = 0xD8, verde = 0xC4, roxo = 0xB4, vermelho = 0xA8, laranja = 0xDC }
-- h: módulo de marcações do KOReader; i: marcação que já existe, ou nil para um trecho novo
function E.marcar(h, i, outros)
    local ui = h.ui; local item = i and ui.annotation.annotations[i]; local atual = item and (item.livros_cor and L.corTela(item.livros_cor) == item.color and item.livros_cor) or not item and (B.aj("cor") or "amarelo"); local j, feito
    local y0 = h.hold_pos and h.hold_pos.y; if item and h.getHighlightVisibleBoxes then local ok, bx = pcall(h.getHighlightVisibleBoxes, h, i); if ok and bx and bx[1] then y0 = bx[1].y end end
    local emCima = type(y0) == "number" and y0 > Screen:getHeight() * .52
    local function limpa() if not item then h:clear() end UIManager:setDirty(ui.dialog, "ui") end
    local function cria(c) -- marca o trecho novo e devolve o número dele
        local v = h.view.highlight; local a, b = v.saved_drawer, v.saved_color; v.saved_drawer, v.saved_color = "lighten", L.corTela(c); local n = h:saveHighlight(false); v.saved_drawer, v.saved_color = a, b
        if n then ui.annotation.annotations[n].livros_cor = c end return n
    end
    local function fecha() feito = true; UIManager:close(j) end
    local function cor(c)
        B.aj("cor", c); fecha()
        if item then item.color = L.corTela(c); item.livros_cor = c; ui:handleEvent(Event:new("AnnotationsModified", { item })) else cria(c) end
        limpa(); salvaLogo()
    end
    j = Faixa:new{ aoFechar = function() if not feito then limpa() end end, desenha = function(self, p)
        local h1 = 226; local y = emCima and 20 or T.altura() - 20 - h1; self.partes = { { 20, y, 560, h1 } }
        p:caixa(20, y, 560, h1, { r = 18, traco = 3, fundo = T.BRANCO })
        for k = 1, 8 do
            local x, Y, c = 38 + ((k - 1) % 4) * 132.5, y + 18 + math.floor((k - 1) / 4) * 58, D.CORES[k]
            if c then p:caixa(x, Y, 122, 48, { r = 10, traco = c == atual and 4 or 2, fundo = T.cor(TOM[c]) }); p:txt(x + 61, Y + 30, D.corNome(c), "I6", 15.5, { al = "c" }); p:zona(x, Y, 122, 48, function() cor(c) end)
            else p:caixa(x, Y, 122, 48, { r = 10, traco = 2 }); p:ico(item and "trash" or "x", x + 48, Y + 11, 26); p:zona(x, Y, 122, 48, function() fecha(); if item then h:deleteHighlight(i) end limpa(); salvaLogo() end) end
        end
        local Y = y + 146
        p:bot(38, Y, 104, 42, "Nota", function() fecha(); local n = i or cria(atual or "amarelo"); if not item then h:clear() end if n then h:editNote(n, not item) end end)
        p:bot(150, Y, 132, 42, "Dicionário", function() fecha(); if item then h.selected_text = require("util").tableDeepCopy(item) end h:lookupDict(i) end)
        p:bot(290, Y, 132, 42, "Wikipédia", function() fecha(); if item then h.selected_text = require("util").tableDeepCopy(item) end h:lookupWikipedia(); if not item then h:clear() end end)
        p:bot(430, Y, 132, 42, "Mais", function() fecha(); if outros then outros(h) end end)
        p:txt(300, y + 210, atual and D.corNome(atual) .. ": " .. D.sentido(atual) or "", "I4", 14, { al = "c", max = 520, cor = T.CINZA })
    end }
    UIManager:show(j)
end
return E
