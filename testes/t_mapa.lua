local B, D, G, S, L = require("livros_base"), require("livros_dados"), require("livros_google"), require("livros_sinc"), require("livros_livro")
local function diz(...) io.stdout:write("» ", table.concat({ ... }, " "), "\n"); io.stdout:flush() end
local function tempo(n, f) local t = os.clock(); f(); diz(n, string.format("%.2fs", os.clock() - t)) end
D.carrega()
if not G.ligado() then local p = G.comeca(); diz("código", p.codigo, p.url); diz("antes de aprovar:", G.confere(p)); os.execute([[curl -s -d '{"aprovado":true}' localhost:9080/_estado >/dev/null]]); diz("depois:", G.confere(p)) end
local fila = {}; S.roda(function(f) fila[#fila + 1] = f end, function(ok, e) diz("rodada", tostring(ok), tostring(e or "")) end); while #fila > 0 do table.remove(fila, 1)() end
diz("livros", #D.todos(), "lidos em 23/12:", tostring(D.bib.dias["2026-12-23"].n))
local gab = B.leJson("/tmp/gabarito.json"); local Reg = require("document/documentregistry")
local function limpa(s) return (s:gsub("\194\160", " "):gsub("[%s\n]+", ""):gsub("\194\173", "")) end
for f, id in pairs(gab.ids) do
    local g = gab.g[id]
    if g and D.livros[id] then
    local b = D.livros[id].livro; local c = D.recs["c:" .. id]; local t = B.dir .. "/tmp/" .. id .. ".livros"
    tempo("baixar " .. b.title, function() G.baixaPara({ id = c.id, size = tostring(c.tam), sha256Checksum = c.sha }, t) end)
    tempo("montar", function() L.monta(id, t, c.rev) end); os.remove(t)
    local doc = Reg:openDocument(L.caminho(id)); doc:loadDocument(); doc:render(); local m; tempo("mapa", function() m = L.mapa(id) end)
    local n, ruim, ida, txt = 0, 0, 0, 0
    for _, q in ipairs(g.t) do
        n = n + 1; local a, z = m:ponto(q[1]), m:ponto(q[2], true)
        local volta = m:pos(a); if volta ~= q[1] and D and B.v(L.trecho) and limpa(L.trecho(id, math.min(volta or 0, q[1]), math.max(volta or 0, q[1]))) ~= "" then ida = ida + 1; if ida < 4 then diz("volta", q[1], tostring(volta), a) end end
        if n <= 150 and limpa(L.trecho(id, q[1], q[2])) ~= limpa(q[3]) then txt = txt + 1 end
        if not doc:isXPointerInDocument(a) or not doc:isXPointerInDocument(z) then ruim = ruim + 1; if ruim < 5 then diz("fora", a, z) end
        else
            local s = limpa(doc:getTextFromXPointers(a, z) or ""); local e = limpa(q[3])
            -- o KOReader também lê as barras entre células e os asteriscos de separação
            if s:gsub("[|*]", "") ~= e:gsub("[|*]", "") then ruim = ruim + 1; if ruim < 5 then diz("\n A", a, "\n Z", z, "\n KOREADER", s, "\n LIVROS  ", e) end end
        end
    end
    local pg = 0; for _, p in ipairs(g.pg) do if D.paginaDe(b, p[1]) ~= p[2] then pg = pg + 1 end end
    -- o que o KOReader devolve ao virar páginas também precisa voltar certo
    local np, topo = doc:getPageCount(), 0; for p = 1, np do local xp = doc:getPageXPointer(p); local pos = m:pos(xp); if not pos then topo = topo + 1; diz("topo", p, xp) else local x2 = m:ponto(pos); if doc:getPageFromXPointer(x2) ~= p then topo = topo + 1; if topo < 5 then diz("topo", p, doc:getPageFromXPointer(x2), xp, x2) end end end end
    diz(b.title, n .. " trechos,", ruim .. " diferentes;", ida .. " posições não voltam;", txt .. " textos diferentes;", pg .. " páginas erradas;", topo .. " topos errados em " .. np)
    local tt = {}; for i, x in ipairs(doc:getToc()) do if i < 6 then tt[#tt+1] = x.title .. "@" .. x.page .. "/" .. x.depth end end diz(table.concat(tt, " · "), "app:", #b.toc, b.toc[1] and b.toc[1].t, b.toc[2] and b.toc[2].t)
    diz("rótulos de página", tostring(doc:hasPageMap()), doc:hasPageMap() and #doc:getPageMap() .. " de " .. (g.n - 1) or "", "sumário", #doc:getToc())
    doc:close()
    end
end
os.exit(0)
