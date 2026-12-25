--[[ Livros no Kindle: o que está guardado neste aparelho.
     dados/ID.json     marcações, notas, ponto da leitura e ficha de cada livro (o mesmo conteúdo do Drive)
     bases/ID.json     como o arquivo estava na última conversa com o Drive
     dados/_ritmo.json tempo, dias e páginas da leitura atual de cada livro; fica só neste Kindle
     dados/_bib.json   pastas, metas, dias de leitura e o que foi excluído ]]
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local B = require("livros_base")

local D = { livros = {}, pg = {} }
local V = B.v
local function arq(p, id) return B.dir .. "/" .. p .. "/" .. id:gsub("[^%w_%-]", "_") .. ".json" end

function D.carrega()
    D.livros = {}
    for n in lfs.dir(B.dir .. "/dados") do
        if n:match("%.json$") and n:sub(1, 1) ~= "_" then
            local d = B.leJson(B.dir .. "/dados/" .. n)
            if d and d.livro and d.livro.id then D.livros[d.livro.id] = d else logger.warn("Livros: ficha ilegível", n) end
        end
    end
    D.bib = B.leJson(arq("dados", "_bib")) or B.objeto{ apagados = B.objeto{}, pastas = B.lista{}, metas = B.nulo, cores = B.nulo, dias = B.objeto{} }
    D.recs = B.leJson(B.dir .. "/recs.json") or B.objeto{}
    local p = B.leJson(arq("dados", "_pg")); D.pg = p and p.dia == B.dia() and p or B.objeto{ dia = B.dia(), l = B.objeto{} }
    D.rit = B.leJson(arq("dados", "_ritmo")) or B.objeto{}
end
function D.salva(id) B.gravaJson(arq("dados", id), D.livros[id]) end
function D.salvaBib() B.gravaJson(arq("dados", "_bib"), D.bib) end
function D.salvaRecs() B.gravaJson(B.dir .. "/recs.json", D.recs) end
function D.base(id, v)
    if v == nil then return B.leJson(arq("bases", id)) end
    if v == B.nulo then os.remove(arq("bases", id)) else B.gravaJson(arq("bases", id), v) end
