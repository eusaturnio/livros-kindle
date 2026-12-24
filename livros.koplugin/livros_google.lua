--[[ Livros no Kindle: entrada com o Google e Google Drive.
     O Kindle mostra um código, a pessoa confirma no celular, e o acesso fica guardado aqui e se renova sozinho.
     O escopo é o mesmo do aplicativo, drive.file: só alcança arquivos criados pelo Livros e pelo Folha. ]]
local lfs = require("libs/libkoreader-lfs")
local socket = require("socket")
local B = require("livros_base")
local R = require("livros_rede")

local G = {
    OAUTH = "https://oauth2.googleapis.com", API = "https://www.googleapis.com/drive/v3", UP = "https://www.googleapis.com/upload/drive/v3",
    ESCOPO = "https://www.googleapis.com/auth/drive.file",
}
local ARQ = B.dir .. "/acesso.json"
local acesso
local erro = R.erro

-- ---------- credencial: o arquivo client_secret….json baixado do Google, posto na pasta koreader/livros ----------
function G.credencial()
    if G._cred then return G._cred end
    for n in lfs.dir(B.dir) do
        if n:match("^client_secret.*%.json$") or n == "google.json" then
            local j = B.leJson(B.dir .. "/" .. n); local c = j and (j.installed or j.web or j)
            if c and type(c.client_id) == "string" and type(c.client_secret) == "string" then G._cred = { id = c.client_id, seg = c.client_secret }; return G._cred end
        end
    end
end
local function le() if not acesso then acesso = B.leJson(ARQ) or B.objeto{} end return acesso end
local function guarda() B.gravaJson(ARQ, acesso) end
function G.ligado() return le().renova ~= nil end
function G.conta() return le().email end
function G.contaId() return le().conta end
function G.poeConta(id, email) le().conta = id; acesso.email = email; guarda() end
function G.sai()
    local r = le().renova; acesso = B.objeto{}; os.remove(ARQ)
    if r then pcall(R.pede, { metodo = "POST", url = G.OAUTH .. "/revoke", cab = { ["Content-Type"] = "application/x-www-form-urlencoded" }, corpo = R.qs{ token = r } }) end
end

local function form(caminho, dados)
    local r = R.pede{ metodo = "POST", url = G.OAUTH .. caminho, cab = { ["Content-Type"] = "application/x-www-form-urlencoded" }, corpo = R.qs(dados) }
    local ok, j = pcall(B.dec, r.corpo); return r.cod, ok and j or {}
end
-- pede o código que aparece na tela
function G.comeca()
    local c = G.credencial(); if not c then error(erro("credencial"), 0) end
    local cod, j = form("/device/code", { client_id = c.id, scope = G.ESCOPO })
    if cod ~= 200 or not j.device_code then
        local porque = j.error == "invalid_client" and "A credencial do Google não foi aceita. Ela precisa ser do tipo “TVs e dispositivos de entrada limitada”." or "O Google não respondeu direito (" .. tostring(j.error or cod) .. ")."
        error(erro("negado", porque), 0)
    end
    return { chave = j.device_code, codigo = j.user_code, url = j.verification_url or j.verification_uri or "https://www.google.com/device", passo = tonumber(j.interval) or 5, fim = os.time() + (tonumber(j.expires_in) or 1800) }
end
-- 'espera', 'devagar' ou 'ok'; os outros casos são erro
function G.confere(p)
    local c = G.credencial()
    local cod, j = form("/token", { client_id = c.id, client_secret = c.seg, device_code = p.chave, grant_type = "urn:ietf:params:oauth:grant-type:device_code" })
    if cod == 200 and j.access_token then
        if not (" " .. (j.scope or G.ESCOPO) .. " "):find(" " .. G.ESCOPO .. " ", 1, true) then error(erro("negado", "O Google não liberou o Drive. Na tela dele, deixe a opção do Drive marcada."), 0) end
        le(); acesso.t = j.access_token; acesso.renova = j.refresh_token; acesso.exp = os.time() + (tonumber(j.expires_in) or 3600); guarda(); return "ok"
    end
    if j.error == "authorization_pending" then return "espera" elseif j.error == "slow_down" then return "devagar" end
    if j.error == "access_denied" then error(erro("negado", "Você não autorizou o acesso."), 0) end
    if j.error == "expired_token" then error(erro("venceu", "O código venceu. Peça outro."), 0) end
    error(erro("negado", "O Google recusou a conexão (" .. tostring(j.error or cod) .. ")."), 0)
end
local function token(novo)
    le(); if not acesso.renova then error(erro("auth", "Falta entrar no Google."), 0) end
    if acesso.t and not novo and (acesso.exp or 0) - os.time() > 60 then return acesso.t end
    local c = G.credencial(); if not c then error(erro("credencial"), 0) end
    local cod, j = form("/token", { client_id = c.id, client_secret = c.seg, refresh_token = acesso.renova, grant_type = "refresh_token" })
    if cod == 200 and j.access_token then acesso.t = j.access_token; acesso.exp = os.time() + (tonumber(j.expires_in) or 3600); guarda(); return acesso.t end
    if j.error == "invalid_grant" then acesso.renova = nil; acesso.t = nil; guarda(); error(erro("auth", "O acesso ao Google venceu. Entre de novo."), 0) end
    error(erro("servidor", "O Google não renovou o acesso (" .. tostring(j.error or cod) .. ")."), 0)
