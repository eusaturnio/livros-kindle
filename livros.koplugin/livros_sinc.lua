--[[ Livros no Kindle: uma rodada de sincronização.
     O Kindle lê os mesmos arquivos do aplicativo e só altera dois tipos que já existem: "Dados/Título.json" e "Dados/biblioteca.json".
     Ele nunca cria, apaga nem renomeia nada no Drive; quem adiciona e exclui livros é o aplicativo.
     Antes de gravar, confirma que ninguém mexeu no arquivo desde a última leitura; se mexeram, junta e tenta de novo. ]]
local logger = require("logger")
local B = require("livros_base")
local D = require("livros_dados")
local G = require("livros_google")
local J = require("livros_junta")
local R = require("livros_rede")
local Z = require("livros_zip")

local S = { st = "local", passo = "" }
local V, erro = B.v, R.erro
local MEU = "appProperties has { key='app' and value='livros' }"

-- numa rotina, devolve a vez à tela entre um pedido e outro; aqui também se atende a um pedido de parada
local function vez(t) S.passo = t or S.passo; if S.parar then error(erro("parou"), 0) end if S.emRotina then coroutine.yield() ; if S.parar then error(erro("parou"), 0) end end end

local function leArq(f)
    local ok, o = pcall(B.dec, G.baixa(f.id, f.sha256Checksum))
    if not ok or type(o) ~= "table" or not tostring(o.formato):match("^livros%-") or type(o.conteudo) ~= "table" then error(erro("ilegivel", "Um arquivo do Drive não pôde ser lido. Os outros livros foram salvos."), 0) end
    if (tonumber(o.versao) or 1) > 1 then error(erro("versao", "O Drive foi gravado por uma versão mais nova do Livros. Atualize o Livros do Kindle."), 0) end
    return o.conteudo
end
local function embala(formato, c) return B.enc(B.objeto{ formato = formato, versao = 1, conteudo = c }) end

-- ---------- o que há no Drive: chave → arquivos, do mais antigo ao mais novo ----------
local function chaves(l)
    local m = {}
    local function poe(k, f) if not k then return end m[k] = m[k] or {}; table.insert(m[k], f) end
    for _, f in ipairs(l) do local p = V(f.appProperties); poe(p and V(p.livros), f) end
    for _, x in pairs(m) do table.sort(x, function(a, b) if a.createdTime == b.createdTime then return a.id < b.id end return tostring(a.createdTime) < tostring(b.createdTime) end) end
    return m
end
--[[ As etiquetas podem não aparecer para uma credencial diferente da do site. Nesse caso o caminho é pelas pastas e pelos nomes,
     e o identificador do livro vem de dentro do próprio arquivo. O que já foi descoberto fica anotado. ]]