end
function D.tira(id)
    D.livros[id] = nil; if D.rit then D.rit[id] = nil end os.remove(arq("dados", id)); D.base(id, B.nulo); D.recs["b:" .. id] = nil; D.recs["c:" .. id] = nil
    D.descarta(id); os.remove(B.dir .. "/capas/" .. id .. ".img"); os.remove(B.dir .. "/capas/" .. id .. ".json")
    for n in lfs.dir(B.dir .. "/capas") do if n:sub(1, #id + 1) == id .. "@" then os.remove(B.dir .. "/capas/" .. n) end end
end
-- só o arquivo do livro sai do Kindle; ficha, marcações e ponto da leitura ficam
function D.descarta(id) B.apagaPasta(B.dir .. "/leitura/" .. id); B.apagaPasta(B.dir .. "/textos/" .. id) end
function D.zera()
    for id in pairs(D.livros) do D.tira(id) end
    os.remove(arq("dados", "_bib")); os.remove(arq("dados", "_ritmo")); os.remove(arq("bases", "_l")); os.remove(B.dir .. "/recs.json"); D.carrega()
end
function D.pronto(id) local i = B.leJson(B.dir .. "/textos/" .. id .. "/info.json"); if i and i.arquivo and B.existe(B.dir .. "/leitura/" .. id .. "/" .. i.arquivo) then return i end end

-- ---------- contas iguais às do aplicativo (js/book.js, js/telas.js, js/stats.js) ----------
function D.conta(b) if b.kind == "texto" then return #b.st + 1 end return V(b.n) or 0 end
function D.paginaDe(b, pos)
    if b.kind ~= "texto" then return math.max(1, math.min(pos + 1, V(b.n) or pos + 1)) end
    local a, z = 1, #b.st; while a < z do local m = math.floor((a + z + 1) / 2); if b.st[m] <= pos then a = m else z = m - 1 end end
    return a + 1
end
-- total de páginas da edição impressa: o que a pessoa digitou neste Kindle ou o do Google Livros. Só livros de texto; PDF e quadrinhos já têm as páginas verdadeiras
function D.edicao(b) if b.kind ~= "texto" then return end local m = V((B.aj("totais") or {})[b.id]); local g = type(V(b.gb)) == "table" and tonumber(V(b.gb.pags)); local n = m or g; if n and n >= 2 then return n, m ~= nil end end
function D.impressas(b) if B.aj("paginas") ~= "app" then return (D.edicao(b)) end end
-- as páginas que aparecem na tela. As contas da meta e da sincronização usam sempre conta() e paginaDe(), como o aplicativo
function D.total(b) return D.impressas(b) or D.conta(b) end
function D.pag(b, pos) local n = D.impressas(b); if not n then return D.paginaDe(b, pos) end return math.max(1, math.min(n, math.floor(pos / math.max(1, b.len) * n) + 1)) end
function D.posDe(b, n) if b.kind ~= "texto" then return math.max(0, math.min(n - 1, (V(b.n) or 1) - 1)) end return n < 2 and 0 or b.st[math.min(n - 1, #b.st)] end
function D.fisico(b) return b.kind == "fisico" end
function D.pct(b)
    local function lim(x) return math.max(1, math.min(100, math.floor(x * 100 + .5))) end
    local pos = V(b.pos) or 0
    if D.fisico(b) then return V(b.started) and V(b.n) and lim((pos + 1) / b.n) or V(b.started) and 1 or 0 end
    if pos > 0 then return lim(b.kind == "texto" and pos / math.max(1, b.len) or pos / math.max(1, D.conta(b) - 1)) end
    return V(b.started) and 1 or 0
end
function D.situacao(b) return V(b.done) and "lido" or V(b.started) and "lendo" or "" end
function D.temPasta(b, p) for _, x in ipairs(b.pastas or {}) do if x == p then return true end end return false end
function D.status(b)
    if V(b.started) and not V(b.done) then return D.fisico(b) and not V(b.n) and "Lendo" or D.pct(b) .. "%" end
    if #(b.reads or {}) > 0 then return "Lido " .. B.pl(#b.reads, "vez", "vezes") end
    return D.temPasta(b, "quero") and "Quero ler" or "Novo"
end
function D.capitulo(b, pos) local r; for _, t in ipairs(b.toc or {}) do if t.p > pos then break end r = t.t end return r end
D.FIXAS = { { id = "quero", n = "Quero ler" }, { id = "fav", n = "Favoritos" }, { id = "reler", n = "Para reler" } }
function D.pastas() local o = {}; for _, p in ipairs(D.FIXAS) do o[#o + 1] = p end for _, p in ipairs(D.bib.pastas or {}) do o[#o + 1] = p end return o end
function D.todos() local o = {}; for _, d in pairs(D.livros) do o[#o + 1] = d.livro end table.sort(o, function(a, b) local x, y = V(a.added) or 0, V(b.added) or 0; if x == y then return a.id < b.id end return x > y end); return o end

D.CORES = { "amarelo", "azul", "rosa", "verde", "roxo", "vermelho", "laranja" }
D.SENTIDO = { amarelo = "Ideias importantes", azul = "Filosofia e reflexões", rosa = "Emoções", verde = "Aprendizados", roxo = "Mistérios e teorias", vermelho = "Conflitos", laranja = "Outros" }
function D.sentido(c) local x = V(D.bib.cores) and D.bib.cores[c]; return x and V(x.n) or D.SENTIDO[c] or "" end

function D.metas() local m = V(D.bib.metas) or {}; return { u = V(m.u) or "pag", pag = V(m.pag) or 20, min = V(m.min) or 20 } end
function D.lido(dia) local m, q = D.metas(), D.bib.dias and D.bib.dias[dia]; if not q then return 0 end return m.u == "pag" and (V(q.n) or 0) or math.floor(V(q.min) or 0) end
local function hoje()
    local k = B.dia(); if D.pg.dia ~= k then D.pg = B.objeto{ dia = k, l = B.objeto{} } end
    if not D.bib.dias then D.bib.dias = B.objeto{} end
    if not D.bib.dias[k] then D.bib.dias[k] = B.objeto{ min = 0, n = 0 } end
    return D.bib.dias[k]
end
-- leitura atual de um livro: primeiro dia, minutos e páginas de cada dia
local function rit(id) local r = D.rit[id]; if not r then r = B.objeto{ de = B.dia(), min = 0, dias = B.objeto{} }; D.rit[id] = r end return r end
local function diaN(k) local y, m, d = k:match("(%d+)-(%d+)-(%d+)"); return math.floor(os.time{ year = y, month = m, day = d, hour = 12 } / 86400) end
function D.ritmo(id)
    local r = D.rit[id]; local hj = B.dia(); local o = { min = 0, hoje = D.pg.dia == hj and #(D.pg.l[id] or {}) or 0 }; if not r then return o end
    o.min = V(r.min) or 0; o.dias = math.max(1, diaN(hj) - diaN(r.de) + 1)
    -- média de páginas nos dias em que houve leitura. O dia de hoje, ainda pela metade, só entra se faltarem outros
    local s, n = 0, 0; for k, v in pairs(r.dias) do if v > 0 and k ~= hj then s = s + v; n = n + 1 end end; local h = V(r.dias[hj]) or 0; o.lidos = n + (h > 0 and 1 or 0); if n < 2 then s = s + h; n = o.lidos end; if n > 0 then o.media = s / n end
    return o
end
-- páginas deste livro em cada um dos últimos sete dias e quantos dias seguidos de leitura, até hoje ou ontem
function D.semana(id)
    local r = D.rit[id]; local o = {}; local function de(i) return r and V(r.dias[os.date("%Y-%m-%d", os.time() - i * 86400)]) or 0 end
    for i = 6, 0, -1 do local t = os.time() - i * 86400; o[#o + 1] = { n = de(i), d = tonumber(os.date("%w", t)) + 1 } end
    local s, i = 0, de(0) > 0 and 0 or 1; while i < 400 and de(i) > 0 do s = s + 1; i = i + 1 end
    local t = 0; if r then for _, n in pairs(r.dias) do t = t + n end end
    return o, s, t
end
function D.contaMinutos(m, id) if m > 0 and id then local r = rit(id); r.min = (V(r.min) or 0) + m end if m > 0 then local d = hoje(); d.min = math.floor(((V(d.min) or 0) + m) * 4 + .5) / 4; D.metaOk() end end
-- reler a mesma página no mesmo dia não conta de novo
function D.contaPaginas(id, de, ate)
    local d = hoje(); local l = D.pg.l[id]; if not l then l = B.lista{}; D.pg.l[id] = l end
    local tem = {}; for _, x in ipairs(l) do tem[x] = true end
    for n = de, ate do if not tem[n] then l[#l + 1] = n; d.n = (V(d.n) or 0) + 1 end end
    local r = rit(id); r.dias[B.dia()] = #l
    return D.metaOk()
end
function D.metaOk() local d, m = hoje(), D.metas(); if V(d.ok) or D.lido(B.dia()) < m[m.u] then return false end d.ok = 1; return true end
function D.salvaDias() D.salvaBib(); B.gravaJson(arq("dados", "_pg"), D.pg); B.gravaJson(arq("dados", "_ritmo"), D.rit) end
-- terminados no ano (o de agora, se não disser qual); os de melhor nota primeiro e, no empate, o terminado por último
function D.lidosDoAno(ano)
    local y, l = tostring(ano or os.date("%Y")), {}; for _, d in pairs(D.livros) do local u = 0; for _, t in ipairs(d.livro.reads or {}) do if os.date("%Y", math.floor(t / 1000)) == y then u = math.max(u, t) end end if u > 0 then l[#l + 1] = { b = d.livro, u = u } end end
    table.sort(l, function(a, c) local x, z = V(a.b.nota) or 0, V(c.b.nota) or 0; if x ~= z then return x > z end if a.u ~= c.u then return a.u > c.u end return a.b.id < c.b.id end)
    local o = {}; for i, x in ipairs(l) do o[i] = x.b end return o
end
-- anos com algum livro terminado ou dia de leitura, do mais novo ao mais antigo; o de agora vem sempre
function D.anos()
    local tem = { [tonumber(os.date("%Y"))] = true }; for _, d in pairs(D.livros) do for _, t in ipairs(d.livro.reads or {}) do local y = tonumber(os.date("%Y", math.floor(t / 1000))); if y > 1970 then tem[y] = true end end end
    for k, q in pairs(D.bib.dias or {}) do local y = tonumber(k:sub(1, 4)); if y and ((V(q.n) or 0) > 0 or (V(q.min) or 0) > 0) then tem[y] = true end end
    local o = {}; for y in pairs(tem) do o[#o + 1] = y end table.sort(o, function(a, b) return a > b end); return o
end
-- os dias do ano: 2 com a meta batida, 1 com leitura; e os totais
function D.diasDoAno(ano)
    local o = { dia = {}, lidos = 0, metas = 0, seguidos = 0 }; local t0 = os.time{ year = ano, month = 1, day = 1, hour = 12 }; o.t0 = t0; o.n = math.floor((os.time{ year = ano + 1, month = 1, day = 1, hour = 12 } - t0) / 86400 + .5); local s = 0
    for i = 0, o.n - 1 do local q = D.bib.dias and D.bib.dias[os.date("%Y-%m-%d", os.time{ year = ano, month = 1, day = 1 + i, hour = 12 })]; local leu = q and ((V(q.n) or 0) > 0 or (V(q.min) or 0) > 0)
        if leu then s = s + 1; o.lidos = o.lidos + 1; o.dia[i] = 1; if V(q.ok) and V(q.ok) ~= 0 then o.dia[i] = 2; o.metas = o.metas + 1 end o.seguidos = math.max(o.seguidos, s) else s = 0 end end
    return o
end
function D.termina(b, nota)
    if nota then b.nota = nota end; D.rit[b.id] = nil; B.gravaJson(arq("dados", "_ritmo"), D.rit)
    b.done = true; b.started = false; b.reads = b.reads or B.lista{}; b.reads[#b.reads + 1] = B.agora(); b.pos = 0; b.fim = 0; b.opened = B.agora()
    local p = B.lista{}; for _, x in ipairs(b.pastas or {}) do if x ~= "quero" then p[#p + 1] = x end end b.pastas = p
end
return D
