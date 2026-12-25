-- painel de cima em PDF e quadrinho, e a limpeza da tela ao trocar de tela
local X = dofile("/home/claude/livros-kindle/testes/comum.lua"); local K, D, N = require("livros_casa"), require("livros_dados"), require("livros_avisos"); local UI = require("ui/uimanager")
X.roda(function()
    X.espera(1); X.fechaAvisos()
    for _, k in ipairs{ "pdf", "imagens" } do local id; for _, b in ipairs(D.todos()) do if b.kind == k then id = b.id end end
        if id then K.casa:le(id); X.espera(3); X.fechaAvisos(); local ui = require("apps/reader/readerui").instance; local pg = ui:getCurrentPage(); for _, dt in ipairs{ .02, .2 } do X.dedo(300, 8, 300, 400, 8, dt); X.diz(k, dt, "painel", N.painel ~= nil, "mesma página", ui:getCurrentPage() == pg); if N.painel then UI:close(N.painel) end X.espera(.4) end
            X.toca(560, 500); X.espera(.5); X.diz(k, "ainda vira", ui:getCurrentPage() ~= pg); X.toca(300, 400); X.toca(30, 30); X.espera(2.5); X.fechaAvisos() else X.diz("sem", k) end end
    local modos, r0 = {}, UI._refresh; UI._refresh = function(s, m, ...) if m then modos[#modos + 1] = m end return r0(s, m, ...) end
    local function ve(n, f) modos = {}; f(); X.espera(.5); local cheia = 0; for _, m in ipairs(modos) do if m == "full" then cheia = cheia + 1 end end X.diz(n, "limpezas", cheia) end
    ve("estante", function() K.casa:vai("estante") end); ve("inicio", function() K.casa:vai("inicio") end); ve("meu ano", function() K.casa:abre{ t = "lidos" } end); ve("tela 2", function() X.dedo(480, 420, 120, 420, 8, .03) end); ve("voltar", function() K.casa:volta() end)
end)