local function chavesPorNome()
    local l = G.lista("trashed=false"); local raiz, dados = {}, {}
    local function em(f, ps) for _, p in ipairs(V(f.parents) or {}) do if ps[p] then return true end end return false end
    for _, f in ipairs(l) do if f.mimeType == G.PASTA and f.name == "Livros" then raiz[f.id] = true end end
    for _, f in ipairs(l) do if f.mimeType == G.PASTA and f.name == "Dados" and em(f, raiz) then dados[f.id] = true end end
    local ks = D.recs.chaves or B.objeto{}; D.recs.chaves = ks; local porNome, o = {}, {}
    for _, f in ipairs(l) do
        if em(f, dados) and f.name:match("%.json$") then
            if f.name == "biblioteca.json" then ks[f.id] = "l"
            elseif not ks[f.id] then vez("Conferindo " .. f.name:gsub("%.json$", "")); local ok, c = pcall(leArq, f); if ok and c.livro then ks[f.id] = "b:" .. c.livro.id end end
            if ks[f.id] then f.appProperties = { livros = ks[f.id] }; o[#o + 1] = f; porNome[f.name:gsub("%.json$", "")] = ks[f.id]:match("^b:(.+)") end
        end
    end
    for _, f in ipairs(l) do if em(f, raiz) and f.name:match("%.livros$") then local id = porNome[f.name:gsub("%.livros$", "")]; if id then f.appProperties = { livros = "c:" .. id }; o[#o + 1] = f end end end
    return chaves(o)
end
local function lista()
    if not D.recs.semEtiqueta then
        local m = chaves(G.lista(MEU .. " and trashed=false")); if next(m) then return m end
    end
    local m = chavesPorNome(); if next(m) then D.recs.semEtiqueta = true; D.salvaRecs() end
    return m
end

-- ---------- capas: só a imagem da capa vem do Drive, sem baixar o livro ----------
local function guardaCapa(id, img, dados, rev) B.grava(B.dir .. "/capas/" .. id .. ".img", dados); B.gravaJson(B.dir .. "/capas/" .. id .. ".json", B.objeto{ img = img, rev = rev, vez = B.agora() }); if S.aoTrocarCapa then S.aoTrocarCapa(id) end end
function S.capaDoZip(z, id, rev)
    local b = D.livros[id].livro; local img = V(b.cover) and V(b.cover.img); if not img then return false end
    local d = z:pega("blobs/" .. S.encNome(img)); if d then guardaCapa(id, img, d, rev) end
    return d ~= nil
end
-- encodeURIComponent
function S.encNome(s) return (s:gsub("[^%w%-%._~!%*'%(%)]", function(c) return string.format("%%%02X", c:byte()) end)) end
local function faltaCapa(id, c) local i = B.leJson(B.dir .. "/capas/" .. id .. ".json"); local b = D.livros[id].livro; return not i or i.rev ~= c.rev and i.img ~= (V(b.cover) and b.cover.img) or not B.existe(B.dir .. "/capas/" .. id .. ".img") end

function S.miolo(d) local l = d.livro; return B.canon(B.lista{ l.marks or B.nulo, l.nota or B.nulo, l.univ or B.nulo, l.fitas or B.nulo, d.paginas or B.nulo }) end

-- envia a ficha de um livro.
local function enviaLivro(id)
    local rc, d = D.recs["b:" .. id], D.livros[id]; local g = G.ficha(rc.id)
    if g.trashed == true or g.explicitlyTrashed == true then error(erro("depois"), 0) end
    if g.headRevisionId ~= rc.rev then error(erro("depois"), 0) end
    local foto = B.copia(d); local r = G.troca(rc.id, embala("livros-dados", foto))
    D.base(id, foto); rc.rev = r.headRevisionId; D.salvaRecs()
end
function S.mudou(id) local b = D.base(id); return D.recs["b:" .. id] ~= nil and (not b or not B.igual(D.livros[id], b)) end
local function bibParaDrive() local o = B.copia(D.bib); for _, v in pairs(o.dias or {}) do v.pg = nil end return o end

local function recebe(id, fs)
    local rs = {}; for i, f in ipairs(fs) do rs[i] = leArq(f) end
    local a, v = D.livros[id], nil
    if a then v = B.copia(a); local bs = D.base(id); for _, r in ipairs(rs) do v = J.junta(bs, v, r) end
    else v = rs[1]; for i = 2, #rs do v = J.junta(nil, v, rs[i]) end end
    v = B.copia(v); if S.noLivro and S.noLivro(id) then error(erro("depois"), 0) end
    D.livros[id] = v; D.salva(id); D.base(id, rs[#rs])
    D.recs["b:" .. id] = B.objeto{ id = fs[1].id, rev = fs[1].headRevisionId, varios = #fs > 1 or nil }; D.salvaRecs()
end

local function rodada()
    if not S.contaOk then
        vez("Conferindo a conta"); local u = G.sobre().user
        if G.contaId() and G.contaId() ~= u.permissionId then S.outra = { antiga = G.conta(), id = u.permissionId, email = u.emailAddress }; error(erro("conta"), 0) end
        G.poeConta(u.permissionId, u.emailAddress); S.contaOk = true
    end
    vez("Conferindo o Drive"); local m = lista(); local ruim, adiou

    -- 1. biblioteca: antes de tudo, porque diz o que foi excluído
    local lj = m["l"] or {}; local rl = D.recs["l"]; local novo = #lj > 1; for _, f in ipairs(lj) do if not rl or f.headRevisionId ~= rl.rev then novo = true end end
    if #lj > 0 and novo then
        vez("Recebendo a biblioteca"); local bs, ult = D.base("_l"), nil
        for _, f in ipairs(lj) do local r = leArq(f); D.bib = B.copia(J.juntaBib(bs, D.bib, r)); ult = r end
        D.salvaBib(); if #lj == 1 then D.base("_l", ult) end
        D.recs["l"] = B.objeto{ id = lj[1].id, rev = lj[1].headRevisionId, varios = #lj > 1 or nil }; D.salvaRecs()
    end
    local fora, unidos = D.bib.apagados or {}, {}
    for id, d in pairs(D.livros) do
        if fora[id] and not (S.noLivro and S.noLivro(id)) then
            local b = D.base(id); if b and S.miolo(b) ~= S.miolo(d) then B.pasta(B.dir .. "/excluidos"); B.gravaJson(B.dir .. "/excluidos/" .. id .. ".json", d); local j = V(fora[id].junto); if type(j) == "string" then unidos[#unidos + 1] = { j, B.copia(d.livro), D.rit[id] } end end
            D.tira(id); D.salvaRecs()
        end
    end

    -- 2. receber
    local ler = {}
    for k, fs in pairs(m) do
        local id = k:match("^b:(.+)$")
        if id and not fora[id] then
            local c = m["c:" .. id]; if c then local f = c[1]; local rc = D.recs["c:" .. id]; if not rc or rc.rev ~= f.headRevisionId then D.recs["c:" .. id] = B.objeto{ id = f.id, rev = f.headRevisionId, tam = tonumber(f.size) or 0, sha = V(f.sha256Checksum) } end end
            local rb, muda = D.recs["b:" .. id], not D.livros[id] or #fs > 1; for _, f in ipairs(fs) do if not rb or f.headRevisionId ~= rb.rev then muda = true end end
            if muda and (c or D.livros[id]) then ler[#ler + 1] = { id = id, fs = fs, t = tostring(fs[1].modifiedTime) } end
        end
    end
    table.sort(ler, function(a, b) return a.t > b.t end)
    for i, x in ipairs(ler) do
        if S.noLivro and S.noLivro(x.id) then adiou = true
        else
            vez("Recebendo " .. i .. " de " .. #ler)
            local ok, e = pcall(recebe, x.id, x.fs)
            if not ok then if type(e) ~= "table" or not ({ ilegivel = 1, versao = 1, integridade = 1, sumiu = 1 })[e.k] then error(e, 0) end ruim = e end
            if S.aoReceber and (i <= 12 or i % 6 == 0) then S.aoReceber() end
        end
    end

    for _, u in ipairs(unidos) do local d = D.livros[u[1]]; if d and not (S.noLivro and S.noLivro(u[1])) and d.livro.kind == u[2].kind and B.igual(d.livro.len, u[2].len) and B.igual(d.livro.n, u[2].n) then d.livro = J.funde(d.livro, u[2]); D.salva(u[1]); if u[3] and not D.rit[u[1]] then D.rit[u[1]] = u[3]; D.salvaDias() end end end

    -- 3. enviar o que mudou aqui
    if #lj == 1 then
        local agora = bibParaDrive()
        if not B.igual(agora, D.base("_l")) then
            vez("Salvando a biblioteca"); local g = G.ficha(D.recs["l"].id)
            if g.headRevisionId ~= D.recs["l"].rev then adiou = true
            else local r = G.troca(g.id, embala("livros-biblioteca", agora)); D.base("_l", agora); D.recs["l"].rev = r.headRevisionId; D.salvaRecs() end
        end
    end
    for id in pairs(D.livros) do
        if m["b:" .. id] and #m["b:" .. id] == 1 and S.mudou(id) then
            vez("Salvando " .. D.livros[id].livro.title); local ok, e = pcall(enviaLivro, id)
            if not ok then if type(e) == "table" and e.k == "depois" then adiou = true else error(e, 0) end end
        end
    end

    -- 4. capas
    local cs = {}; for id in pairs(D.livros) do local c = D.recs["c:" .. id]; if c and faltaCapa(id, c) then cs[#cs + 1] = id end end
    table.sort(cs, function(a, b) return (V(D.livros[a].livro.opened) or 0) + (V(D.livros[a].livro.added) or 0) > (V(D.livros[b].livro.opened) or 0) + (V(D.livros[b].livro.added) or 0) end)
    for i, id in ipairs(cs) do
        vez("Buscando capas, " .. i .. " de " .. #cs); local c = D.recs["c:" .. id]
        local ok, e = pcall(function() S.capaDoZip(Z.abre(c.tam, function(a, z) return G.parte(c.id, a, z) end), id, c.rev) end)
        if not ok and type(e) == "table" and e.k ~= "sumiu" then error(e, 0) elseif not ok then logger.warn("Livros: capa", id, tostring(e)) end
        if S.aoReceber and i % 5 == 0 then S.aoReceber() end
    end
    D.salvaRecs(); if ruim then error(ruim, 0) end if adiou then error(erro("depois"), 0) end
end

-- ---------- fora da rodada: um livro só, ao abrir e ao fechar ----------
-- busca o ponto mais recente deste livro. Devolve true se algo mudou
function S.puxa(id)
    local rc = D.recs["b:" .. id]; if not rc or rc.varios then return false end
    local g = G.ficha(rc.id); if g.trashed == true or g.headRevisionId == rc.rev then return false end
    recebe(id, { g }); return true
end
function S.empurra(id)
    local rc = D.recs["b:" .. id]; if not rc or rc.varios or not S.mudou(id) then return end
    for _ = 1, 3 do
        local ok, e = pcall(enviaLivro, id); if ok then return true end
        if type(e) ~= "table" or e.k ~= "depois" then error(e, 0) end
        local g = G.ficha(rc.id); if g.trashed == true then return end
        recebe(id, { g }); rc = D.recs["b:" .. id]
    end
end

-- ---------- quem chama ----------
local DIZ = { rede = "Sem conexão com o Google. Suas mudanças estão salvas aqui e seguem depois." }
--[[ passo(função) agenda a continuação na tela; fim(ok, erro) avisa quando acabou ]]
function S.roda(agenda, fim)
    if S.rodando then return false end
    if not G.ligado() then S.st = "entrar"; if fim then fim(false) end return false end
    S.rodando = true; S.parar = nil; S.emRotina = true; S.st = "sinc"; S.passo = "Conferindo o Drive"
    local co = coroutine.create(function() local ok, e = pcall(rodada); return ok, e end)
    local function anda()
        local vivo, ok, e = coroutine.resume(co)
        if vivo and coroutine.status(co) ~= "dead" then if S.aoAndar then S.aoAndar() end return agenda(anda) end
        S.rodando = false; S.emRotina = false; R.fecha(); if not vivo then ok, e = false, ok end
        local k = type(e) == "table" and e.k
        if ok then S.st = "ok"; S.passo = ""; B.aj("ultima", B.agora())
        elseif k == "parou" then S.st = "espera"; S.passo = ""
        elseif k == "depois" then S.st = "espera"; S.passo = ""
        elseif k == "auth" or k == "credencial" then S.st = "entrar"; S.passo = tostring(e)
        elseif k == "conta" then S.st = "conta"
        elseif k == "rede" then S.st = "fora"; S.passo = DIZ.rede
        else S.st = "erro"; S.passo = tostring(e); logger.warn("Livros: sincronização", tostring(e)) end
        if fim then fim(ok, e) end
    end
    agenda(anda); return true
end
return S