end

-- ---------- Drive ----------
local CAMPOS = "id,name,mimeType,parents,trashed,explicitlyTrashed,appProperties,headRevisionId,sha256Checksum,size,createdTime,modifiedTime"
G.PASTA = "application/vnd.google-apps.folder"
G.dorme = function(s) socket.sleep(s) end
local function pede(met, url, o)
    o = o or {}; local renovado
    for n = 0, 5 do
        local cab = { Authorization = "Bearer " .. token(renovado == 1) }; if renovado == 1 then renovado = 2 end
        for k, v in pairs(o.cab or {}) do cab[k] = v end
        local r = R.pede{ metodo = met, url = url, cab = cab, corpo = o.corpo, arquivo = o.arquivo, passo = o.passo }
        if r.cod >= 200 and r.cod < 300 then return r end
        local ok, j = pcall(B.dec, r.corpo); local e = ok and type(j) == "table" and type(j.error) == "table" and j.error or {}
        local porque = tostring(e.errors and e.errors[1] and e.errors[1].reason or e.status or "")
        if r.cod == 401 then if renovado then error(erro("auth", "Entre de novo no Google."), 0) end renovado = 1
        elseif r.cod == 429 or r.cod >= 500 or porque:match("ateLimit") or porque == "RESOURCE_EXHAUSTED" then
            if n >= 4 then error(erro("servidor", "O Google Drive está ocupado."), 0) end
            G.dorme(math.min(8, .5 * 2 ^ n) + math.random() * .4)
        elseif r.cod == 404 then error(erro("sumiu"), 0)
        elseif porque:match("torageQuota") then error(erro("cheio", "O Google Drive está sem espaço."), 0)
        else error(erro("negado", "O Google Drive recusou o pedido (" .. (porque ~= "" and porque or r.cod) .. ")."), 0) end
    end
    error(erro("servidor", "O Google Drive não respondeu."), 0)
end
local function json(...) local ok, j = pcall(B.dec, pede(...).corpo); if not ok then error(erro("rede", "A resposta chegou pela metade."), 0) end return j end

function G.sobre() return json("GET", G.API .. "/about?" .. R.qs{ fields = "user(displayName,emailAddress,permissionId)" }) end
function G.ficha(id) return json("GET", G.API .. "/files/" .. id .. "?" .. R.qs{ fields = CAMPOS }) end
function G.lista(q)
    local o, pagina = {}, nil
    repeat
        local p = { q = q, pageSize = 1000, spaces = "drive", fields = "nextPageToken,incompleteSearch,files(" .. CAMPOS .. ")" }; if pagina then p.pageToken = pagina end
        local j = json("GET", G.API .. "/files?" .. R.qs(p))
        if j.incompleteSearch == true then error(erro("servidor", "O Google devolveu a lista incompleta."), 0) end
        for _, f in ipairs(j.files or {}) do o[#o + 1] = f end
        pagina = B.v(j.nextPageToken)
    until not pagina
    return o
end
function G.baixa(id, sha)
    local r = pede("GET", G.API .. "/files/" .. id .. "?alt=media")
    if B.v(sha) and B.sha256(r.corpo) ~= sha then error(erro("integridade", "Um arquivo chegou incompleto do Drive."), 0) end
    return r.corpo
end
function G.parte(id, a, z) return pede("GET", G.API .. "/files/" .. id .. "?alt=media", { cab = { Range = "bytes=" .. a .. "-" .. z } }).corpo end
function G.baixaPara(f, destino, passo)
    local t = destino .. ".baixando"; local h = io.open(t, "wb"); if not h then error(erro("espaco", "Não consegui gravar neste Kindle."), 0) end
    local ok, e = pcall(pede, "GET", G.API .. "/files/" .. f.id .. "?alt=media", { arquivo = h, passo = passo })
    local fechou = h:close()
    if ok and not fechou then ok, e = false, erro("espaco", "O Kindle está sem espaço.") end
    if ok and tonumber(f.size) and B.tamanho(t) ~= tonumber(f.size) then ok, e = false, erro("integridade", "O livro chegou incompleto. Tente de novo.") end
    if ok and B.v(f.sha256Checksum) and tonumber(f.size) and tonumber(f.size) < 60e6 and B.shaArquivo(t) ~= f.sha256Checksum then ok, e = false, erro("integridade", "O livro chegou com defeito. Tente de novo.") end
    if not ok then os.remove(t); error(e, 0) end
    os.rename(t, destino)
end
function G.troca(id, corpo)
    local f = json("PATCH", G.UP .. "/files/" .. id .. "?" .. R.qs{ uploadType = "media", fields = CAMPOS }, { cab = { ["Content-Type"] = "application/json" }, corpo = corpo })
    if B.v(f.sha256Checksum) and f.sha256Checksum ~= B.sha256(corpo) then error(erro("integridade", "O Drive recebeu um arquivo incompleto."), 0) end
    return f
end
return G
