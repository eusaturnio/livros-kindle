-- Compara a junção do Kindle com a do Livros. Rode na pasta do KOReader: ./luajit junta.lua PLUGIN casos.jsonl
local plug, casos = arg[1], arg[2]
package.path = plug .. "/?.lua;common/?.lua;frontend/?.lua;./?.lua;" .. package.path; package.cpath = "common/?.so;" .. package.cpath
require("setupkoenv")
local B, J = require("livros_base"), require("livros_junta")
local n, ruim = 0, 0
for l in io.lines(casos) do
    local c = B.dec(l); local e = c.e; local b = e[1] ~= B.nulo and e[1] or nil
    local antes = B.canon(e)
    local s = B.canon(B.dec(B.enc((c.q == "junta" and J.junta or J.juntaBib)(b, e[2], e[3])))); n = n + 1
    local quer = B.canon(B.dec(c.s))
    if s ~= quer or B.canon(e) ~= antes then ruim = ruim + 1; if ruim < 4 then print(c.q, "\nKINDLE", s, "\nLIVROS", quer, "\nBASE", b and B.canon(b)) end end
end
print(n .. " casos, " .. ruim .. " diferentes")
os.exit(ruim == 0 and 0 or 1)
