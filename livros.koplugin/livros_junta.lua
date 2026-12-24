--[[ Livros no Kindle: juntar o que mudou aqui com o que mudou nos outros aparelhos.
     São as mesmas regras de js/nuvem.js e js/store.js do Livros; testes/junta.lua compara os dois lados.
     b = como estava na última vez, l = aqui, r = no Drive ]]
local B = require("livros_base")
local J = {}
local igual, ehLista, ehObj, canon, nulo, V = B.igual, B.ehLista, B.ehObj, B.canon, B.nulo, B.v

local function conj_(t) local o = {}; for _, k in ipairs(t) do o[k] = true end return o end
local CONJ = conj_{ "marks", "fitas", "reads", "pastas", "genres", "n", "tg", "items", "paginas" }
local INTEIRO = conj_{ "cover", "pub", "gb", "r", "at" }

local m3
local function id(x) if ehObj(x) and x.id ~= nil and x.id ~= nulo then return type(x.id) .. ":" .. tostring(x.id) end return canon(x) end
local function mapa(l) local o, m = {}, {}; for _, x in ipairs(l) do local i = id(x); if m[i] == nil then o[#o + 1] = i end m[i] = x end return o, m end
-- listas: o que um lado acrescentou fica, o que um lado tirou sai, e o que foi mudado de um lado e tirado do outro fica
local function conj(b, l, r)
    local _, mb = mapa(b); local ol, ml = mapa(l); local ork, mr = mapa(r); local o = {}
    for _, i in ipairs(ol) do
        local x = ml[i]
        if mr[i] ~= nil then if ehObj(x) then o[#o + 1] = m3(mb[i], x, mr[i]) else o[#o + 1] = x end
        elseif mb[i] == nil or not igual(x, mb[i]) then o[#o + 1] = x end
    end
    for _, i in ipairs(ork) do if ml[i] == nil and (mb[i] == nil or not igual(mr[i], mb[i])) then o[#o + 1] = mr[i] end end
    return B.lista(o)
end
m3 = function(b, l, r, k)
    if igual(l, r) or igual(r, b) then return l end
    if igual(l, b) then return r end
    if ehLista(l) and ehLista(r) and CONJ[k] then return conj(ehLista(b) and b or {}, l, r) end
    if ehObj(l) and ehObj(r) and not INTEIRO[k] then
        local o, q = B.objeto{}, ehObj(b) and b or {}
        for x in pairs(l) do o[x] = m3(q[x], l[x], r[x], x) end
        for x in pairs(r) do if l[x] == nil then o[x] = m3(q[x], nil, r[x], x) end end
        return o
    end
    if l == nil then return r end
    return l
end
J.m3, J.conj = m3, conj

local function uniao(a, c)
    local o, tem = {}, {}
    for _, l in ipairs{ a or {}, c or {} } do for _, x in ipairs(l) do local i = canon(x); if not tem[i] then tem[i] = true; o[#o + 1] = x end end end
    return B.lista(o)
end
local function rasa(t) local o = setmetatable({}, getmetatable(t)); for k, v in pairs(t) do o[k] = v end return o end
local function tem(v) return v ~= nil and v ~= nulo end

-- duas marcações que se encostam
function J.cruza(x, y)
    if tem(x.f) ~= tem(y.f) then return false end
    if V(x.pg) or V(y.pg) then
        if x.pg ~= y.pg then return false end
        for _, p in ipairs(x.r) do for _, q in ipairs(y.r) do if math.abs(p[2] - q[2]) < .004 and p[1] < q[1] + q[3] and q[1] < p[1] + p[3] then return true end end end
        return false
    end
    return x.a < y.b and y.a < x.b
end

local function ordena(l) table.sort(l); return B.lista(l) end
-- sem saber como estava antes: nada do que há aqui se perde
function J.juntaLivro(a, c)
    local r = rasa(a); local mesmo = a.kind == c.kind and a.len == c.len and a.n == c.n
    r.reads = ordena(uniao(a.reads, c.reads)); r.pastas = uniao(a.pastas, c.pastas)
    for _, k in ipairs{ "nota", "author", "desc", "year", "isbn", "pub", "gb", "audio" } do if not V(a[k]) then r[k] = c[k] end end
    if not a.genres or #a.genres == 0 then r.genres = c.genres or B.lista{} end
    if ehObj(c.univ) and c.univ.n and #c.univ.n > 0 then
        local u = rasa(c.univ); for k, v in pairs(ehObj(a.univ) and a.univ or {}) do u[k] = v end
        local n, t = {}, {}; for _, x in ipairs(ehObj(a.univ) and a.univ.n or {}) do n[#n + 1] = x; t[canon(x)] = true end
        for _, x in ipairs(c.univ.n) do if not t[canon(x)] then n[#n + 1] = x end end
        u.n = B.lista(n); r.univ = u
    end
    if not mesmo then return r end
    r.fitas = ordena(uniao(a.fitas, c.fitas))
    if (V(c.opened) or 0) > (V(a.opened) or 0) then r.pos, r.started, r.done, r.opened = c.pos, c.started, c.done, c.opened
    elseif #r.reads > 0 and not V(r.started) then r.done = true end
    local ms = {}; for _, m in ipairs(a.marks or {}) do ms[#ms + 1] = rasa(m) end
    for _, m in ipairs(c.marks or {}) do
        local q, comNota = {}, false
        for _, x in ipairs(ms) do if x.id == m.id or J.cruza(x, m) then q[#q + 1] = x; if V(x.nt) then comNota = true end end end
        if #q == 0 then ms[#ms + 1] = m elseif V(m.nt) and not comNota then q[1].nt = m.nt end
    end
    r.marks = B.lista(ms); return r
end

local LUGAR, FOLHA = { "pos", "started", "done", "opened" }, { "lay", "st", "lv", "len", "toc" }
-- a, c: { livro, paginas }
function J.junta(base, a, c)
    c = B.copia(c); local x, y, v = a.livro, c.livro, nil
    if base then
        v = m3(base.livro, x, y); v = rasa(v)
        local function so(ks, o) for _, k in ipairs(ks) do v[k] = o[k] end end
        local function mudou(ks, o) for _, k in ipairs(ks) do if not igual(o[k], base.livro[k]) then return true end end return false end
        if mudou(LUGAR, x) and mudou(LUGAR, y) then so(LUGAR, (V(y.opened) or 0) > (V(x.opened) or 0) and y or x) end
        so(FOLHA, mudou(FOLHA, x) and x or y)
        -- ponto do áudio: vale o mais recente
        if ehObj(v.audio) and ehObj(x.audio) and ehObj(x.audio.at) and ehObj(y.audio) and ehObj(y.audio.at) then v.audio = rasa(v.audio); v.audio.at = (V(y.audio.at.em) or 0) > (V(x.audio.at.em) or 0) and y.audio.at or x.audio.at end
    else v = J.juntaLivro(x, y) end
    -- duas marcações no mesmo trecho, uma de cada aparelho: fica uma, com as notas das duas
    local ids, de, daqui, out = {}, {}, {}, {}
    for _, m in ipairs(x.marks or {}) do ids[m.id] = true end
    for _, m in ipairs(v.marks or {}) do local q = rasa(m); de[#de + 1] = q; if ids[m.id] then daqui[#daqui + 1] = q end end
    for _, m in ipairs(de) do
        local q; if not ids[m.id] then for _, p in ipairs(daqui) do if J.cruza(p, m) then q = p; break end end end
        if not q then out[#out + 1] = m
        elseif V(m.nt) and not (V(q.nt) or ""):find(m.nt, 1, true) then q.nt = V(q.nt) and q.nt .. "\n" .. m.nt or m.nt end
    end
    v.marks = B.lista(out)
    local f = {}; for _, p in ipairs(v.fitas or {}) do f[#f + 1] = p end v.fitas = ordena(f)
    f = {}; for _, p in ipairs(v.reads or {}) do f[#f + 1] = p end v.reads = ordena(f)
    local ps = {}; for _, p in ipairs(conj(base and base.paginas or {}, a.paginas or {}, c.paginas or {})) do if p.items and #p.items > 0 then ps[#ps + 1] = p end end
    return B.objeto{ livro = v, paginas = B.lista(ps) }
end

-- o aplicativo uniu dois livros iguais: o que só existia aqui, no que saiu (o), vai para o que ficou (a). Vale a leitura mais adiantada
local function longe(b) return V(b.done) and 1e12 or V(b.started) and (V(b.pos) or 0) or -1 end
function J.funde(a, o)
    local r = J.juntaLivro(a, o); for _, k in ipairs(FOLHA) do r[k] = a[k] end r.id, r.cover, r.dig = a.id, a.cover, a.dig
    local g = longe(o) > longe(a) and o or a; for _, k in ipairs(LUGAR) do r[k] = g[k] end r.opened = math.max(V(a.opened) or 0, V(o.opened) or 0)
    return r
end

-- dias: páginas e minutos lidos em dois aparelhos no mesmo dia se somam
function J.juntaBib(b, l, r)
    b = b or nil; local q = b or {}
    local o = B.objeto{ apagados = m3(q.apagados, l.apagados, r.apagados) or B.objeto{}, pastas = conj(q.pastas or {}, l.pastas or {}, r.pastas or {}), metas = m3(q.metas, l.metas, r.metas), cores = m3(q.cores, l.cores, r.cores), dias = B.objeto{} }
    local ks = {}; for k in pairs(l.dias or {}) do ks[k] = true end for k in pairs(r.dias or {}) do ks[k] = true end
    for k in pairs(ks) do
        local x, y, z = l.dias and l.dias[k], r.dias and r.dias[k], q.dias and q.dias[k]
        if not x or not y then o.dias[k] = x or y
        else
            local function s(c) local i, j = V(x[c]) or 0, V(y[c]) or 0; if b then return math.max(i, j, i + j - (z and V(z[c]) or 0)) end return math.max(i, j) end
            o.dias[k] = B.objeto{ min = s("min"), n = s("n"), ok = (V(x.ok) or V(y.ok)) and 1 or nil }
        end
    end
    return o
end
return J
