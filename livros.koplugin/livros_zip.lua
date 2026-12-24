--[[ Livros no Kindle: lê e escreve pacotes zip sem compressão, que é como o Livros grava os dele.
     A leitura pede só os pedaços necessários, de um arquivo daqui ou direto do Drive. ]]
local bit = require("bit")
local Z = {}
local function n2(s, i) local a, b = s:byte(i, i + 1); return a + b * 256 end
local function n4(s, i) local a, b, c, d = s:byte(i, i + 3); return a + b * 256 + c * 65536 + d * 16777216 end

-- ler(a, z): bytes de a até z, inclusive, contados do zero
function Z.abre(tam, ler)
    local ini = math.max(0, tam - 66000); local f = ler(ini, tam - 1); local p
    for i = #f - 21, 1, -1 do if f:byte(i) == 0x50 and f:sub(i, i + 3) == "PK\5\6" then p = i; break end end
    if not p then error("Este livro não pôde ser aberto.", 0) end
    local n, c = n4(f, p + 12), n4(f, p + 16); local d
    if c >= ini then d = f:sub(c - ini + 1, c - ini + n) else d = ler(c, c + n - 1) end
    local z, i = { m = {}, nomes = {}, ler = ler, tam = tam }, 1
    while i + 45 <= #d and d:sub(i, i + 3) == "PK\1\2" do
        local a, b, e = n2(d, i + 28), n2(d, i + 30), n2(d, i + 32); local nome = d:sub(i + 46, i + 45 + a)
        z.m[nome] = { met = n2(d, i + 10), n = n4(d, i + 20), t = n4(d, i + 24), o = n4(d, i + 42) }; z.nomes[#z.nomes + 1] = nome; i = i + 46 + a + b + e
    end
    return setmetatable(z, { __index = Z })
end
function Z.arquivo(p)
    local f = io.open(p, "rb"); if not f then error("Não achei o arquivo do livro.", 0) end
    local z = Z.abre(f:seek("end"), function(a, b) f:seek("set", a); return f:read(b - a + 1) or "" end); z.f = f; return z
end
function Z:fecha() if self.f then self.f:close(); self.f = nil end end
function Z:pega(nome)
    local e = self.m[nome]; if not e then return nil end
    if e.met ~= 0 then error("Este livro foi gravado num formato que ainda não conheço.", 0) end
    local h = self.ler(e.o, math.min(self.tam - 1, e.o + 30 + 1024 + (e.n < 4e6 and e.n or 0) - 1))
    local a = 30 + n2(h, 27) + n2(h, 29); if #h >= a + e.n then return h:sub(a + 1, a + e.n) end
    return self.ler(e.o + a, e.o + a + e.n - 1)
end
-- copia para um arquivo sem pôr tudo na memória
function Z:copia(nome, destino)
    local e = self.m[nome]; if not e or e.met ~= 0 then return false end
    local h = self.ler(e.o, e.o + 29); local a, n = e.o + 30 + n2(h, 27) + n2(h, 29), e.n
    local f = io.open(destino, "wb"); if not f then error("O Kindle está sem espaço.", 0) end
    while n > 0 do local c = self.ler(a, a + math.min(n, 262144) - 1); if #c == 0 then break end if not f:write(c) then f:close(); error("O Kindle está sem espaço.", 0) end a = a + #c; n = n - #c end
    if not f:close() then error("O Kindle está sem espaço.", 0) end
    return n == 0
end

-- ---------- escrita ----------
local T = {}
for i = 0, 255 do local c = i; for _ = 1, 8 do c = bit.band(c, 1) == 1 and bit.bxor(0xEDB88320, bit.rshift(c, 1)) or bit.rshift(c, 1) end T[i] = c end
local function crc(s) local c = 0xFFFFFFFF; for i = 1, #s do c = bit.bxor(T[bit.band(bit.bxor(c, s:byte(i)), 255)], bit.rshift(c, 8)) end return bit.bxor(c, 0xFFFFFFFF) end
local function b2(n) return string.char(n % 256, math.floor(n / 256) % 256) end
local function b4(n) if n < 0 then n = n + 4294967296 end return b2(n % 65536) .. b2(math.floor(n / 65536)) end
function Z.novo(p) local f = io.open(p, "wb"); if not f then error("O Kindle está sem espaço.", 0) end return setmetatable({ w = f, o = 0, c = {} }, { __index = Z }) end
function Z:poe(nome, s)
    local k, n = b4(crc(s)), b4(#s); local cab = "\20\0\0\8\0\0\0\0\33\90" .. k .. n .. n .. b2(#nome) .. "\0\0"
    if not self.w:write("PK\3\4", cab, nome, s) then error("O Kindle está sem espaço.", 0) end
    self.c[#self.c + 1] = "PK\1\2\20\0" .. cab .. "\0\0\0\0\0\0\0\0\0\0" .. b4(self.o) .. nome; self.o = self.o + 30 + #nome + #s
end
function Z:termina()
    local d = table.concat(self.c); local ok = self.w:write(d, "PK\5\6\0\0\0\0", b2(#self.c), b2(#self.c), b4(#d), b4(self.o), "\0\0"); ok = self.w:close() and ok
    if not ok then error("O Kindle está sem espaço.", 0) end
end
return Z
