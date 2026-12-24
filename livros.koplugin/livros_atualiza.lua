--[[ Livros no Kindle: atualização pelo GitHub.
     Procura mudanças na pasta do plugin, no repositório. Baixa só os arquivos que mudaram, confere cada um pelo resumo que o GitHub informa,
     testa se todos abrem e só então troca a pasta inteira. A versão anterior fica guardada: se a nova não abrir, main.lua volta a ela. ]]
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local B = require("livros_base")
local R = require("livros_rede")
local T = require("livros_tela")

local A = { API = "https://api.github.com", RAW = "https://raw.githubusercontent.com", REPO = "eusaturnio/livros-kindle", RAMO = "main", PASTA = "livros.koplugin" }
function A.versao() local ok, v = pcall(dofile, T.PASTA .. "/versao.lua"); return ok and v or { v = "?" } end

local function pega(url) local r = R.pede{ url = url, cab = { Accept = "application/vnd.github+json" } }
    if r.cod == 403 or r.cod == 429 then error("O GitHub pediu para esperar um pouco. Tente mais tarde.", 0) end
    if r.cod ~= 200 then error("O GitHub não respondeu direito (" .. r.cod .. ").", 0) end return r.corpo end
local function gitSha(s) return B.sha1("blob " .. #s .. "\0" .. s) end
local function daqui(dir, pre, o) for n in lfs.dir(dir) do if n:sub(1, 1) ~= "." then local p = dir .. "/" .. n; if lfs.attributes(p, "mode") == "directory" then daqui(p, pre .. n .. "/", o) else o[pre .. n] = gitSha(B.le(p) or "") end end end return o end

-- devolve nil se está em dia, ou { commit, nota, arquivos, versao }
function A.procura(aMao)
    local c = B.dec(pega(A.API .. "/repos/" .. A.REPO .. "/commits/" .. A.RAMO)); local arv = B.dec(pega(A.API .. "/repos/" .. A.REPO .. "/git/trees/" .. c.commit.tree.sha .. "?recursive=1"))
    B.aj("procurou", B.agora())
    -- uma versão que já veio com defeito não é oferecida de novo
    local r = B.leJson(B.dir .. "/ruim.json"); if r and r.commit == c.sha and not aMao then return nil end
    if arv.truncated == true then error("O GitHub devolveu a lista incompleta.", 0) end
    local fs, pre, temMain = {}, A.PASTA .. "/", false
    for _, x in ipairs(arv.tree) do if x.type == "blob" and x.path:sub(1, #pre) == pre then local n = x.path:sub(#pre + 1); if not n:find("..", 1, true) and n:match("^[%w%._%-/]+$") then fs[n] = x.sha; if n == "main.lua" then temMain = true end end end end
    if not temMain then error("Não achei o plugin no GitHub.", 0) end
    local aqui, mudou = daqui(T.PASTA, "", {}), false
    for n, s in pairs(fs) do if aqui[n] ~= s then mudou = true end end for n in pairs(aqui) do if not fs[n] then mudou = true end end
    if not mudou then return nil end
    local nota = tostring(c.commit.message or ""):match("^[^\n]*") or ""
    local v; if fs["versao.lua"] and fs["versao.lua"] ~= aqui["versao.lua"] then v = pega(A.RAW .. "/" .. A.REPO .. "/" .. c.sha .. "/" .. pre .. "versao.lua"):match('v%s*=%s*"([^"]+)"') end
    return { commit = c.sha, nota = nota, arquivos = fs, versao = v }
end

function A.instala(n, passo)
    if lfs.symlinkattributes(T.PASTA, "mode") == "link" then error("Esta instalação é um atalho e precisa ser atualizada à mão.", 0) end
    local nova, velha = T.PASTA .. ".nova", T.PASTA .. ".velha"; B.apagaPasta(nova); B.pasta(nova)
    local tot, i = 0, 0; for _ in pairs(n.arquivos) do tot = tot + 1 end
    for nome, sha in pairs(n.arquivos) do
        i = i + 1; if passo then passo(i, tot) end
        local s = B.le(T.PASTA .. "/" .. nome)
        if not s or gitSha(s) ~= sha then
            local r = R.pede{ url = A.RAW .. "/" .. A.REPO .. "/" .. n.commit .. "/" .. A.PASTA .. "/" .. nome }
            if r.cod ~= 200 or gitSha(r.corpo) ~= sha then error("Um arquivo da atualização chegou com defeito. Nada foi trocado.", 0) end
            s = r.corpo
        end
        local sub = nome:match("^(.*)/[^/]+$"); if sub then B.pasta(nova .. "/" .. sub) end
        if nome:match("%.lua$") then local f, e = loadstring(s, nome); if not f then error("A atualização tem um erro e não foi instalada: " .. tostring(e), 0) end end
        B.grava(nova .. "/" .. nome, s)
    end
    R.fecha(); B.apagaPasta(velha); B.apagaPasta(T.PASTA .. ".ruim"); os.remove(B.dir .. "/troca-1")
    _G.livros_trocou = true -- quem aprova a versão nova é a próxima abertura, não esta
    B.gravaJson(B.dir .. "/troca.json", B.objeto{ de = A.versao().v, commit = n.commit })
    local ok, e = os.rename(T.PASTA, velha); if not ok then error("Não consegui trocar a pasta: " .. tostring(e), 0) end
    ok, e = os.rename(nova, T.PASTA); if not ok then os.rename(velha, T.PASTA); error("Não consegui trocar a pasta: " .. tostring(e), 0) end
    logger.info("Livros: atualizado para", n.commit)
end
return A
