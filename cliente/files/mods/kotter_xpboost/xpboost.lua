-- =====================================================================
--  KOTTEROT - RELOGIO DO XP BOOST
--  O servidor manda pelo opcode 91 ("B;segundos") quanto falta do XP Boost.
--  Este mod guarda esse valor e o tooltip de "XP Gain Rate" passa a
--  mostrar o tempo certo (antes aparecia sempre 00:00).
-- =====================================================================
local OPCODE = 91
local segundos = 0
local pergaminho = 0 -- Pergaminho da Sabedoria (XP x2)
local vigia = nil
local original = nil

local function hhmm(seg)
    return string.format('%02d:%02d', math.floor(seg / 3600), math.floor((seg % 3600) / 60))
end

-- corrige o tooltip que ja esta montado: tempo do XP Boost e o Pergaminho
local function atualizarTela()
    local sk = modules.game_skills
    local janela = sk and sk.skillsWindow
    if not janela or not janela.recursiveGetChildById then
        return
    end
    local w = janela:recursiveGetChildById('xpGainRate')
    if not w or not w.getTooltip then
        return
    end
    local t = w:getTooltip() or ''
    if t == '' then
        return
    end
    local novo = t
    if segundos > 0 then
        novo = novo:gsub('(XP Boost: %d+%% %()%d+:%d+( h remaining%))', '%1' .. hhmm(segundos) .. '%2')
    end
    -- tira a linha antiga do pergaminho (se tiver) e devolve o total sem ele
    local semPerg = novo:gsub('\n%- Pergaminho da Sabedoria: x2 %([%d:]+ h remaining%)', '')
    local base = tonumber(semPerg:match('amounts to (%d+)%%'))
    if w.kotterBase and novo:find('Pergaminho da Sabedoria', 1, true) then
        base = w.kotterBase
    end
    if base and pergaminho > 0 then
        w.kotterBase = base
        semPerg = semPerg:gsub('amounts to %d+%%', 'amounts to ' .. (base * 2) .. '%%', 1)
        novo = semPerg .. '\n- Pergaminho da Sabedoria: x2 (' .. hhmm(pergaminho) .. ' h remaining)'
        local valor = w:getChildById('value')
        if valor then
            valor:setText((base * 2) .. '%')
        end
    else
        if w.kotterBase and novo:find('Pergaminho da Sabedoria', 1, true) then
            semPerg = semPerg:gsub('amounts to %d+%%', 'amounts to ' .. w.kotterBase .. '%%', 1)
            local valor = w:getChildById('value')
            if valor then
                valor:setText(w.kotterBase .. '%')
            end
        end
        w.kotterBase = nil
        novo = semPerg
    end
    if novo ~= t then
        w:setTooltip(novo)
    end
end

-- cada boost numa linha propria da janela Skills
local fimLoja, fimPerg = 0, 0
local LINHAS = { kbXp = 'xp', kbLoot = 'loot', kbRespawn = 'respawn', kbRaid = 'raid' }

local function linha(janela, id, seg)
    local w = janela:recursiveGetChildById(id)
    local v = w and w:getChildById('value')
    if not v then
        return
    end
    seg = math.max(0, math.floor(seg or 0))
    v:setText(hhmm(seg))
    v:setColor(seg > 0 and '#00cc00' or '#ff4a4a')
end

local function atualizarLinhas()
    local sk = modules.game_skills
    local janela = sk and sk.skillsWindow
    if not janela or not janela.recursiveGetChildById then
        return
    end
    local agora = g_clock.seconds()
    local loja = fimLoja - agora
    if loja <= 0 and original and g_game.isOnline() then
        local lp = g_game.getLocalPlayer()
        loja = lp and original(lp) or 0
    end
    linha(janela, 'kbLoja', loja)
    linha(janela, 'kbPergaminho', fimPerg - agora)
    local ativos = {}
    local kb = modules.kotter_boosts
    if kb and kb.boostsAtivos then
        local ok, r = pcall(kb.boostsAtivos)
        if ok and r then ativos = r end
    end
    for id, chave in pairs(LINHAS) do
        linha(janela, id, ativos[chave] or 0)
    end
end

local function aoReceber(protocol, opcode, buffer)
    local s, pg = tostring(buffer or ''):match('^B;(%d+);?(%d*)')
    if s then
        segundos = tonumber(s) or 0
        pergaminho = tonumber(pg) or 0
        fimLoja = g_clock.seconds() + segundos
        fimPerg = g_clock.seconds() + pergaminho
        atualizarTela()
    end
end

local function limpar()
    segundos = 0
    pergaminho = 0
    fimLoja, fimPerg = 0, 0
end

function init()
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    original = LocalPlayer.getStoreExpBoostTime
    LocalPlayer.getStoreExpBoostTime = function(self)
        if segundos > 0 then
            return segundos
        end
        return original and original(self) or 0
    end
    connect(g_game, { onGameEnd = limpar })
    -- o client remonta o tooltip sozinho de vez em quando: corrige de novo
    vigia = cycleEvent(function()
        pcall(atualizarTela)
        pcall(atualizarLinhas)
    end, 1000)
end

function terminate()
    if vigia then
        removeEvent(vigia)
        vigia = nil
    end
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if original then
        LocalPlayer.getStoreExpBoostTime = original
    end
    disconnect(g_game, { onGameEnd = limpar })
end
