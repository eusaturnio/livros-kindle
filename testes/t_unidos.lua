-- leitura feita aqui na cópia que o aplicativo tirou vai para a que ficou
local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, B, D, S, G = require("livros_casa"), require("livros_base"), require("livros_dados"), require("livros_sinc"), require("livros_google")
local function sinc() while S.rodando do X.espera(.1) end local ok; S.roda(function(f) require("ui/uimanager"):scheduleIn(.01, f) end, function(a) ok = a end); while ok == nil do X.espera(.1) end return tostring(ok) .. " " .. S.st end
local function ateneus() local l = {}; for id, d in pairs(D.livros) do if d.livro.title == "O Ateneu" then l[#l + 1] = id end end table.sort(l); return l end
X.roda(function()
    X.espera(1); X.fechaAvisos(); if not G.ligado() then local p = G.comeca(); os.execute([[curl -s -d '{"aprovado":true}' localhost:9080/_estado >/dev/null]]); G.confere(p) end B.aj("auto", false)
    local function py(n) os.execute("cd /home/claude/livros-kindle/testes && python3 unidos_app.py " .. n .. " 2>&1 | head -3") end
    py(1); X.diz("sinc", sinc()); local l = ateneus(); X.diz("cópias aqui", #l)
    local b = D.livros[l[2]].livro; b.pos = 700; b.started = true; b.opened = B.agora(); b.marks[#b.marks + 1] = B.objeto{ id = "kun1", a = 500, b = 540, c = "azul", s = "marcada na cópia", t = B.agora() }; D.contaPaginas(l[2], 1, 3); D.salva(l[2]); D.salvaDias()
    py(2); X.diz("sinc", sinc()); l = ateneus(); b = D.livros[l[1]].livro; X.diz("cópias aqui", #l, "é a que ficou", l[1]:sub(1, 2) ~= "zz", "pos", b.pos, "marcas", #b.marks, b.marks[#b.marks] and b.marks[#b.marks].s, "ritmo", D.rit[l[1]] ~= nil, "falta enviar", S.mudou(l[1])); X.diz("de novo", sinc(), "falta enviar", S.mudou(l[1])); py(2)
end)
