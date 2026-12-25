-- ajudas dos roteiros: espera, toque e foto
local UI = require("ui/uimanager"); local Dev = require("device"); local Geom = require("ui/geometry"); local X = {}
function X.diz(...) local t = { ... }; for i = 1, select("#", ...) do t[i] = tostring(t[i]) end io.stdout:write("» ", table.concat(t, " "), "\n"); io.stdout:flush() end
function X.roda(f) local co = coroutine.create(function() local ok, e = xpcall(f, debug.traceback); if not ok then X.diz("ERRO DO ROTEIRO", e); os.exit(1) end X.diz("FIM"); os.exit(0) end); X.co = co; local ok, e = coroutine.resume(co) end
function X.espera(s) UI:scheduleIn(s, function() coroutine.resume(X.co) end); coroutine.yield() end
function X.toca(x, y, ges, dir, dist) local k = Dev.screen:getWidth() / 600; UI:sendEvent(require("ui/event"):new("Gesture", { ges = ges or "tap", pos = Geom:new{ x = math.floor(x * k), y = math.floor(y * k), w = 0, h = 0 }, direction = dir, distance = dist or 200, time = require("ui/time").now() })); X.espera(.35) end
-- dedo de verdade: ponto a ponto, pelo detector de gestos do KOReader; dt é o tempo entre os pontos
function X.dedo(x0, y0, x1, y1, passos, dt)
    local gd, time = Dev.input.gesture_detector, require("ui/time"); local k = Dev.screen:getWidth() / 600; local t0 = time.now(); gd:probeClockSource(t0); local tev = { slot = 0, id = 1, x = x0 * k, y = y0 * k, timev = t0 }
    local function manda() for _, g in ipairs(gd:feedEvent{ tev }) do UI:sendEvent(require("ui/event"):new("Gesture", g)) end end
    for i = 0, passos do tev.x, tev.y, tev.timev = (x0 + (x1 - x0) * i / passos) * k, (y0 + (y1 - y0) * i / passos) * k, t0 + time.s(i * dt); manda() end; tev.id = -1; manda(); X.espera(.7)
end
function X.foto(n) UI:forceRePaint(); os.execute("mkdir -p /tmp/fotos"); Dev.screen:shot("/tmp/fotos/" .. n .. ".png") end
function X.fechaAvisos() for _ = 1, 5 do local w = UI:getTopmostVisibleWidget(); if w and w.name ~= "livros_casa" and w.name ~= "ReaderUI" and w.dismissable ~= false and not w.partes then UI:close(w); X.espera(.1) else break end end end
return X
