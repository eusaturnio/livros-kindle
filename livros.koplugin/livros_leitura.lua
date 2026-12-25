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
local Letra = require("livros_letra")
local N = require("livros_avisos")
local R = require("livros_rede")
local S = require("livros_sinc")
local T = require("livros_tela")
local Screen = Device.screen
local V = B.v

local E = {}
local r -- o livro aberto agora: { id, ui, mapa, postas, … }
S.noLivro = function(id) return r ~= nil and r.id == id end
function E.lendo() return r ~= nil end
function E.aberto() return r and r.id end

function E.diz(t, s) UIManager:show(InfoMessage:new{ text = t, timeout = s }) end
local function espera(t) local m = InfoMessage:new{ text = t, dismissable = false }; UIManager:show(m); UIManager:forceRePaint(); return m end
function E.conectado() local ok, v = pcall(function() return NetworkMgr:isConnected() end); return ok and v end

-- ---------- abrir ----------
local function prepara(id, pos)
    local b, arq = D.livros[id].livro, L.caminho(id); local ds = DocSettings:open(arq)
    if b.kind == "texto" then
        local m = L.mapa(id); ds:saveSetting("last_xpointer", m:ponto(pos)); ds:delSetting("last_percent")
        -- livro novo para o KOReader: sem isto ele o trataria como um arquivo de versões antigas
        if ds:hasNot("cre_dom_version") then ds:saveSetting("cre_dom_version", require("document/credocument"):engineInit().getLatestDomVersion()) end
        if ds:hasNot("copt_block_rendering_mode") then ds:saveSetting("copt_block_rendering_mode", 3) end
        ds:saveSetting("pagemap_use_page_labels", true); ds:saveSetting("pagemap_show_page_labels", false)
        Letra.poe(ds); if ds:hasNot("livros_visto") then ds:saveSetting("livros_visto", true); ds:saveSetting("copt_t_page_margin", 30); ds:saveSetting("copt_b_page_margin", 28) end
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
    local t = os.time(); if r.t then D.contaMinutos(math.min(t - r.t, 180) / 60, r.id) end r.t = t
    if r.primeira then r.primeira = nil; D.livros[r.id].livro.opened = B.agora(); return end
    local ok, a, z = pcall(lugar); if not ok then return logger.warn("Livros: lugar", tostring(a)) end
    if a then
        -- a página conta quando fica alguns segundos na tela
        if r.conta then UIManager:unschedule(r.conta) end; local id = r.id
        r.conta = function() if r and r.id == id then r.conta = nil; if D.contaPaginas(id, a, z) then local m = D.metas(); local q = B.pl(D.lido(B.dia()), m.u == "pag" and "página" or "minuto", m.u == "pag" and "páginas" or "minutos"); Notification:notify("Meta batida! Você leu " .. q .. " hoje."); N.poe("meta", "meta", "Meta batida!", "Você leu " .. q .. " em " .. os.date("%d/%m") .. ".") end end end
        UIManager:scheduleIn(2.6, r.conta)
    end
    r.viradas = (r.viradas or 0) + 1; if r.viradas % 15 == 0 then salvaLogo() end
end

