--[[ Livros no Kindle: porta de entrada.
     Este arquivo é pequeno de propósito. Se uma atualização vier com defeito, ele devolve a versão anterior e reinicia:
     na hora, se ela não abrir; na vez seguinte, se o KOReader cair logo depois da troca. ]]
local logger = require("logger")
local aqui = debug.getinfo(1, "S").source:match("^@(.*)/[^/]+$")
local dados = require("datastorage"):getFullDataDir() .. "/livros"
local marca, vez = dados .. "/troca.json", dados .. "/troca-1"
local function existe(p) local f = io.open(p, "rb"); if f then f:close(); return true end end

local function volta(porque)
    logger.err("Livros:", porque)
    if not existe(aqui .. ".velha/main.lua") then os.remove(marca); return false end
    os.rename(marca, dados .. "/ruim.json"); os.remove(vez)
    os.rename(aqui, aqui .. ".ruim"); os.rename(aqui .. ".velha", aqui)
    logger.warn("Livros: a versão anterior voltou")
    local UIManager = require("ui/uimanager"); UIManager:scheduleIn(1, function() UIManager:restartKOReader() end)
    return true
end

local trocou = existe(marca)
if trocou and existe(vez) and volta("a versão nova não ficou de pé") then return { disabled = true } end
if trocou then local f = io.open(vez, "w"); if f then f:write("1"); f:close() end end
local ok, App = pcall(require, "livros_app")
if ok then return App end
if trocou then volta("não abriu: " .. tostring(App)) else logger.err("Livros: não abriu:", App) end
return { disabled = true }
