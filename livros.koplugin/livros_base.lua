--[[ Livros no Kindle: o que todas as partes usam.
     Pastas, JSON, horas e textos. Os dados ficam em koreader/livros, fora do plugin, para uma atualização nunca tocar neles. ]]
local DataStorage = require("datastorage")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local rj = require("rapidjson")

local B = { dir = DataStorage:getFullDataDir() .. "/livros" }

-- ---------- pastas e arquivos ----------
function B.pasta(p)
    if lfs.attributes(p, "mode") == "directory" then return p end
    local pai = p:match("^(.*)/[^/]+$")
    if pai and pai ~= "" and lfs.attributes(pai, "mode") ~= "directory" then B.pasta(pai) end
    lfs.mkdir(p)
    return p
end
for _, n in ipairs{ "", "/dados", "/bases", "/textos", "/capas", "/leitura", "/tmp" } do B.pasta(B.dir .. n) end

function B.existe(p) return lfs.attributes(p, "mode") == "file" end
function B.tamanho(p) return lfs.attributes(p, "size") or 0 end
function B.le(p)
    local f = io.open(p, "rb"); if not f then return nil end
    local s = f:read("*a"); f:close(); return s
end
-- grava ao lado e só então troca: uma queda de energia nunca deixa o arquivo pela metade
function B.grava(p, s)
    local t = p .. ".novo"
    local f, e = io.open(t, "wb"); if not f then error("Não consegui gravar neste Kindle: " .. tostring(e), 0) end
    local ok = f:write(s) and f:flush()
    pcall(function() require("ffi/util").fsyncOpenedFile(f) end)
    f:close()
    if not ok then os.remove(t); error("O Kindle está sem espaço.", 0) end
    local r, e2 = os.rename(t, p); if not r then error("Não consegui gravar neste Kindle: " .. tostring(e2), 0) end
end
function B.apagaPasta(p)
    if lfs.symlinkattributes(p, "mode") == "link" then os.remove(p); return end -- um atalho sai sozinho; o que ele aponta fica
    if lfs.attributes(p, "mode") ~= "directory" then return end
    for n in lfs.dir(p) do
        if n ~= "." and n ~= ".." then
            local q = p .. "/" .. n
            if lfs.symlinkattributes(q, "mode") == "directory" then B.apagaPasta(q) else os.remove(q) end
        end
    end
    lfs.rmdir(p)
end

-- ---------- JSON: listas vazias, objetos vazios e null voltam iguais ao que o aplicativo gravou ----------
B.nulo = rj.null
B.OBJ, B.ARR = getmetatable(rj.object({})), getmetatable(rj.array({}))
function B.dec(s) local v, e = rj.decode(s); if v == nil then error("json: " .. tostring(e), 0) end return v end
function B.enc(v) return (rj.encode(v)) end
function B.canon(v) if v == nil then return "" end return (rj.encode(v, { sort_keys = true })) end
function B.igual(a, b) return a == b or B.canon(a) == B.canon(b) end
function B.copia(v) if type(v) ~= "table" then return v end return B.dec(B.enc(v)) end
function B.lista(t) return setmetatable(t or {}, B.ARR) end
function B.objeto(t) return setmetatable(t or {}, B.OBJ) end
function B.ehLista(v)
    if type(v) ~= "table" then return false end
    local m = getmetatable(v); if m == B.ARR then return true elseif m == B.OBJ then return false end
    return #v > 0
end
function B.ehObj(v) return type(v) == "table" and not B.ehLista(v) end
function B.leJson(p) local s = B.le(p); if not s then return nil end local ok, v = pcall(B.dec, s); if ok then return v end logger.warn("Livros: arquivo ilegível", p) end
function B.gravaJson(p, v) B.grava(p, B.enc(v)) end
-- valor do JSON como o JavaScript o trataria num teste: null, 0, "" e false valem "nada"
function B.v(x) if x == nil or x == B.nulo or x == false or x == 0 or x == "" then return nil end return x end

-- ---------- ajustes deste Kindle ----------
local ajustes
function B.aj(k, v)
    if not ajustes then ajustes = B.leJson(B.dir .. "/ajustes.json") or B.objeto{} end
    if v == nil then local r = ajustes[k]; if r == B.nulo then return nil end return r end
    if v == B.nulo then ajustes[k] = nil else ajustes[k] = v end
    B.gravaJson(B.dir .. "/ajustes.json", ajustes)
end

