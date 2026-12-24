-- os dois aparelhos mexem no mesmo livro; quedas de conexão; acesso vencido; exclusão no aplicativo
local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, S, G, L = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_sinc"), require("livros_google"), require("livros_livro")
local function est(j) os.execute("curl -s -d '" .. j .. "' localhost:9080/_estado >/dev/null") end
local function sinc() if S.rodando then S.parar = true; X.espera(.5) end local ok, e; S.roda(function(f) require("ui/uimanager"):scheduleIn(.01, f) end, function(a, b) ok, e = a, b end); while ok == nil do X.espera(.1) end return tostring(ok) .. " " .. S.st .. " " .. tostring(e or "") end
local function por(t) for _, b in ipairs(D.todos()) do if b.title == t then return b.id, b end end end
local f = os.getenv("FASE")
X.roda(function()
    X.espera(1.5); X.fechaAvisos(); while S.rodando do X.espera(.2) end B.aj("auto", false)
    if f == "1" then
        X.diz("base", sinc()); local id, b = por("Senhora"); b = D.livros[id].livro
        b.marks[#b.marks + 1] = B.objeto{ id = "kindle1", a = 200, b = 260, c = "rosa", s = "do Kindle", t = B.agora(), nt = "nota do Kindle" }; b.pos = 900; b.started = true; b.opened = B.agora() - 60000; b.pastas = B.lista{ "fav" }; D.salva(id); D.contaPaginas(id, 5, 9); D.contaMinutos(3); D.salvaDias(); X.diz("mudou aqui", S.mudou(id), "páginas hoje", D.lido(B.dia()))
    elseif f == "2" then
        local antes = D.lido(B.dia()); X.diz("junta", sinc()); local id = por("Senhora"); local b = D.livros[id].livro; local m = {}; for _, x in ipairs(b.marks) do m[#m + 1] = x.id .. ":" .. x.c .. ":" .. tostring(x.nt) end table.sort(m)
        X.diz("marcas", table.concat(m, " | "), "pos", b.pos, "pastas", table.concat(b.pastas, ","), "nota", b.nota, "páginas hoje", antes, "→", D.lido(B.dia())); X.diz("de novo", sinc()); X.diz("ainda há o que enviar?", S.mudou(id))
        est('{"cair":3}'); X.diz("caindo", sinc()); est('{"cair":0}'); X.diz("voltou", sinc())
        _G.SEMREDE = true; id = por("Dom Casmurro"); K.casa:le(id); X.espera(2.5); X.diz("abre sem internet", require("apps/reader/readerui").instance ~= nil); X.fechaAvisos(); X.toca(560, 400); X.espera(.5); X.toca(300, 400); X.toca(30, 30); X.espera(2); _G.SEMREDE = nil; X.diz("mudança guardada", S.mudou(id)); X.diz("envia depois", sinc()); X.diz("sobrou?", S.mudou(id))
        est('{"etiquetas":false}'); D.recs.semEtiqueta = nil; X.diz("sem etiquetas", sinc(), "pelo nome:", tostring(D.recs.semEtiqueta)); est('{"etiquetas":true}'); D.recs.semEtiqueta = nil
        X.diz("excluído some", por("O Guarani") == nil, "livros", #D.todos())
        G._cred = nil; local a = B.leJson(B.dir .. "/acesso.json"); est('{"vence":true}'); a.exp = 0; B.gravaJson(B.dir .. "/acesso.json", a)
    elseif f == "3" then X.diz("acesso vencido", sinc(), "livros continuam", #D.todos()); X.foto("40-vencido"); est('{"vence":false}') end
end)
