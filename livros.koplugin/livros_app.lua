--[[ Livros no Kindle: liga as telas e a leitura ao KOReader. ]]
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local B = require("livros_base")
local D = require("livros_dados")
local T = require("livros_tela")
T.fontes(); T.nitida(B.aj("nitida")); T.menu(B.aj("letra"))
local E = require("livros_leitura")
local K = require("livros_casa")
require("livros_descanso").liga()

local App = WidgetContainer:extend{ name = "livros", is_doc_only = false }
function App:init()
    if not D.bib then D.carrega() end
    if self.ui.menu then self.ui.menu:registerToMainMenu(self) end
    -- abriu e ficou de pé: a versão nova está aprovada
    if not _G.livros_ok then _G.livros_ok = true; UIManager:scheduleIn(5, function() if _G.livros_trocou then return end os.remove(B.dir .. "/troca.json"); os.remove(B.dir .. "/troca-1") end) end
    if self.ui.document then return end
    -- no gerenciador de arquivos: o Livros entra na frente, ao ligar ou ao voltar de um livro dele
    if E.voltar or not K.saiu and B.aj("inicio") ~= false then E.voltar = nil; UIManager:nextTick(function() K.saiu = nil; K.mostra() end) end
end
function App:addToMainMenu(m) m.livros = { text = "Livros", sorting_hint = "search", callback = function() if self.ui.document then E.voltar = true; local f = self.ui.document.file; self.ui:handleEvent(require("ui/event"):new("CloseReaderMenu")); self.ui:onClose(); self.ui:showFileManager(f) else UIManager:nextTick(function() K.saiu = nil; K.mostra() end) end end } end
function App:onReaderReady() if self.ui.document then E.liga(self.ui) end end
function App:onPageUpdate() E.virou() end
function App:onPosUpdate() if self.ui.rolling and self.ui.view and self.ui.view.view_mode == "scroll" then E.virou() end end
function App:onAnnotationsModified() E.anotou() end
function App:onCloseDocument() E.fecha() end
function App:onSaveSettings() if E.lendo() then E.guarda() end end
function App:onShowingReader() K.fecha() end
function App:onSuspend() E.dormiu() end
function App:onResume() E.acordou(); if K.casa then K.refaz(); UIManager:scheduleIn(4, function() if K.casa then K.sinc() end end) end end
function App:onNetworkConnected() if K.casa then UIManager:scheduleIn(1, function() if K.casa then K.sinc() end end) end end
return App