-- ---------- hora: corrigida pela do Google, porque a do Kindle pode estar errada ----------
B.desvio = 0
function B.agora() return math.floor(require("ffi/util").getTimestamp and require("ffi/util").getTimestamp() * 1000 or os.time() * 1000) + B.desvio end
function B.dia(t) return os.date("%Y-%m-%d", t and math.floor(t / 1000) or os.time()) end
local A36 = "0123456789abcdefghijklmnopqrstuvwxyz"
function B.uid()
    local n, s = B.agora(), ""
    while n > 0 do local r = n % 36; s = A36:sub(r + 1, r + 1) .. s; n = (n - r) / 36 end
    for _ = 1, 7 do local r = math.random(36); s = s .. A36:sub(r, r) end
    return s
end
math.randomseed(os.time() + math.floor((os.clock() * 1e6) % 1e6))

-- ---------- textos ----------
function B.num(n) local s = tostring(math.floor(n)); while true do local k; s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1.%2"); if k == 0 then return s end end end
function B.dec1(n) return (string.format("%.1f", n):gsub("%.", ",")) end
function B.notaTxt(n) return n % 1 ~= 0 and B.dec1(n) or tostring(math.floor(n)) end
function B.pl(n, a, b) return B.num(n) .. " " .. (n == 1 and a or b) end
function B.tam(b)
    if b < 1e6 then return math.max(1, math.floor(b / 1e3 + .5)) .. " KB" end
    return B.dec1(b / 1e6) .. " MB"
end
function B.quando(t)
    if not t then return "ainda não" end
    local m = math.floor((B.agora() - t) / 6e4 + .5)
    if m < 1 then return "agora" elseif m < 60 then return "há " .. m .. " min" end
    if B.dia(t) == B.dia() then return "hoje, " .. os.date("%H:%M", math.floor(t / 1000)) end
    return os.date("%d/%m, %H:%M", math.floor(t / 1000))
end
function B.nome(s)
    s = tostring(s or ""):gsub('[\\/:*?"<>|%c]+', " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if #s > 110 then s = s:sub(1, 110):gsub("[\192-\255][\128-\191]*$", "") end
    return s == "" and "Sem título" or s
end

-- letras sem acento e minúsculas, uma para uma, para a busca
local SEM = {}
for base, l in pairs{ a = "àáâãäåāăąÀÁÂÃÄÅĀĂĄ", c = "çćĉčÇĆĈČ", e = "èéêëēĕęěÈÉÊËĒĔĘĚ", i = "ìíîïĩīĭįÌÍÎÏĨĪĬĮ", n = "ñńňÑŃŇ", o = "òóôõöøōŏőÒÓÔÕÖØŌŎŐ", u = "ùúûüũūŭůűÙÚÛÜŨŪŬŮŰ", y = "ýÿÝŸ", s = "śšŚŠ", z = "źżžŹŻŽ" } do
    for ch in l:gmatch("[\192-\255][\128-\191]*") do SEM[ch] = base end
end
function B.dobra(s) return (tostring(s or ""):gsub("[\195-\197][\128-\191]", SEM):lower()) end

-- o aplicativo conta letras como o JavaScript: as raras, fora do plano básico (emojis), valem duas
function B.u16(s) local n = 0; for i = 1, #s do local c = s:byte(i); if c < 128 or c >= 192 then n = n + (c >= 240 and 2 or 1) end end return n end
function B.letras(s) local n = 0; for i = 1, #s do local c = s:byte(i); if c < 128 or c >= 192 then n = n + 1 end end return n end
-- pedaço de texto entre as posições a (inclusive) e z (exclusive), na contagem do aplicativo
function B.pedaco(s, a, z)
    local n, i, ini, fim, L = 0, 1, nil, nil, #s
    while i <= L do
        if not ini and n >= a then ini = i end
        if n >= z then fim = i - 1; break end
        local c = s:byte(i)
        if c < 128 then i = i + 1; n = n + 1 elseif c >= 240 then i = i + 4; n = n + 2 elseif c >= 224 then i = i + 3; n = n + 1 else i = i + 2; n = n + 1 end
    end
    if not ini then return "" end
    return s:sub(ini, fim or L)
end

function B.sha256(s) return require("ffi/sha2").sha256(s) end
function B.sha1(s) return require("ffi/sha2").sha1(s) end
-- resumo de um arquivo grande, lido aos pedaços
function B.shaArquivo(p, passo)
    local f = io.open(p, "rb"); if not f then return nil end
    local h, n = require("ffi/sha2").sha256(), 0
    while true do local c = f:read(262144); if not c then break end h(c); n = n + 1; if passo and n % 8 == 0 then passo() end end
    f:close(); return h()
end
return B
