-- =====================================================================
--  KOTTEROT - ABA "FAMILIAR" DA CYCLOPEDIA
--  Mostra o level do familiar (acompanha o level do dono), a vida, o dano
--  e a cura, e os espacos para os itens especiais de familiar (em breve).
--  Opcode 117:  client -> A      servidor -> F|ativo|nome|look|level|vida|
--               vidaMax|golpeMin|golpeMax|areaMin|areaMax|curaMin|curaMax|vidaPorLevel
-- =====================================================================
local FAMILIAR_OPCODE = 117
local UIFamiliar = nil
local familiarEvento = nil
local familiarDados = nil

local FAMILIAR_IMG = '/game_cyclopedia/images/familiar/'
local FAMILIAR_SLOTS = {
    { 'Coleira', 'slot_coleira' }, { 'Amuleto', 'slot_amuleto' },
    { 'Runa', 'slot_runa' }, { 'Talisma', 'slot_talisma' },
}

local function fmt(n)
    n = tonumber(n) or 0
    local s = tostring(math.floor(n))
    local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (r:gsub('^%.', ''))
end

local function pedirFamiliar()
    local p = g_game.getProtocolGame()
    if p then
        p:sendExtendedOpcode(FAMILIAR_OPCODE, 'A')
    end
end

local function familiarLinha(painel, icone, nome, valor, cor, ultima)
    local l = g_ui.createWidget('FamiliarLinha', painel)
    l:getChildById('icone'):setImageSource(FAMILIAR_IMG .. icone)
    l:getChildById('nome'):setText(nome)
    if ultima then
        l:getChildById('linha'):hide()
    end
    local v = l:getChildById('valor')
    v:setText(valor)
    if cor then
        v:setColor(cor)
    end
end

local function desenharFamiliar()
    if not UIFamiliar or UIFamiliar:isDestroyed() then
        return
    end
    local d = familiarDados
    local info = UIFamiliar:recursiveGetChildById('painelInfo')
    local linhas = UIFamiliar:recursiveGetChildById('linhas')
    linhas:destroyChildren()
    if not d then
        info:getChildById('nome'):setText('Carregando...')
        return
    end

    info:getChildById('nome'):setText(d.nome)
    local estado = info:getChildById('estado')
    if d.ativo then
        estado:setText('Invocado')
        estado:setColor('#5cd65c')
    else
        estado:setText('Nao invocado (use a magia do familiar)')
        estado:setColor('#ff7070')
    end

    local pct = d.pct
    local textoBarra
    if d.level <= 0 then
        info:getChildById('level'):setText('Level -')
        textoBarra = 'O familiar comeca a evoluir no level ' .. d.levelInicial
        pct = 0
    else
        info:getChildById('level'):setText('Level ' .. d.level)
        if d.level >= d.levelDono then
            textoBarra = 'No seu level: suba de level para ele evoluir'
        else
            textoBarra = pct .. '% para o level ' .. (d.level + 1)
        end
    end
    local fundo = info:getChildById('barraFundo')
    local largura = math.max(0, fundo:getWidth() - 4)
    info:getChildById('barraCheia'):setWidth(math.floor(largura * math.max(0, math.min(100, pct)) / 100))
    info:getChildById('barraTexto'):setText(textoBarra)

    local vida = fmt(d.vida) .. ' / ' .. fmt(d.vidaMax)
    familiarLinha(linhas, 'vida', 'Vida', vida, '#ff7a7a')
    familiarLinha(linhas, 'golpe', 'Golpe da vocacao', fmt(d.g1) .. ' - ' .. fmt(d.g2), '#ffd060')
    familiarLinha(linhas, 'area', 'Golpe em area', fmt(d.a1) .. ' - ' .. fmt(d.a2), '#ffd060')
    familiarLinha(linhas, 'cura', 'Cura propria', fmt(d.c1) .. ' - ' .. fmt(d.c2), '#78c8ff')
    familiarLinha(linhas, 'nivel', 'Proximo level', '+' .. d.porLevel .. ' de vida e mais dano', '#8ed67a', true)
end

local function familiarReceber(protocol, opcode, buffer)
    local p = {}
    for parte in (tostring(buffer or '') .. '|'):gmatch('(.-)|') do
        p[#p + 1] = parte
    end
    if p[1] ~= 'F' then
        return
    end
    local n = function(i) return tonumber(p[i]) or 0 end
    familiarDados = {
        ativo = p[2] == '1', nome = p[3] or 'Familiar', look = n(4), level = n(5),
        vida = n(6), vidaMax = n(7), g1 = n(8), g2 = n(9), a1 = n(10), a2 = n(11),
        c1 = n(12), c2 = n(13), porLevel = n(14), pct = n(15), levelDono = n(16), levelInicial = n(17),
    }
    pcall(desenharFamiliar)
end

local familiarRegistrado = false

function showFamiliar()
    UIFamiliar = g_ui.loadUI('familiar', contentContainer)
    UIFamiliar:show()
    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.GoldBase:setVisible(false)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    if g_game.getClientVersion() >= 1410 then
        controllerCyclopedia.ui.CharmsBase1410:setVisible(false)
    end

    if not familiarRegistrado then
        pcall(ProtocolGame.unregisterExtendedOpcode, FAMILIAR_OPCODE)
        pcall(ProtocolGame.registerExtendedOpcode, FAMILIAR_OPCODE, familiarReceber)
        familiarRegistrado = true
    end

    local slots = UIFamiliar:recursiveGetChildById('slots')
    for _, def in ipairs(FAMILIAR_SLOTS) do
        local s = g_ui.createWidget('FamiliarSlot', slots)
        s:getChildById('titulo'):setText(def[1])
        s:getChildById('icone'):setImageSource(FAMILIAR_IMG .. def[2])
        s:setTooltip('Espaco para itens especiais de familiar. Em breve!')
    end

    desenharFamiliar()
    pedirFamiliar()
    if familiarEvento then
        removeEvent(familiarEvento)
    end
    familiarEvento = cycleEvent(function()
        if not UIFamiliar or UIFamiliar:isDestroyed() or not UIFamiliar:isVisible()
            or not controllerCyclopedia.ui:isVisible() then
            removeEvent(familiarEvento)
            familiarEvento = nil
            return
        end
        pedirFamiliar()
    end, 2000)
end