-- no lugar do rodapé do KOReader: o nome do livro e, à direita, a porcentagem ou as páginas; tocar troca
local function rodape(f)
    f.paintTo = function(_, bb, x)
        if not r then return end
        local ok, e = pcall(function()
            local b = D.livros[r.id].livro; local h = math.max(f:getHeight(), T.px(26)); local W, H = Screen:getWidth(), Screen:getHeight(); bb:paintRect(x or 0, H - h, W, h, T.BRANCO)
            local pos = posAgora() or 0; if r.primeira and r.cur then pos = r.cur end; local mg = r.mapa and Screen:scaleBySize(r.ui.document.configurable.h_page_margins[1]) or T.px(24); mg = math.max(mg, T.px(14))
            local p = T.novo(bb); local k = T.escala(); local y = H / k - 10; local c = D.conta(b); local s
            if B.aj("rodape") == "pag" then s = B.num(noFim() and D.total(b) or D.pag(b, pos)) .. " de " .. B.num(D.total(b))
            else s = math.floor((noFim() and 100 or b.kind == "texto" and pos / math.max(1, b.len) * 100 or pos / math.max(1, c - 1) * 100) + .5) .. "%" end
            local L = p:txt((W - mg) / k, y, s, "I5", 14, { al = "r", cor = T.CINZA }); p:txt(mg / k, y, b.title, "I4", 14, { cor = T.CINZA, max = math.max(60, (W - 2 * mg) / k - L - 18) })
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
    -- deslizar do alto para baixo: o painel do Livros no lugar do menu do KOReader, que continua no toque e nos três pontos
    -- vale o ponto em que o dedo começou: no alto, ou um pouco mais abaixo no meio, a mesma área do menu do KOReader
    local function puxou(g)
        if g.direction ~= "south" then return end local W, H = Screen:getWidth(), Screen:getHeight(); local mv = g.ges == "pan" and g.relative; local x, y = g.pos.x - (mv and mv.x or 0), g.pos.y - (mv and mv.y or 0)
        if y >= H * .125 and not (y < H * .2 and x >= W * .25 and x < W * .75) then return end
        E.painel(); ui:handleEvent(require("ui/event"):new("HandledAsSwipe")); return true
    end
    for _, q in ipairs{ "swipe", "pan" } do
        ui:registerTouchZones{ { id = "livros_painel_" .. q, ges = q, screen_zone = { ratio_x = 0, ratio_y = 0, ratio_w = 1, ratio_h = q == "pan" and .5 or .2 }, overrides = { "readermenu_ext_" .. q, "readermenu_" .. q, "rolling_" .. q, "paging_" .. q, "one_finger_swipe_left_edge_down", "one_finger_swipe_right_edge_down" }, handler = puxou } }
    end
    ui:registerTouchZones{ { id = "livros_rodape", ges = "tap", screen_zone = { ratio_x = .62, ratio_y = .935, ratio_w = .38, ratio_h = .065 }, overrides = { "readerfooter_tap", "readerconfigmenu_ext_tap", "readerconfigmenu_tap", "readerhighlight_tap", "tap_link", "tap_forward", "tap_backward" }, handler = function() B.aj("rodape", B.aj("rodape") == "pag" and "pct" or "pag"); UIManager:setDirty(ui.dialog, "ui"); return true end } }
    r.pronto = true; if ui.view.footer then rodape(ui.view.footer) end return true
end
function E.fecha() if not r then return end if r.conta then UIManager:unschedule(r.conta) end if r.t then D.contaMinutos(math.min(os.time() - r.t, 180) / 60, r.id) end E.guarda(); r = nil; E.voltar = true end
function E.anotou() if r and r.pronto then UIManager:setDirty(nil, "ui"); salvaLogo() end end
function E.dormiu()
    if not r then return end
    if r.t then D.contaMinutos(math.min(os.time() - r.t, 180) / 60, r.id) end E.guarda(); r.t = nil
    if G.ligado() and E.conectado() and B.aj("auto") ~= false then local a = R.espera; R.espera = 4; local id = r.id; local x = r; r = nil; local ok, e = pcall(S.empurra, id); r = x; R.espera = a; R.fecha(); if not ok then logger.info("Livros: fica para depois", tostring(e)) end end
end
function E.acordou() if r then r.t = os.time() end end
-- manda o livro aberto para o Drive agora
function E.envia(pronto)
    if not r then return end if not G.ligado() then return E.diz("Entre com o Google nos Ajustes do Livros para sincronizar.") end
    NetworkMgr:runWhenOnline(function()
        if not r then return end E.guarda(); local m = espera("Enviando o ponto da leitura…"); local x = r; r = nil; local ok, e = pcall(S.empurra, x.id); r = x; UIManager:close(m); R.fecha()
        if ok then N.tira("drive"); Notification:notify("Ponto da leitura e marcações enviados.") else E.diz(tostring(e)) end if pronto then pronto(ok) end
    end)
end
function E.painel() if N.painel or not r then return end N.abre{ sincroniza = E.envia, ajustes = function() if E.aoAjustes then E.aoAjustes() end end } end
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
local Faixa = T.Faixa
function E.controles()
    local ui, id = r.ui, r.id; local b = D.livros[id].livro; local pw = Device:hasFrontlight() and Device:getPowerDevice(); local texto = r.mapa ~= nil; local cfg = ui.document.configurable; local j
    local function ev(n, ...) ui:handleEvent(Event:new(n, ...)) end
    j = Faixa:new{ desenha = function(self, p)
        local H = T.altura(); local pos = r.cur or V(b.pos) or posAgora() or 0; local n, c = D.paginaDe(b, pos), D.conta(b); local alt = 72 + (pw and 54 or 0)
        self.partes = { { 0, 0, 600, 60 }, { 0, H - alt, 600, alt } }
        p:ret(0, 59, 600, 2); p:botIco("left", 8, 6, function() UIManager:close(j, "full"); sai() end)
        p:txt(58, 37, b.title, "I6", 17, { max = 290 })
        p:botIco("search", 358, 6, function() j:tchau(); ui.search:onShowFulltextSearchInput() end); p:botIco("menu", 406, 6, function() j:tchau(); ui.toc:onShowToc() end)
        p:botIco("mark", 454, 6, function() j:tchau(); ui.bookmark:onToggleBookmark(); salvaLogo() end); if texto then p:txt(518, 38, "Aa", "I6", 21, { al = "c" }); p:zona(498, 6, 42, 48, function() j:tchau(); Letra.abre(ui) end) end p:botIco("dots", 540, 6, function() j:tchau(); ev("ShowMenu") end)
        local y = H - alt; p:ret(0, y, 600, 2); y = y + 34
        local function vai(m) m = math.max(1, math.min(c, m)); local q = D.posDe(b, m); if texto then ev("GotoXPointer", r.mapa:ponto(q)) else ev("GotoPage", m) end r.cur = q; self:refaz() end
        p:botIco("left", 12, y - 24, function() vai(n - 1) end, 24); p:botIco("right", 448, y - 24, function() vai(n + 1) end, 24)
        local x0, w = 72, 366; p:caixa(x0, y - 3, w, 6, { r = 3, fundo = T.cor(0xBB) }); local xs = x0 + (n - 1) / math.max(1, c - 1) * w; p:caixa(x0, y - 3, math.max(6, xs - x0), 6, { r = 3, fundo = T.PRETO }); p:caixa(xs - 14, y - 14, 28, 28, { r = 14, fundo = T.PRETO })
        p:zona(x0 - 10, y - 24, w + 20, 48, function(g) vai(math.floor((g.pos.x / T.escala() - x0) / w * (c - 1) + 1.5)) end)
        p:txt(576, y + 6, B.num(D.pag(b, pos)) .. " de " .. B.num(D.total(b)), "I6", 15, { al = "r", max = 86 }); y = y + 54
        if pw then p:regua(y, "Brilho", pw:frontlightIntensity(), pw.fl_min, pw.fl_max, 1, function(v) pw:setIntensity(v); UIManager:scheduleIn(.1, function() if self.img then self:refaz() end end) end) end
    end }
    UIManager:show(j)
end

-- observações curtas que a pessoa já escreveu, das mais usadas para as menos
local function minhasObs(ui)
    local q, l = {}, {}; local function poe(s) s = V(s); if s and not s:find("\n") and B.u16(s) <= 24 then if not q[s] then q[s] = 0; l[#l + 1] = s end q[s] = q[s] + 1 end end
    for id, d in pairs(D.livros) do if not r or id ~= r.id then for _, m in ipairs(d.livro.marks or {}) do poe(m.nt) end end end for _, a in ipairs(ui.annotation.annotations) do poe(a.note) end
    table.sort(l, function(a, b) if q[a] ~= q[b] then return q[a] > q[b] end return a < b end); return l
end
-- h: módulo de marcações do KOReader; i: marcação que já existe, ou nil para um trecho novo.
-- Há um tipo só de marcação, cinza. No aplicativo, as novas são amarelas e as antigas continuam com a cor delas
function E.marcar(h, i, outros)
    local ui = h.ui; local item = i and ui.annotation.annotations[i]; local j, feito
    local y0 = h.hold_pos and h.hold_pos.y; if item and h.getHighlightVisibleBoxes then local ok, bx = pcall(h.getHighlightVisibleBoxes, h, i); if ok and bx and bx[1] then y0 = bx[1].y end end
    local emCima = type(y0) == "number" and y0 > Screen:getHeight() * .52
    local function limpa() if not item then h:clear() end UIManager:setDirty(ui.dialog, "ui") end
    local function cria() -- marca o trecho novo e devolve o número dele
        local v = h.view.highlight; local a, b = v.saved_drawer, v.saved_color; v.saved_drawer, v.saved_color = "lighten", L.corTela("amarelo"); local n = h:saveHighlight(false); v.saved_drawer, v.saved_color = a, b
        if n then ui.annotation.annotations[n].livros_cor = "amarelo" end return n
    end
    local function fecha() feito = true; UIManager:close(j) end
    local function poeObs(n, s)
        local a = ui.annotation.annotations[n]; if not a then return end local tinha = V(a.note) ~= nil; s = s and s:gsub("^%s+", ""):gsub("%s+$", ""); if s == "" then s = nil end; a.note = s
        pcall(h.writePdfAnnotation, h, "content", a, s or ""); local tem = s ~= nil; local e = { a }; if tem ~= tinha then e.nb_highlights_added, e.nb_notes_added = tem and -1 or 1, tem and 1 or -1 end
        ui:handleEvent(Event:new("AnnotationsModified", e)); limpa(); salvaLogo()
    end
    local function escreve()
        fecha(); local n = i or cria(); if not item then h:clear() end if not n then return limpa() end
        local a = ui.annotation.annotations[n]; local d; d = require("ui/widget/inputdialog"):new{ title = "Observação", input = V(a.note) or "", input_hint = "Escreva o que quiser", allow_newline = true, buttons = { {
            { text = "Cancelar", id = "close", callback = function() UIManager:close(d, "flashui"); if not item then for k, x in ipairs(ui.annotation.annotations) do if x == a then h:deleteHighlight(k) end end end limpa(); salvaLogo() end },
            { text = "Salvar", is_enter_default = false, callback = function() local s = d:getInputText(); UIManager:close(d, "flashui"); for k, x in ipairs(ui.annotation.annotations) do if x == a then poeObs(k, s) end end end } } } }
        UIManager:show(d); d:onShowKeyboard()
    end
    local obs = minhasObs(ui); local atual = item and V(item.note)
    j = Faixa:new{ aoFechar = function() if not feito then limpa() end end, desenha = function(self, p)
        local cs, x = {}, 38; for _, s in ipairs(obs) do local w = p:largura(s, "I6", 15) + 28; if x + w <= 562 then cs[#cs + 1] = { s, x }; x = x + w + 8 end end
        local tem = #cs > 0; local h1 = 126 + (tem and 88 or 0) + (atual and 30 or 0); local y = emCima and 20 or T.altura() - 20 - h1; self.partes = { { 20, y, 560, h1 } }
        p:caixa(20, y, 560, h1, { r = 18, traco = 3, fundo = T.BRANCO })
        if atual then p:txt(38, y + 34, atual:gsub("%s+", " "), "I6", 15.5, { max = 524 }); y = y + 30 end
        p:bot(38, y + 20, 256, 46, item and "Tirar marcação" or "Marcar", function() fecha(); if item then h:deleteHighlight(i) else cria() end limpa(); salvaLogo() end, { cheio = not item, t = 17 })
        p:bot(306, y + 20, 256, 46, atual and "Mudar observação" or "Observação", escreve, { t = 17 }); y = y + 66
        if tem then p:txt(38, y + 32, "Suas observações", "I4", 14, { cor = T.CINZA }); for _, c in ipairs(cs) do p:chip(c[2], y + 42, c[1], c[1] == atual, function() fecha(); local n = i or cria(); local curta; for _, o in ipairs(obs) do if o == atual then curta = true end end -- um texto longo não se perde: a escolhida entra na linha de baixo
                if n then poeObs(n, c[1] == atual and "" or atual and not curta and atual .. "\n" .. c[1] or c[1]) else limpa() end end) end y = y + 88 end
        p:ret(38, y + 12, 524, 1, T.CLARO)
        for k, o in ipairs{ { "Dicionário", function() fecha(); if item then h.selected_text = require("util").tableDeepCopy(item) end h:lookupDict(i) end }, { "Wikipédia", function() fecha(); if item then h.selected_text = require("util").tableDeepCopy(item) end h:lookupWikipedia(); if not item then h:clear() end end }, { "Mais opções", function() fecha(); if outros then outros(h) end end } } do
            p:txt(125 + (k - 1) * 175, y + 43, o[1], "I6", 15.5, { al = "c" }); p:zona(38 + (k - 1) * 175, y + 14, 174, 44, o[2]) end
    end }
    UIManager:show(j)
end
return E
