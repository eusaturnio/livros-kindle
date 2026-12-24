--[[ Livros no Kindle: o painel que desce do alto da tela, com atalhos, brilho e notificações. ]]
local Device = require("device")
local Event = require("ui/event")
local NetworkMgr = require("ui/network/manager")
local UIManager = require("ui/uimanager")
local B = require("livros_base")
local T = require("livros_tela")

local N = { acao = {} } -- acao[k]: o que fazer ao tocar num aviso daquele tipo; preenchido pelas telas
local MAX = 20
local ICO = { novos = "book", lido = "mark", meta = "star", versao = "sync", drive = "nuvem", bateria = "power" }

local function lista() return B.aj("avisos") or B.lista{} end
local function grava(l) local o = B.lista{}; for i = 1, math.min(MAX, #l) do o[i] = l[i] end B.aj("avisos", o) end
function N.novos() local n = 0; for _, a in ipairs(lista()) do if not B.v(a.visto) then n = n + 1 end end return n end
-- um aviso com a mesma chave toma o lugar do anterior
function N.poe(k, chave, titulo, texto, id)
    local l, o = lista(), {}; for _, a in ipairs(l) do if a.c == chave and a.t == titulo and a.x == texto then return end end
    o[1] = B.objeto{ k = k, c = chave, t = titulo, x = texto or "", id = id, h = B.agora() }; for _, a in ipairs(l) do if a.c ~= chave then o[#o + 1] = a end end
    grava(o); if N.painel then N.painel:refaz() end
end
function N.tira(chave) local l, o = lista(), {}; for _, a in ipairs(l) do if a.c ~= chave then o[#o + 1] = a end end if #o ~= #l then grava(o); if N.painel then N.painel:refaz() end end end

local SEM = { "domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado" }
local MES = { "janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro" }
local function tenta(f, ...) local ok, v = pcall(f, ...); if ok then return v end end
-- o: { sincroniza, ajustes }: funções de quem abriu; o painel serve para as telas e para a leitura
function N.abre(o)
    if N.painel then return end
    local pg = 1; local pw = tenta(function() return Device:getPowerDevice() end); local luz = tenta(function() return Device:hasFrontlight() end) and pw; local morna = luz and tenta(function() return Device:hasNaturalLight() end)
    local vistos = {}; for i, a in ipairs(lista()) do vistos[i] = not B.v(a.visto) end
    local j; local function depois(s) UIManager:scheduleIn(s or .1, function() if N.painel == j and j.img then j:refaz() end end) end
    local function sai(f) return function() j:tchau(); if f then UIManager:nextTick(f) end end end
    j = T.Faixa:new{ aoFechar = o.fechou, desenha = function(self, p)
        local l = lista(); local por = 4; local n = math.max(1, math.ceil(#l / por)); pg = math.max(1, math.min(n, pg)); local mostra = math.min(por, #l - (pg - 1) * por)
        local alt = 212 + (luz and 48 or 0) + (morna and 48 or 0) + math.max(1, mostra) * 62 + (n > 1 and 40 or 8); p.mg = 24; self.partes = { { 0, 0, 600, alt } }
        local d = os.date("*t"); local w = p:txt(24, 45, os.date("%H:%M"), "I7", 30); p:txt(36 + w, 44, SEM[d.wday] .. ", " .. d.day .. " de " .. MES[d.month], "I4", 15.5, { max = 300 })
        local wifi = tenta(function() return NetworkMgr:isWifiOn() end); local con = wifi and tenta(function() return NetworkMgr:isConnected() end)
        local bat = pw and tenta(function() return pw:getCapacity() end); local carga = pw and tenta(function() return pw:isCharging() end); if bat then p:txt(576, 44, (carga and "Carregando " or "Bateria ") .. bat .. "%", "I6", 15, { al = "r" }) end
        local noite = G_reader_settings:isTrue("night_mode"); local y = 66
        local bs = {
            { "wifi", "Wi‑Fi", wifi, function() if wifi then NetworkMgr:toggleWifiOff(function() depois() end, true) else NetworkMgr:toggleWifiOn(function() depois() end, false, true) end depois(1.5) end },
            { "sync", o.sincronizando and o.sincronizando() and "Enviando" or "Sincronizar", false, function() o.sincroniza(function() depois(0) end); depois(.3) end },
            { "moon", "Modo escuro", noite, function() UIManager:broadcastEvent(Event:new("ToggleNightMode")); depois() end },
            { "tela", "Limpar tela", false, sai(function() UIManager:setDirty("all", "full") end) },
            { "power", "Dormir", false, sai(function() UIManager:suspend() end) },
            { "gear", "Ajustes", false, sai(o.ajustes) },
        }
        for i, b in ipairs(bs) do local x = 24 + (i - 1) * 92; p:caixa(x + 18, y, 56, 56, { r = 28, traco = 2, fundo = b[3] and T.PRETO or T.BRANCO }); p:ico(b[1], x + 34, y + 16, 24, b[3]); p:txt(x + 46, y + 76, b[2], "I5", 13.5, { al = "c", max = 90 }); p:zona(x, y - 4, 92, 88, b[4]) end
        y = y + 112
        if luz then p:regua(y, "Brilho", pw:frontlightIntensity(), pw.fl_min, pw.fl_max, 1, function(v) pw:setIntensity(v); depois() end); y = y + 48 end
        if morna then p:regua(y, "Tom quente", pw:toNativeWarmth(pw:frontlightWarmth()), pw.fl_warmth_min, pw.fl_warmth_max, 1, function(v) pw:setWarmth(pw:fromNativeWarmth(v)); depois() end); y = y + 48 end
        p:ret(24, y - 14, 552, 1, T.CLARO); p:txt(24, y + 18, "Notificações", "I7", 17); if #l > 0 then p:txt(576, y + 18, "Limpar", "I6", 15, { al = "r" }); p:zona(490, y - 10, 110, 44, function() grava{}; vistos = {}; self:refaz() end) end
        y = y + 30
        if #l == 0 then p:txt(300, y + 32, "Nada de novo por aqui", "I4", 15.5, { al = "c", cor = T.CINZA }) end
        for i = 1, mostra do local k = (pg - 1) * por + i; local a = l[k]; local Y = y + (i - 1) * 62; p:ret(24, Y, 552, 1, T.CLARO); p:ico(ICO[a.k] or "bell", 26, Y + 19, 24); if vistos[k] then p:caixa(10, Y + 27, 8, 8, { r = 4, fundo = T.PRETO }) end
            local wq = p:txt(576, Y + 27, B.quando(a.h), "I4", 13.5, { al = "r", cor = T.CINZA }); p:txt(66, Y + 27, a.t, "I6", 15.5, { max = 496 - wq }); p:txt(66, Y + 48, a.x, "I4", 14.5, { max = 510, cor = T.CINZA })
            p:zona(24, Y, 552, 62, function() N.tira(a.c); local f = N.acao[a.k]; if f then sai(function() f(a, o) end)() end end) end
        if n > 1 then local Y = y + mostra * 62; if pg > 1 then p:botIco("left", 212, Y - 6, function() pg = pg - 1; self:refaz() end, 20) end if pg < n then p:botIco("right", 340, Y - 6, function() pg = pg + 1; self:refaz() end, 20) end p:txt(300, Y + 24, pg .. " de " .. n, "I6", 14.5, { al = "c" }) end
        p:ret(0, alt - 2, 600, 2)
    end }
    function j:onSwipe(_, g) local n = math.ceil(#lista() / 4); if g.direction == "north" then self:tchau() elseif g.direction == "west" and pg < n then pg = pg + 1; self:refaz() elseif g.direction == "east" and pg > 1 then pg = pg - 1; self:refaz() end return true end
    local fecha0 = j.onCloseWidget; function j:onCloseWidget() N.painel = nil; fecha0(self) end
    N.painel = j; UIManager:show(j); local l = lista(); for _, a in ipairs(l) do a.visto = true end; if #l > 0 then grava(l) end
    return j
end
return N
