--[[ Livros no Kindle: conversa pela internet.
     Uma só ligação por endereço fica aberta e é reaproveitada, o que poupa segundos em cada pedido no Kindle.
     O certificado do servidor é conferido, com o nome do endereço: sem isso ninguém envia nem recebe nada. ]]
local socket = require("socket")
local ssl = require("ssl")
local B = require("livros_base")

local R = { CA = "data/ca-bundle.crt", espera = 20 }
local vivas = {}

-- k: 'rede' sem ligação · 'certificado' · outros são postos por quem chama
local function erro(k, m) return setmetatable({ k = k, m = m or k }, { __tostring = function(e) return e.m end }) end
R.erro = erro

local function confere(sk, host)
    local c = sk:getpeercertificate(); if not c then return false end
    local ok, ext = pcall(function() return c:extensions() end)
    local nomes = ok and ext and ext["2.5.29.17"] and ext["2.5.29.17"].dNSName or {}
    for _, n in ipairs(nomes) do
        n = n:lower()
        if n == host or n:sub(1, 2) == "*." and host:match("^[^.]+(%..+)$") == n:sub(2) then return true end
    end
    return false
end

local function abre(host, porta)
    local s = socket.tcp(); s:settimeout(R.espera, "b"); s:settimeout(-1, "t")
    local ok, e = s:connect(host, porta); if not ok then s:close(); error(erro("rede", "Sem conexão com " .. host .. ": " .. tostring(e)), 0) end
    local w, e2 = ssl.wrap(s, { mode = "client", protocol = "any", options = { "all", "no_sslv2", "no_sslv3", "no_tlsv1", "no_tlsv1_1" }, verify = "peer", cafile = R.CA })
    if not w then s:close(); error(erro("certificado", tostring(e2)), 0) end
    w:sni(host); w:settimeout(R.espera)
    local h, e3 = w:dohandshake()
    if not h then
        w:close(); e3 = tostring(e3)
        if e3:match("certificate") then error(erro("certificado", "Não consegui confirmar o certificado de " .. host .. ". Confira a data e a hora do Kindle."), 0) end
        error(erro("rede", e3), 0)
    end
    if not confere(w, host) then w:close(); error(erro("certificado", "O certificado não é de " .. host .. "."), 0) end
    return w
end

local function envia(s, d) local i = 1; while i <= #d do local n, e, p = s:send(d, i); if not n then return nil, e end i = n + 1 end return true end

local function resposta(s, metodo, destino, passo)
    local l, e = s:receive("*l"); if not l then return nil, e end
    local cod = tonumber(l:match("^HTTP/%d%.%d (%d%d%d)")); if not cod then return nil, "resposta" end
    local h = {}
    while true do
        local x, e2 = s:receive("*l"); if not x then return nil, e2 end
        if x == "" then break end
        local k, v = x:match("^([^:]+):%s*(.-)%s*$"); if k then h[k:lower()] = v end
    end
    if cod == 100 then return resposta(s, metodo, destino, passo) end
    local bom = cod >= 200 and cod < 300
    local t, arq, lido, total = {}, bom and destino or nil, 0, tonumber(h["content-length"])
    local function poe(c) lido = lido + #c; if arq then if not arq:write(c) then error(erro("espaco", "O Kindle está sem espaço."), 0) end else t[#t + 1] = c end if passo then passo(lido, total) end end
    local solta = (h.connection or ""):lower() == "close"
    if metodo == "HEAD" or cod == 204 or cod == 304 then -- sem corpo
    elseif (h["transfer-encoding"] or ""):lower():match("chunked") then
        while true do
            local x, e2 = s:receive("*l"); if not x then return nil, e2, true end
            local n = tonumber(x:match("^%x+"), 16); if not n then return nil, "pedaço", true end
            if n == 0 then repeat x = s:receive("*l") until not x or x == ""; break end
            while n > 0 do local c, e3 = s:receive(math.min(n, 65536)); if not c then return nil, e3, true end poe(c); n = n - #c end
            s:receive("*l")
        end
    elseif total then
        local n = total; while n > 0 do local c, e2 = s:receive(math.min(n, 65536)); if not c then return nil, e2, true end poe(c); n = n - #c end
    else
        solta = true; while true do local c, e2, p = s:receive(65536); c = c or p; if c and #c > 0 then poe(c) end if e2 then break end end
    end
    return { cod = cod, h = h, corpo = table.concat(t), lido = lido, solta = solta }
end

--[[ R.pede{ metodo, url, cab, corpo, arquivo (já aberto, para guardar a resposta), passo } → { cod, h, corpo } ]]
function R.pede(o)
    local host, resto = o.url:match("^https://([^/]+)(.*)$"); if not host then error(erro("rede", "endereço"), 0) end
    local nu, porta = host:match("^(.-):(%d+)$"); nu, porta = nu or host, tonumber(porta or 443); if resto == "" then resto = "/" end
    local met, corpo = o.metodo or "GET", o.corpo
    local c = { met .. " " .. resto .. " HTTP/1.1", "Host: " .. host, "User-Agent: Livros-Kindle", "Accept-Encoding: identity", "Connection: keep-alive" }
    for k, v in pairs(o.cab or {}) do c[#c + 1] = k .. ": " .. v end
    if corpo or met == "POST" or met == "PATCH" then c[#c + 1] = "Content-Length: " .. #(corpo or "") end
    local msg = table.concat(c, "\r\n") .. "\r\n\r\n"
    local inicio = o.arquivo and o.arquivo:seek() or 0
    for vez = 1, 2 do
        local velha = vivas[host]; vivas[host] = nil
        local s = velha or abre(nu, porta)
        local ok, e = envia(s, msg); if ok and corpo then ok, e = envia(s, corpo) end
        local r; if ok then r, e = resposta(s, met, o.arquivo, o.passo) end
        if r then
            if r.solta then s:close() else vivas[host] = s end
            local d = r.h.date; if d then R.relogio(d) end
            return r
        end
        s:close()
        -- a ligação guardada pode ter vencido: abre outra, uma vez
        if not velha or vez == 2 then error(erro("rede", "A conexão caiu: " .. tostring(e)), 0) end
        if o.arquivo then o.arquivo:seek("set", inicio) end
    end
end
function R.fecha() for k, s in pairs(vivas) do pcall(s.close, s); vivas[k] = nil end end

local MES = { Jan = 1, Feb = 2, Mar = 3, Apr = 4, May = 5, Jun = 6, Jul = 7, Aug = 8, Sep = 9, Oct = 10, Nov = 11, Dec = 12 }
-- a hora certa vem na resposta do Google
function R.relogio(d)
    local D, M, Y, h, m, s = d:match("(%d+) (%a+) (%d+) (%d+):(%d+):(%d+)"); if not D or not MES[M] then return end
    Y, M, D = tonumber(Y), MES[M], tonumber(D); local a = math.floor((14 - M) / 12); local y, mm = Y + 4800 - a, M + 12 * a - 3
    local jd = D + math.floor((153 * mm + 2) / 5) + 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) - 32045
    local t = (jd - 2440588) * 86400 + h * 3600 + m * 60 + s
    local x = t - os.time(); B.desvio = math.abs(x) > 5 and x * 1000 or 0
end

function R.esc(s) return (tostring(s):gsub("[^%w%-%._~]", function(c) return string.format("%%%02X", c:byte()) end)) end
function R.qs(o) local t = {}; for k, v in pairs(o) do t[#t + 1] = R.esc(k) .. "=" .. R.esc(v) end table.sort(t); return table.concat(t, "&") end
return R
