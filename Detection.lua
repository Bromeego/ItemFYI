local _, addon = ...

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo

-- Blizzard's localized GlobalStrings cover the generic tooltip states on any
-- client. Action-specific "Use: ..." wording below is still English-only.
local function LocalizedText(name)
    local value = _G[name]
    if type(value) == "string" and value ~= "" then
        return string.lower(value)
    end
end

-- Turn a format string such as "Requires Level %d" into a whole-line pattern,
-- so translations that put the placeholder first still match exactly.
local function LocalizedLinePattern(name)
    local format = LocalizedText(name)
    if not format then
        return nil
    end
    local marked = string.gsub(format, "%%[%d%$%.]*[sdf]", "\1")
    if marked == format or #string.gsub(marked, "[\1%s%p]", "") < 3 then
        return nil
    end
    local escaped = string.gsub(marked, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    return "^" .. string.gsub(escaped, "\1", ".+") .. "$"
end

local localizedUsePrefix = LocalizedText("ITEM_SPELL_TRIGGER_ONUSE")
local localizedKnown = LocalizedText("ITEM_SPELL_KNOWN")
local localizedOpenable = LocalizedText("ITEM_OPENABLE")
local localizedLocked = LocalizedText("LOCKED")
local localizedStartsQuest = LocalizedText("ITEM_STARTS_QUEST")

local localizedRestrictionPatterns = {}
for _, name in ipairs({
    "ITEM_MIN_LEVEL", "ITEM_REQ_SKILL", "ITEM_MIN_SKILL", "ITEM_REQ_REPUTATION",
    "ITEM_CLASSES_ALLOWED", "ITEM_RACES_ALLOWED",
}) do
    local pattern = LocalizedLinePattern(name)
    if pattern then
        localizedRestrictionPatterns[#localizedRestrictionPatterns + 1] = pattern
    end
end

-- Translated wording of each action phrase below, taken from Blizzard's own
-- tooltips (deDE, frFR, esES, ptBR, itIT, ruRU, koKR, zhCN). The Use: prefix
-- varies even within a language ("Utilise:" and "Utiliser :"), so these
-- match the action itself. string.lower only folds ASCII, so a pattern never
-- starts with a capital non-ASCII letter: "азделать" matches "Разделать".
-- English clients never contain these phrases, so the English checks are
-- unchanged.
local translated = {
    knowledge = {
        "studieren, um euer [^\n]-wissen [^\n]-um %d+ zu erh",
        "vous étudiez afin d[^\n]-augmenter votre connaissance [^\n]- de %d+",
        "estudias? para aumentar %d+ p%. tu conocimiento ",
        "estuda para aumentar em %d+ o conhecimento ",
        "da studiare per aumentare la conoscenza [^\n]- di %d+",
        "повышая ваше знание [^\n]- на %d+",
        "연구합니다%.%s*[^\n]- 지식이 %d+만큼 증가합니다",
        "研究以使你的[^\n]-知识增加%d+点",
    },
    customization = {
        "anpassungsoption[en]* für ",
        "débloque [^\n]-options? de personnalisation pour",
        "desbloquea [^\n]-opci[^\n]- de personalización para",
        "desbloqueia [^\n]-op[^\n]- de personalização para",
        "sblocca [^\n]-opzion[^\n]- di personalizzazione per",
        "ткрывает [^\n]-ариант[^\n]- персонализации",
        "강단[^\n]-꾸미기 선택지를 해제",
        "꾸미기 선택지를 해제[^\n]-강단",
        "解锁幻形讲坛[^\n]-自定义选项",
    },
    delverCosmetic = {
        "kosmetische option für grabsteine",
        "débloque cette option ornementale",
        "opción cosmética de lápida",
        "opção cosmética para lápide",
        "opzione cosmetica per la lapide",
        "ткрывает декоративное надгробие",
        "묘비 꾸미기 선택지를 해제",
        "解锁此墓碑外观选项",
    },
    delveBot = {
        "aktualisiert euren tiefenbot",
        "mise à jour de votre méca%-gouffre",
        "actualiza tu profundibot",
        "atualiza seu imersobô",
        "aggiorna il tuo scorribot",
        "в матрицу назначений ",
        "구렁 탐사봇 7001을 업데이트",
        "更新你的地下堡机器人",
    },
    pepe = {
        "wenn pepe beschworen wird, ist er manchmal",
        "pépé portera parfois",
        "pepe vaya disfrazado de",
        "pepe às vezes vem vestido",
        "pepe a volte si presenta travestito",
        "епе иногда будет одет",
        "피프가 때때로",
        "佩佩偶尔会打扮成",
    },
    weaponIllusion = {
        "sammelt die waffenillusionsvorlage",
        "l[^\n]-apparence de l[^\n]-enchantement d[^\n]-arme",
        "del encantamiento de arma",
        "aparência de encantamento de armas",
        "incantamento per arma",
        "ает иллюзию чар для оружия",
        "무기 마법부여의 형상을 수집합니다",
        "的武器附魔外观",
    },
    tierToken = {
        "setgegenstand[^\n]- zu eurer klasse passt",
        "objet d[^\n]-ensemble [^\n]-adapté à votre classe",
        "objeto de conjunto de clase [^\n]-apropiado para tu clase",
        "sintetiza un objeto [^\n]-apropiado para tu clase",
        "conjunto[^\n]- adequado [^\n]-sua classe",
        "set[^\n]- in base alla tua classe",
        "редмет классового комплекта",
        "интезировать [^\n]-из комплекта",
        "직업 세트 귀속 아이템을 만듭니다",
        "세트 [^\n]-귀속 아이템을 합성합니다",
        "适用于你职业的[^\n]-套装",
        "为你的职业合成[^\n]-套装",
    },
    lootSpecToken = {
        "für eure beutespezialisierung",
        "correspondant à votre spécialisation de butin",
        "para tu especialización de botín",
        "adequado à sua especialização de saque",
        "in base alla tua specializzazione per il bottino",
        "оответствующий вашей специализации для добычи",
        "전리품 획득 시 전문",
        "适用于你当前拾取专精",
    },
    transmog = {
        "sammelt die vorlagen ",
        "diese vorlage zur kriegsmeutensammlung hinzufügen",
        "vous collectionnez les apparences ",
        "ajoute cette apparence à votre collection",
        "reúne las apariencias ",
        "añade esta apariencia a la colección",
        "coleta as aparências ",
        "adiciona esta aparência à coleção",
        "ottieni gli aspetti ",
        "aggiungi questo aspetto alla collezione",
        "ает иллюзию внешнего вида",
        "олучить варианты внешнего вида",
        "эту иллюзию для трансмогрификации",
        "형상을 획득합니다",
        "형상을 수집합니다",
        "형상을 전투부대 수집품에 추가",
        "收集[^\n]-外观",
        "将此外观添加到你的战团收藏",
    },
    houseChest = {
        "zu eurer haustruhe hinzu",
        "dans votre coffre de maison",
        "al cofre de tu casa",
        "no baú da sua casa",
        "al tuo forziere della casa",
        "в домашний сундук",
        "집 보관함에 추가합니다",
        "添加到你的住宅收纳箱",
    },
    gutAndClean = {
        "nehmt (%d+) [^\n]- aus und säubert",
        "ouvrir et vider (%d+) ",
        "destripa y limpia (%d+) ",
        "estripar e limpar (%d+) ",
        "sventri e pulisci (%d+) ",
        "азделать (%d+) ",
        "(%d+)마리의 내장을 발라내고",
        "宰杀并清洁(%d+)",
    },
    processing = {
        -- Gut one fish ("Gut the Shimmersiren").
        "weidet [^\n]- aus%.",
        "vous étripez ",
        "destripa a ",
        "permette di eviscerare ",
        "спороть живот ",
        "을 절단합니다%.",
        "宰杀", -- "宰杀并清洁5条" (gut and clean) is excluded by the caller.
        -- Salvage a fish ("Salvage what you can from the Rimefin Tuna").
        "so viel material, wie ihr könnt",
        "vous récupérez tout ce que vous pouvez",
        "recupera lo que puedas",
        "salva o que for possível",
        "recupera tutto il possibile",
        "ыбрать уцелевшие куски",
        "쓸 만한 부위를 챙깁니다",
        "尽可能进行回收",
        -- "Disenchant this item to produce ..." (Discarded Weapon).
        "entzaubert diesen gegenstand, um ",
        "senchantez cet objet pour obtenir",
        "desencanta este objeto para ",
        "desencanta este item para ",
        "disincanta quest[^\n]-oggetto per ",
        "аспыление предмета для получения",
        "이 아이템에서 마력을 추출하여",
        "分解这个物品可获得",
    },
    -- Each returns the skill name, then the skill it raises you to.
    skillIncrease = {
        "erhöht eure fertigkeit ([^\n]-) um %d+, bis zu einem maximum von (%d+)",
        "augmente la compétence en ([^\n]-) de %d+, jusqu[^\n]-un maximum de (%d+)",
        "aumenta %d+ p%. la habilidad en ([^\n]-), hasta un máximo de (%d+)",
        "aumenta em %d+ a perícia em ([^\n]-), até um máximo de (%d+)",
        "aumenta la competenza in ([^\n]-) di %d+, fino a un massimo di (%d+)",
        "овышает навык ([^\n]-) на %d+ вплоть до (%d+)",
        "효과: ([^\n]-) 숙련도가 %d+만큼 증가하며, 최대 한도는 (%d+)",
        "使([^\n]-)技能提高%d+点，最高可达(%d+)点",
    },
    garrisonResources = {
        "erhaltet %d[^\n]- garnisonsressourcen",
        "recevez %d[^\n]- ressources de fief",
        "obtienes %d[^\n]- recursos de la ciudadela",
        "ganha %d[^\n]- recursos da guarnição",
        "fornisce %d[^\n]- risorse per la guarnigione",
        "олучение %d[^\n]- ресурсов гарнизона",
        "%d+의 주둔지 자원을 얻습니다",
        "获得%d+点要塞资源",
    },
    navalEquipment = {
        "rüstet ein kriegsschiff mit ",
        "quipez un navire ",
        "equipa un barco con ",
        "equipa um navio com ",
        "equipaggia una nave con ",
        "снастить корабль ",
        "함선에 [^\n]-장착합니다",
        "为舰船装备",
    },
    followerUpgrade = {
        "erschafft eine ungewöhnliche, seltene oder epische [^\n]-verbesserung für ",
        "crée une amélioration d[^\n]-, rare ou épique",
        "crea una mejora de [^\n]- inusual, poco común o épica para un",
        "cria um aprimoramento de [^\n]- incomum, raro ou épico",
        "crea un incantamento per [^\n]- pregiato, raro o epico per un",
        "оздает необычное, редкое или эпическое улучшение для",
        "고급, 희귀, 또는 영웅 등급의 [^\n]-만들어냅니다",
        "制造一件优秀、精良或史诗品质的",
    },
    labyrinth = {
        "erhaltet dauerhaft [^\n]-labyrinth",
        "vous obtenez définitivement [^\n]-labyrinthe",
        "de forma permanente[^\n]-laberinto",
        "recebe permanentemente [^\n]-labirinto",
        "conferisce permanentemente [^\n]-labirinto",
        "навсегда получаете [^\n]-абиринт",
        "영구적으로 얻[^\n]-미궁",
        "永久获得[^\n]-迷宫",
    },
    -- Amounts can carry a thousands separator ("2.500", "2 500").
    reputation = {
        "gewährt %d[^\n]- ruf bei ",
        "erhöht euren ruf bei [^\n]- um %d",
        "augmente de %d[^\n]- la réputation auprès",
        "augmente votre réputation auprès [^\n]- de %d",
        "otorga %d[^\n]- de reputación con",
        "aumenta %d[^\n]- tu reputación con",
        "concede %d[^\n]- de reputação com",
        "aumenta em %d[^\n]- a reputação com",
        "aumenta di %d[^\n]- la reputazione con",
        "aumenta la reputazione con [^\n]- di %d",
        "лучшает отношение [^\n]- на %d",
        "에 대한 평판이 %d[^\n]-만큼 증가합니다",
        "中获得%d+点声望",
        "中的声望提高%d+点",
    },
    blingtronMessage = {
        "entschlüsselt die nachricht",
        "vous décodez le message",
        "vous décryptez le message",
        "descifra el mensaje",
        "decodifique a mensagem",
        "decifra a mensagem",
        "decodifica il messaggio",
        "ешифровать сообщение",
        "асшифровать сообщение",
        "내용을 판독합니다",
        "내용을 해독합니다",
        "破解信息",
        "解码讯息",
    },
    treats = {
        "sichert euch eure süßigkeiten",
        "vous récupérez vos sucreries",
        "recibe tus dulces",
        "reivindica suas balas",
        "riscatta i dolcetti",
        "абрать конфеты",
        "사탕을 챙깁니다",
        "领取你的糖果",
    },
    -- Each returns the number of items the combine needs.
    stackCombine = {
        "kombiniert (%d+) [^\n]-, um [^\n]- zu erschaffen",
        "vous combinez (%d+) [^\n]- pour créer",
        "combina (%d+) [^\n]- para crear",
        "combine (%d+) [^\n]- para criar",
        "combina (%d+) [^\n]- per creare",
        "бъединить (%d+) [^\n]-, чтобы создать",
        "(%d+)개를 결합해 ",
        "结合(%d+)个[^\n]-来创造",
    },
}

local HOUSING_CLASS_ID = Enum and Enum.ItemClass and Enum.ItemClass.Housing or 20
local HOUSING_DECOR_SUBCLASS_ID = 0

local function MatchesAnyPattern(text, patterns)
    for _, pattern in ipairs(patterns) do
        if string.find(text, pattern) then
            return true
        end
    end
    return false
end

local function MatchFirstPattern(text, patterns)
    for _, pattern in ipairs(patterns) do
        local first, second = string.match(text, pattern)
        if first then
            return first, second
        end
    end
end

local function HasUseText(text)
    -- Word boundary so "because:" or "house:" in flavour text is not a Use: line.
    return string.find(text, "%f[%a]use:") ~= nil
        or (localizedUsePrefix ~= nil and string.find(text, localizedUsePrefix, 1, true) ~= nil)
end

-- Action-specific phrases below are English. On other clients, item classes
-- whose only Use: action is learning or collecting the item (recipes, Curios)
-- fall back to the client's translated Use: prefix. English clients keep the
-- exact phrase checks, so this never applies to them.
local function HasTranslatedUseText(text)
    return localizedUsePrefix ~= nil and localizedUsePrefix ~= "use:"
        and string.find(text, localizedUsePrefix, 1, true) ~= nil
end

-- Drop colour, texture and link codes from lowercased tooltip text.
local function StripFormatting(text)
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|cn[^:|]*:", "")
    text = string.gsub(text, "|t[^|]*|t", "")
    text = string.gsub(text, "|a[^|]*|a", "")
    text = string.gsub(text, "|h[^|]*|h", "")
    return (string.gsub(text, "|[rhn]", ""))
end

-- The wording after the first Use: prefix that has any, or nil. A line with
-- only the prefix, or the prefix and formatting codes, has none yet.
local function GetUseWording(text)
    for line in string.gmatch(text, "[^\n]+") do
        line = StripFormatting(line)
        local _, last = string.find(line, "%f[%a]use:")
        if not last and localizedUsePrefix then
            _, last = string.find(line, localizedUsePrefix, 1, true)
        end
        local wording = last and string.match(line, "^%s*(.-)%s*$", last + 1)
        if wording and wording ~= "" then
            return wording
        end
    end
end

local function HasExactLine(text, line)
    if not line then
        return false
    end
    for candidate in string.gmatch(text, "[^\n]+") do
        if string.match(candidate, "^%s*(.-)%s*$") == line then
            return true
        end
    end
    return false
end

-- Some legacy quest turn-in materials have a complete Blizzard tooltip
-- consisting only of their name. They have no bag use/learn action and need
-- no delayed retries. Keep these exceptions exact: learnable Curios can also
-- initially return a name-only tooltip before their Use: line arrives.
local inertNameOnlyItemIDs = {
    [18945] = true, -- Dark Iron Residue (Thorium Brotherhood turn-in)
    [20858] = true, -- Stone Scarab
    [20859] = true, -- Gold Scarab
    [20860] = true, -- Silver Scarab
    [20861] = true, -- Bronze Scarab
    [20862] = true, -- Crystal Scarab
    [20863] = true, -- Clay Scarab
    [20864] = true, -- Bone Scarab
    [20865] = true, -- Ivory Scarab
}

local knownText = {
    "already known",
    "already collected",
    "you have collected this appearance",
    "you have collected all of the transmog looks",
}
if localizedKnown and localizedKnown ~= "already known" then
    knownText[#knownText + 1] = localizedKnown
end

local transmogText = {
    "use: collect the appearance",
    "use: collect the appearances",
    "use: adds this appearance",
    "use: add this appearance",
}

local function IsVisualEffectUnlock(text)
    return string.find(text, "use: learn to infuse ", 1, true) ~= nil
        and string.find(text, "unlocking additional visual effects", 1, true) ~= nil
end

local customizationItemTypes = {
    ["drakewatcher manuscript"] = true,
    ["airship schematic"] = true,
}

local function HasTooltipTypeLine(text, typeName)
    return string.find("\n" .. text .. "\n", "\n" .. typeName .. "\n", 1, true) ~= nil
end

-- Utility and Combat Curios are Consumable subclasses 10 and 11 (11.0.0),
-- shown as "Utility Curio" and "Combat Curio" on English clients.
local function IsCurioItemClass(context)
    if not context then
        return false
    end
    local itemClass = Enum and Enum.ItemClass
    local consumableClass = itemClass and itemClass.Consumable or 0
    local subclasses = Enum and Enum.ItemConsumableSubclass
    local utilityCurio = subclasses and subclasses.UtilityCurio or 10
    local combatCurio = subclasses and subclasses.CombatCurio or 11
    return context.classID == consumableClass
        and (context.subclassID == utilityCurio or context.subclassID == combatCurio)
end

local function IsCustomizationItem(context, text)
    local itemType = string.lower(context and context.itemType or "")
    local itemSubType = string.lower(context and context.itemSubType or "")
    if customizationItemTypes[itemType] or customizationItemTypes[itemSubType] then
        return true
    end
    return HasTooltipTypeLine(text, "drakewatcher manuscript")
        or HasTooltipTypeLine(text, "airship schematic")
end

local function IsCustomizationUnlock(text)
    -- Drakewatcher Manuscripts, Airship Schematics, Gob-Trotter parts, and
    -- other Rostrum of Transformation unlocks. Match the family, not one drake.
    return string.find(text, "use:%s+unlocks [^\n]-customization") ~= nil
        or string.find(text, "use:[^\n]*rostrum of transformation") ~= nil
        or MatchesAnyPattern(text, translated.customization)
end

local function IsDelverCosmeticUnlock(text)
    -- Sin'dorei Gravestone, Well Urned Rest, and other Delver's Headquarters
    -- options: "Use: Unlocks this Gravestone Cosmetic option at the ..."
    return string.find(text, "use:%s+unlocks this [^\n]-cosmetic option") ~= nil
        or MatchesAnyPattern(text, translated.delverCosmetic)
end

local function IsDelveBotUpgrade(text)
    -- Miscellaneous Airship Schematic whose left-side type line is
    -- "Airship Schematic", but whose action is a toy update rather than a
    -- Rostrum unlock. The Midnight software chip has this Use line and no
    -- spell, so IsUsableItem stays false while clicking still consumes it.
    return string.find(text, "use:%s+update your delve%-o%-bot") ~= nil
        or MatchesAnyPattern(text, translated.delveBot)
end

local function IsPepeCostumeUnlock(text)
    return string.find(text, "use:%s+when summoned, pepe will sometimes be dressed") ~= nil
        or MatchesAnyPattern(text, translated.pepe)
end

local function IsWeaponIllusionUnlock(text)
    -- Illusion: Mongoose and the rest of the weapon-enchantment collection.
    return string.find(text, "use: collect the weapon enchantment appearance", 1, true) ~= nil
        or MatchesAnyPattern(text, translated.weaponIllusion)
end

local function IsTierTokenAction(text)
    -- Legacy: "Use: Create a class set item appropriate for your loot specialization"
    -- 12.1: "Use: Create a soulbound set leg item appropriate for your class."
    -- Warlords: "Use: Create a soulbound Tier 17 item appropriate for your class."
    return string.find(text,
        "use:%s+create a [^\n]-%f[%a]set%f[%A] [^\n]-item appropriate for your") ~= nil
        or string.find(text,
            "use:%s+create a [^\n]-%f[%a]tier%s+%d+%s+[^\n]-item appropriate for your") ~= nil
        -- Midnight Nullcores: "Use: Synthesize a soulbound set shoulder item
        -- appropriate for your class."
        or string.find(text,
            "use:%s+synthesize a [^\n]-%f[%a]set%f[%A] [^\n]-item appropriate for your") ~= nil
        or MatchesAnyPattern(text, translated.tierToken)
end

local function IsLootSpecGearToken(text)
    -- Baleful Armament, Timeless tokens, Munificent Trinket, and other
    -- catch-up tokens. The client may append the current spec:
    -- "Use: Create a soulbound item appropriate for your loot specialization (Fury)."
    return string.find(text,
        "use:%s+create a soulbound item appropriate for your loot specialization") ~= nil
        or MatchesAnyPattern(text, translated.lootSpecToken)
end

local decorText = {
    "use: add this decor",
    "use: adds this decor",
    "decor to your collection",
}

local recipeText = {
    "use: teaches you how to",
    "use: permanently teaches you",
}

local companionText = {
    "use: teaches you how to summon and dismiss this companion",
}

local curioText = {
    "use: add this curio to your companion's collection",
    "use: adds this curio to your companion's collection",
}

local function IsProfessionKnowledgeItem(text)
    return string.find(text,
        "use:%s+study to increase your [^\n]- knowledge by %d+") ~= nil
        or MatchesAnyPattern(text, translated.knowledge)
end

local function GetBulkFishProcessingMinimum(text)
    return tonumber(string.match(text, "use:%s+gut and clean%s+(%d+)%s+")
        or MatchFirstPattern(text, translated.gutAndClean))
end

local combineNumberWords = {
    two = 2,
    three = 3,
    four = 4,
    five = 5,
    six = 6,
    seven = 7,
    eight = 8,
    nine = 9,
    ten = 10,
    twelve = 12,
    fifteen = 15,
    twenty = 20,
    fifty = 50,
    hundred = 100,
}

local function GetStackCombineMinimum(text)
    local amount = string.match(text,
        "use:%s+combine%s+([%w]+)%s+[^\n]-to create")
        or string.match(text, "use:%s+combine%s+([%w]+)%s+[^\n]-to obtain")
    amount = amount or MatchFirstPattern(text, translated.stackCombine)
    local minimum = tonumber(amount) or combineNumberWords[amount]
    if minimum and minimum >= 2 then
        return minimum
    end
end

-- "Use: Combine a Bundle of Herbs, Sinew Thread, and Ceremonial Flint and
-- Tinder to create Prepared Incense." Returns the raw ingredient list for a
-- combine of distinct named items; quantity-based stacks are handled above.
local function GetNamedCombineList(text)
    return string.match(text, "use:%s+combine%s+([^\n]-)%s+to%s+create%s")
        or string.match(text, "use:%s+combine%s+([^\n]-)%s+to%s+obtain%s")
        or string.match(text, "use:%s+combine%s+([^\n]-)%s+to%s+make%s")
end

local function TrimIngredient(part)
    part = string.match(part, "^%s*(.-)%s*$")
    part = string.gsub(part, "^and%s+", "")
    for _, article in ipairs({ "a ", "an ", "the " }) do
        if string.sub(part, 1, #article) == article then
            part = string.sub(part, #article + 1)
            break
        end
    end
    return part
end

-- Item names can contain "and" ("Ceremonial Flint and Tinder"), so a part
-- that is not a carried item name is tried at each " and " split instead.
local function MatchIngredientPart(part, carried, found)
    part = TrimIngredient(part)
    if part == "" then
        return false
    end
    if carried[part] then
        found[#found + 1] = part
        return true
    end
    local start = 1
    while true do
        local first, last = string.find(part, "%s+and%s+", start)
        if not first then
            return false
        end
        local mark = #found
        if MatchIngredientPart(string.sub(part, 1, first - 1), carried, found)
            and MatchIngredientPart(string.sub(part, last + 1), carried, found) then
            return true
        end
        for index = #found, mark + 1, -1 do
            found[index] = nil
        end
        start = last + 1
    end
end

-- True when every distinct item named by the combine action is carried,
-- including this item itself.
local function HasAllNamedCombineParts(list, ownName, carried)
    if string.find(list, "%f[%a]or%f[%A]") or string.find(list, "%d") then
        return false
    end
    local found = {}
    for part in string.gmatch(list, "[^,]+") do
        if not MatchIngredientPart(part, carried, found) then
            return false
        end
    end
    if #found < 2 then
        return false
    end
    ownName = string.lower(ownName or "")
    for _, name in ipairs(found) do
        if name == ownName then
            return true
        end
    end
    return false
end

-- "Use: Join together the Lower, Middle and Upper Map Fragments." Returns the
-- list after "join together", without its closing full stop.
local function GetJoinList(text)
    local list = string.match(text, "use:%s+join%s+together%s+([^\n]+)")
    if not list then
        return nil
    end
    list = string.gsub(list, "%s*%.%s*$", "")
    return list ~= "" and list or nil
end

local function SplitJoinParts(list)
    local parts = {}
    list = string.gsub(list, ",?%s+and%s+", ",")
    for part in string.gmatch(list, "[^,]+") do
        part = TrimIngredient(part)
        if part ~= "" then
            parts[#parts + 1] = part
        end
    end
    return parts
end

-- A join names each piece in full ("the Left Rune Shard and the Right Rune
-- Shard"), or lists the words that differ before one shared plural noun
-- ("the Lower, Middle and Upper Map Fragments" means Lower Map Fragment,
-- Middle Map Fragment and Upper Map Fragment). True when every piece,
-- including this item, is carried.
local function HasAllJoinParts(list, ownName, carried)
    if string.find(list, "%f[%a]or%f[%A]") or string.find(list, "%d") then
        return false
    end
    if HasAllNamedCombineParts(list, ownName, carried) then
        return true
    end

    local parts = SplitJoinParts(list)
    if #parts < 2 then
        return false
    end
    ownName = string.lower(ownName or "")
    local words = {}
    for word in string.gmatch(parts[#parts], "%S+") do
        words[#words + 1] = word
    end
    for split = 1, #words - 1 do
        local lastQualifier = table.concat(words, " ", 1, split)
        local noun = table.concat(words, " ", split + 1)
        local singular = string.gsub(noun, "s$", "")
        local singularES = string.gsub(noun, "es$", "")
        for _, form in ipairs({ noun, singular, singularES }) do
            local allCarried, includesSelf = true, false
            for index = 1, #parts do
                local qualifier = index == #parts and lastQualifier or parts[index]
                local name = qualifier .. " " .. form
                if not carried[name] then
                    allCarried = false
                    break
                end
                includesSelf = includesSelf or name == ownName
            end
            if allCarried and includesSelf then
                return true
            end
        end
    end
    return false
end

function addon:GetCarriedItemNames()
    local names = {}
    for itemID in pairs(self.itemTotals or {}) do
        local name = GetItemInfo(itemID)
        if type(name) == "string" then
            names[string.lower(name)] = true
        end
    end
    return names
end

-- WoW: Forever Waylaid crates: "Use: Fill the crate with any bundle from the
-- following list:" then one "- 40 Linen Cloth" line per bundle. Returns the
-- bundles as { count = N, name = "linen cloth" } or nil.
local function GetFillBundleOptions(text)
    local listEnd = select(2, string.find(text,
        "use:%s+fill%s[^\n]-%sbundle%s[^\n]-following%s+list:?[^\n]*"))
    if not listEnd then
        return nil
    end
    local options = {}
    for line in string.gmatch(string.sub(text, listEnd + 1), "[^\n]+") do
        local count, name = string.match(line, "^%s*[%-%*\226\128\162]+%s*(%d+)x?%s+(.-)%s*$")
        if not count then
            if #options > 0 or not string.match(line, "^%s*$") then
                break
            end
        else
            options[#options + 1] = { count = tonumber(count), name = name }
        end
    end
    if #options > 0 then
        return options
    end
end

function addon:GetCarriedItemCountsByName()
    local counts = {}
    for itemID, total in pairs(self.itemTotals or {}) do
        local name = GetItemInfo(itemID)
        if type(name) == "string" then
            name = string.lower(name)
            counts[name] = (counts[name] or 0) + (tonumber(total) or 0)
        end
    end
    return counts
end

local function HasAnyFillBundle(options, counts)
    for _, option in ipairs(options) do
        if (counts[option.name] or 0) >= option.count then
            return true
        end
    end
    return false
end

local function IsSingleItemProfessionProcessingAction(text)
    -- Keep this deliberately narrower than a generic "Use:" detector. The
    -- "gut and clean N" family has a separate count-aware path below.
    -- "Disenchant this item to produce ..." is a bag-item processing action,
    -- not the Enchanting profession spell used on gear.
    local lines = "\n" .. text
    return string.find(lines, "\n%s*use:%s+gut%s+the%s+") ~= nil
        or string.find(lines, "\n%s*use:%s+salvage%s+") ~= nil
        or string.find(lines, "\n%s*use:%s+disenchant this item to produce") ~= nil
        or (MatchesAnyPattern(text, translated.processing)
            and not GetBulkFishProcessingMinimum(text))
end

local function GetPermanentSkillIncrease(text)
    local skillName, maximum = string.match(text,
        "use:%s+increases?%s+([^\n]-)%s+skill%s+by%s+%d+.-up to a max of%s+(%d+)")
    if not skillName then
        -- WoW: Forever books: "Use: Increases your Skinning skill by 2. Cannot
        -- raise Skinning skill over 15." A timed buff never has the cap line.
        skillName, maximum = string.match(text,
            "use:%s+increases?%s+[^\n]-skill%s+by%s+%d+[^\n]-cannot raise%s+([^\n]-)%s+skill%s+over%s+(%d+)")
    end
    if not skillName then
        skillName, maximum = MatchFirstPattern(text, translated.skillIncrease)
    end
    if skillName then
        skillName = string.gsub(skillName, "^your%s+", "")
    end
    return skillName, tonumber(maximum)
end

-- Forever books also teach the profession, but only while a primary
-- profession slot is free: "You will learn Skinning if it is not already
-- trained and you do not already know two other professions."
local function NeedsFreeProfessionSlot(text)
    return string.find(text, "you do not already know two other professions", 1, true) ~= nil
end

local function GetGarrisonActionReason(text, context)
    -- Draenor caches, turn-in rewards, and similar consumables commonly use
    -- "Use: Gain 25 Garrison Resources." Detect the action, not individual IDs.
    -- Keep the match on a Use: line; flavour text alone is not actionable.
    if string.find(text, "use:%s+gain%s+%d[%d,%.]*%s+garrison resources%f[%A]")
        or MatchesAnyPattern(text, translated.garrisonResources) then
        return "Garrison Resources — click to collect"
    end
    local itemSubType = string.lower(context and context.itemSubType or "")
    if itemSubType == "naval equipment"
        or string.find(text, "use:%s+equip a ship with")
        or MatchesAnyPattern(text, translated.navalEquipment) then
        return "Naval equipment — click to equip a ship"
    end
    if string.find(text, "use:%s+unlocks the ability to build")
        or string.find(text, "use:%s+unlocks the [^\n]- ship type") then
        return "Shipyard blueprint — click to learn"
    end
    if string.find(text, "use:%s+provides the plans needed to")
        or string.find(text, "use:%s+provides the plans to build")
        or string.find(text, "use:%s+teaches the blueprints needed") then
        return "Garrison blueprint — click to learn"
    end
    if string.find(text, "use:%s+increases? a [^\n]-follower")
        or string.find(text, "use:%s+increases? the item level of a [^\n]-follower")
        or string.find(text, "use:%s+instantly upgrade a follower")
        or string.find(text, "use:%s+create an uncommon, rare or epic follower")
        or MatchesAnyPattern(text, translated.followerUpgrade) then
        return "Follower upgrade — click to apply"
    end
end

local function GetLabyrinthActionReason(text)
    -- Permanent Loa powers have a real collection Use: action and a Labyrinth
    -- description. Match their tooltip wording, not a growing list of IDs.
    if string.find(text, "use:%s+permanently gain%s+[^\n]-labyrinth")
        or MatchesAnyPattern(text, translated.labyrinth) then
        return "Labyrinth power — click to unlock"
    end
end

local function IsReputationGrantAction(text)
    -- The client inserts a thousands separator, so "1000" appears as "1,000"
    -- or "2.500". The amount stays on the Use: line.
    local amount = "%d[%d,%.]*"
    return string.find(text, "use:%s+grants?%s+" .. amount .. "%s+reputation with") ~= nil
        or string.find(text, "use:%s+awards?%s+" .. amount .. "%s+reputation with") ~= nil
        or string.find(text, "use:%s+increases?%s+your%s+[^\n]-reputation%s+by%s+" .. amount) ~= nil
        or string.find(text, "use:%s+increases?%s+reputation%s+with%s+[^\n]-%sby%s+" .. amount) ~= nil
        or string.find(text, "use:%s+increases?%s+your%s+reputation with") ~= nil
        or MatchesAnyPattern(text, translated.reputation)
end

local function IsQuestStartAction(text)
    -- Blizzard's yellow "This Item Begins a Quest" line, or an explicit use
    -- action. Turn-in quest items do not carry either phrase.
    return string.find(text, "this item begins a quest", 1, true) ~= nil
        or (localizedStartsQuest ~= nil and string.find(text, localizedStartsQuest, 1, true) ~= nil)
        or string.find(text, "use:%s+[^\n]*begins? a quest") ~= nil
        or string.find(text, "use:%s+[^\n]*starts? a quest") ~= nil
end

local function IsCompletedQuestTooltip(text)
    -- Finished starters such as Direbrew's Dire Brew keep the begins-a-quest
    -- line and add a separate "Quest completed" status line.
    return string.find("\n" .. text .. "\n", "\nquest completed%f[%A]") ~= nil
end

local function QuestIsTaken(questID)
    questID = tonumber(questID)
    if not (questID and questID > 0 and C_QuestLog) then
        return false
    end
    if C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(questID) == true then
        return true
    end
    if C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(questID) == true then
        return true
    end
    return false
end

local function ContainerStartQuest(context)
    if not (context and C_Container and C_Container.GetContainerItemQuestInfo
        and context.bag ~= nil and context.slot ~= nil) then
        return nil
    end
    -- Retail returns one ItemQuestInfo table. Older callers returned
    -- isQuestItem, questID, isActive.
    local ok, info, questID, isActive = pcall(C_Container.GetContainerItemQuestInfo, context.bag, context.slot)
    if not ok or info == nil then
        return nil
    end
    if type(info) ~= "table" then
        info = { questID = questID, isActive = isActive }
    end
    return info
end

local function IsStartQuestUnavailable(context)
    local info = ContainerStartQuest(context)
    if info and (info.isActive == true or info.isActive == 1 or QuestIsTaken(info.questID)) then
        return true
    end

    local snapshot = addon:GetTooltipSnapshot(context)
    local questIDs = snapshot and snapshot.questIDs
    if not questIDs then
        return false
    end
    for index = 1, #questIDs do
        if QuestIsTaken(questIDs[index]) then
            return true
        end
    end
    return false
end

local function HasReachedProfessionCap(skillName, maximum)
    if not (skillName and maximum and GetProfessions and GetProfessionInfo) then
        return false
    end

    local professionIndices = { GetProfessions() }
    for position = 1, 6 do
        local professionIndex = professionIndices[position]
        if professionIndex then
            local professionName, _, skillLevel = GetProfessionInfo(professionIndex)
            professionName = string.lower(professionName or "")
            if professionName ~= "" and string.find(skillName, professionName, 1, true)
                and (tonumber(skillLevel) or 0) >= maximum then
                return true
            end
        end
    end

    return false
end

local function KnowsProfession(skillName)
    if not (skillName and GetProfessions and GetProfessionInfo) then
        return true
    end
    local professionIndices = { GetProfessions() }
    for position = 1, 6 do
        local professionIndex = professionIndices[position]
        if professionIndex then
            local professionName = string.lower(GetProfessionInfo(professionIndex) or "")
            if professionName ~= "" and string.find(skillName, professionName, 1, true) then
                return true
            end
        end
    end
    return false
end

local function HasFreePrimaryProfessionSlot()
    if not GetProfessions then
        return true
    end
    local primary, secondary = GetProfessions()
    return not (primary and secondary)
end

local function IsRightClickOpen(text)
    -- Blizzard's ITEM_OPENABLE line. Loot-Filled Pumpkins, Loot-Stuffed
    -- Pumpkins, Crudely Wrapped Gifts, and the old Treat Bag use it instead
    -- of a Use: line. The angle brackets are part of that global string.
    return string.find(text, "<right click to open>", 1, true) ~= nil
        or (localizedOpenable ~= nil and string.find(text, localizedOpenable, 1, true) ~= nil)
end

local function IsTreatClaimAction(text)
    -- Handful of Treats: "Use: Claim your treats." The spell opens the bag,
    -- but the line does not say "open".
    return string.find(text, "use:%s+claim your treats%f[%A]") ~= nil
        or MatchesAnyPattern(text, translated.treats)
end

local function IsOpenAction(text)
    -- Require a non-letter after "open" so "Use: Opens a portal" is excluded.
    return string.find(text, "use:%s+open%f[%A]") ~= nil
        or IsRightClickOpen(text)
end

local function IsBlingtronMessageAction(text)
    -- Gift-package scraps such as Encoded Message ("Use: Decode the message.")
    -- and Encrypted Message ("Use: Decrypt the message."). Using one consumes
    -- it and creates a collectible decoded or decrypted message.
    return string.find(text, "use:%s+decode the message%f[%A]") ~= nil
        or string.find(text, "use:%s+decrypt the message%f[%A]") ~= nil
        or MatchesAnyPattern(text, translated.blingtronMessage)
end

local function IsSealedWritAction(text)
    -- WoW: Forever sealed writs such as Sealed Journeyman's Writ: "Use: Tear
    -- open the envelope to reveal the writ." Using one consumes it and gives
    -- a crafting order. "open" is not the first word, so IsOpenAction misses it.
    return string.find(text, "use:%s+tear%s+open%s+the%s+envelope%f[%A]") ~= nil
end

-- WoW: Forever quest bundles such as Wood Bundle: "Use: Fletch to create
-- Makeshift Stickin' Spears." One verb, then "to create": using the item makes
-- something new in the bags. "Combine ... to create" has its own count-aware
-- paths, and "Used to create ..." describes a tool, not an action.
local function IsCreateItemAction(text)
    local verb = string.match("\n" .. text, "\n%s*use:%s+(%a+)%s+to%s+create%s")
    return verb ~= nil and verb ~= "combine" and verb ~= "used"
end

local function ContainsAny(text, needles)
    for _, needle in ipairs(needles) do
        if string.find(text, needle, 1, true) then
            return true
        end
    end
    return false
end

-- How the knowledge action starts on each client, lowercased the way
-- string.lower does it (ASCII only). Used only to notice a cut-off action.
local knowledgeOpenings = {
    "study to increase your ",
    "studieren, um euer ",
    "vous étudiez afin d",
    "estudia",
    "estuda para aumentar ",
    "da studiare per aumentare ",
    "Изучить, повышая ваше знание ",
    "연구합니다. ",
    "研究以使你的",
}

-- True for a known knowledge action that stops partway: either inside its
-- opening words, or after them without the full stop that ends the sentence.
-- Any other wording counts as loaded, so an unrecognised translation is final.
local function IsCutOffKnowledgeAction(wording)
    for _, opening in ipairs(knowledgeOpenings) do
        if string.sub(opening, 1, #wording) == wording then
            return true
        end
        if string.sub(wording, 1, #opening) == opening then
            -- Spanish abbreviates points inside the sentence: "aumentar 2 p. tu".
            return string.find(wording, " p%.$") ~= nil
                or string.find(wording, "%.$") == nil and string.find(wording, "。$") == nil
        end
    end
    return false
end

-- Profession knowledge can show its name, binding and requirement lines before
-- its action loads (#26). Only listed item IDs wait for it. A red requirement
-- hides the item whatever the action says, and a skill change rereads it.
local function IsWaitingForKnowledgeUse(self, itemID, text, unmetRequirement)
    if not (self.KnowledgeRetryItemIDs and self.KnowledgeRetryItemIDs[itemID])
        or unmetRequirement or IsProfessionKnowledgeItem(text) or ContainsAny(text, knownText) then
        return false
    end
    local wording = GetUseWording(text)
    return wording == nil or IsCutOffKnowledgeAction(wording)
end

-- Arsenals such as Weapons of the Lightforged: "Use: Collect the Lightforged
-- weapon appearances."
local function IsAppearanceCollectAction(text)
    return ContainsAny(text, transmogText)
        or string.find(text, "use:%s+collect the [^\n]-appearances%f[%A]") ~= nil
        or MatchesAnyPattern(text, translated.transmog)
end

local function IsLocked(text)
    -- Blizzard's LOCKED status is a line of its own. Matching the word anywhere
    -- would also hide items whose name or flavour text mentions "locked".
    return string.find(text, "requires lockpicking", 1, true) ~= nil
        or string.find("\n" .. text .. "\n", "\n%s*locked%s*\n") ~= nil
        or HasExactLine(text, localizedLocked)
end

local function IsItemUsable(itemID)
    local usabilityCheck = C_Item and C_Item.IsUsableItem or _G.IsUsableItem
    if not usabilityCheck then
        return true
    end

    local ok, usable = pcall(usabilityCheck, itemID)
    if not ok then
        return true
    end

    -- Only an explicit false should hide an item. A nil result can be
    -- temporary while Blizzard finishes loading item data.
    return usable ~= false
end

local function IsRestrictionText(text)
    if type(text) ~= "string" then
        return false
    end

    text = string.lower(text)
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    text = string.match(text, "^%s*(.-)%s*$") or ""
    if string.find(text, "^requires[%s:]") or string.find(text, "^classes[%s:]") then
        return true
    end
    for index = 1, #localizedRestrictionPatterns do
        if string.find(text, localizedRestrictionPatterns[index]) then
            return true
        end
    end
    return false
end

local function GetColorRGB(color)
    if type(color) ~= "table" then
        return nil
    end

    if type(color.GetRGB) == "function" then
        local ok, red, green, blue = pcall(color.GetRGB, color)
        if ok then
            return tonumber(red), tonumber(green), tonumber(blue)
        end
    end

    return tonumber(color.r), tonumber(color.g), tonumber(color.b)
end

local function IsFailureColor(color)
    local red, green, blue = GetColorRGB(color)
    return red and green and blue
        and red >= 0.75
        and green <= 0.4
        and blue <= 0.4
        and red > green * 1.5
        and red > blue * 1.5
end

local function FontStringHasFailedRequirement(fontString)
    if not (fontString and fontString.GetText and fontString.GetTextColor) then
        return false
    end

    local text = fontString:GetText()
    if not IsRestrictionText(text) then
        return false
    end

    local red, green, blue = fontString:GetTextColor()
    return IsFailureColor({ r = red, g = green, b = blue })
end

local function AppendTooltipValue(parts, value)
    if type(value) == "string" and value ~= "" then
        parts[#parts + 1] = value
    elseif type(value) == "table" then
        for _, nested in pairs(value) do
            AppendTooltipValue(parts, nested)
        end
    end
end

local function CollectRestrictionState(text, color, state)
    if not IsRestrictionText(text) then
        return
    end
    state.sawRestrictionText = true
    if color ~= nil then
        state.sawRestrictionColor = true
        if IsFailureColor(color) then
            state.unmetRequirement = true
        end
    end
end

local function EnsureScanTooltip(self)
    if not (CreateFrame and UIParent) then
        return nil
    end
    if not self.scanTooltip then
        self.scanTooltip = CreateFrame("GameTooltip", "ItemFYIScanTooltip", UIParent, "GameTooltipTemplate")
    end
    -- Hide() and some Set methods clear the owner; restore it before each scan.
    self.scanTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    return self.scanTooltip
end

local PET_CAGE_ITEM_ID = 82800

local function SpeciesFromBattlePetLink(value)
    if type(value) ~= "string" then
        return nil
    end
    return tonumber(value:match("battlepet:(%d+)"))
end

local function SpeciesFromTooltipArgs(args)
    if type(args) ~= "table" then
        return nil
    end
    for _, arg in pairs(args) do
        if type(arg) == "table" and arg.field == "battlePetSpeciesID" then
            return tonumber(arg.intVal or arg.floatVal or arg.stringVal)
        end
    end
end

local function NoteQuestID(questIDs, seen, value)
    value = tonumber(value)
    if not (value and value > 0) or seen[value] then
        return
    end
    seen[value] = true
    questIDs[#questIDs + 1] = value
end

local function NoteQuestLine(line, questIDs, seen)
    if type(line) ~= "table" then
        return
    end
    local lineTypes = Enum and Enum.TooltipDataLineType
    local questTitle = lineTypes and lineTypes.QuestTitle or 17
    local nestedBlock = lineTypes and lineTypes.NestedBlock or 19
    local questTooltip = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Quest or 23
    if line.type == questTitle then
        NoteQuestID(questIDs, seen, line.id)
        NoteQuestID(questIDs, seen, line.tooltipID)
    elseif line.type == nestedBlock and line.tooltipType == questTooltip then
        NoteQuestID(questIDs, seen, line.tooltipID or line.id)
    end
end

local function SurfaceTooltipData(tooltip)
    -- SurfaceArgs flattened TooltipData.args onto named fields. It became a
    -- no-op in Dragonflight and was removed in 11.0.2; call it only if present.
    if not (tooltip and TooltipUtil and type(TooltipUtil.SurfaceArgs) == "function") then
        return
    end
    pcall(TooltipUtil.SurfaceArgs, tooltip)
    if tooltip.lines then
        for _, line in ipairs(tooltip.lines) do
            pcall(TooltipUtil.SurfaceArgs, line)
        end
    end
end

local function IsBattlePetTooltipType(tooltipType)
    local types = Enum and Enum.TooltipDataType
    return types ~= nil and (tooltipType == types.BattlePet or tooltipType == types.CompanionPet)
end

local function IsCompanionPetItem(context)
    if tonumber(context.itemID) == PET_CAGE_ITEM_ID then
        return true
    end

    local itemClass = Enum and Enum.ItemClass
    local companionSubclass = Enum and Enum.ItemMiscellaneousSubclass
        and Enum.ItemMiscellaneousSubclass.CompanionPet
    if itemClass then
        if itemClass.Battlepet and context.classID == itemClass.Battlepet then
            return true
        end
        if itemClass.Miscellaneous and companionSubclass
            and context.classID == itemClass.Miscellaneous
            and context.subclassID == companionSubclass then
            return true
        end
    end

    local subType = string.lower(context.itemSubType or "")
    return subType == "companion pets" or subType == "companion pet"
end

local function GetBattlePetSpeciesIDFromTooltip(tooltip)
    if type(tooltip) ~= "table" then
        return nil
    end

    local speciesID = tonumber(tooltip.battlePetSpeciesID)
    if not speciesID and type(tooltip.battlePet) == "table" then
        speciesID = tonumber(tooltip.battlePet.speciesID)
    end
    return speciesID
        or SpeciesFromBattlePetLink(tooltip.hyperlink)
        or SpeciesFromBattlePetLink(tooltip.battlePetLink)
        or SpeciesFromTooltipArgs(tooltip.args)
end

local function GetBattlePetSpeciesID(context, tooltip)
    local speciesID = GetBattlePetSpeciesIDFromTooltip(tooltip)
        or SpeciesFromBattlePetLink(context and context.link)
    if speciesID then
        return speciesID
    end

    if C_PetJournal and C_PetJournal.GetPetInfoByItemID and context and context.itemID then
        -- This legacy API returns the pet name first and speciesID thirteenth.
        -- Extra parentheses keep Lua 5.1 from calling tonumber with no argument.
        -- GetPetInfoByItemID errors if given an item link instead of an ID.
        local ok, resolved = pcall(function()
            return tonumber((select(13, C_PetJournal.GetPetInfoByItemID(context.itemID))))
        end)
        if ok then
            return resolved
        end
    end
end

local function SlotCacheKey(bag, slot)
    return tostring(bag) .. ":" .. tostring(slot)
end

local function DefaultMetrics()
    return {
        slotsInspected = 0,
        slotsChanged = 0,
        tooltipSnapshots = 0,
        incompleteTooltipReads = 0,
        tooltipRetriesScheduled = 0,
        tooltipRetriesRun = 0,
        itemsClassified = 0,
        workTicks = 0,
        maxWorkPerTick = 0,
        fallbackTooltips = 0,
        maxTickMs = 0,
        totalTickMs = 0,
    }
end

function addon:ResetMetrics()
    self.metrics = DefaultMetrics()
end

function addon:GetMetrics()
    return self.metrics or DefaultMetrics()
end

function addon:NoteMetric(name, amount)
    if not self.metrics then
        self.metrics = DefaultMetrics()
    end
    self.metrics[name] = (self.metrics[name] or 0) + (amount or 1)
end

function addon:InvalidateScanCache()
    self.scanCache = {}
end

function addon:InvalidateScanCacheForItem(itemID)
    if not (self.scanCache and itemID) then
        return
    end
    for key, entry in pairs(self.scanCache) do
        if entry.itemID == itemID then
            self.scanCache[key] = nil
        end
    end
end

function addon:GetSlotTooltipCache(context)
    local cache = self.scanCache
    if not cache or not context then
        return
    end
    local entry = cache[SlotCacheKey(context.bag, context.slot)]
    if not entry then
        return
    end
    if entry.itemID == context.itemID and entry.link == context.link
        and entry.stackCount == context.stackCount then
        return entry.snapshot
    end
end

function addon:SetSlotTooltipCache(context, snapshot)
    if not context or not snapshot or snapshot.complete == false then
        return
    end
    self.scanCache = self.scanCache or {}
    local key = SlotCacheKey(context.bag, context.slot)
    local entry = self.scanCache[key] or {}
    entry.itemID = context.itemID
    entry.link = context.link
    entry.stackCount = context.stackCount
    entry.snapshot = snapshot
    self.scanCache[key] = entry
end

function addon:IsTooltipSnapshotComplete(snapshot)
    return snapshot and snapshot.complete ~= false
end

function addon:GetTooltipSnapshot(context)
    if context.tooltipSnapshot then
        return context.tooltipSnapshot
    end

    local cached = self.useScanCache and self:GetSlotTooltipCache(context)
    if cached and cached.complete ~= false then
        context.tooltipSnapshot = cached
        return cached
    end

    self:NoteMetric("tooltipSnapshots")

    local parts = {}
    local state = {
        unmetRequirement = false,
        sawRestrictionText = false,
        sawRestrictionColor = false,
    }
    local battlePetSpeciesID
    local questIDs = {}
    local seenQuestIDs = {}
    local skipCompanionScan = IsCompanionPetItem(context)
    local tooltipReadFailed = false

    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local ok, tooltip = pcall(C_TooltipInfo.GetBagItem, context.bag, context.slot)
        if not ok then
            tooltipReadFailed = true
        elseif tooltip then
            SurfaceTooltipData(tooltip)
            skipCompanionScan = skipCompanionScan or IsBattlePetTooltipType(tooltip.type)
            battlePetSpeciesID = GetBattlePetSpeciesIDFromTooltip(tooltip)
                or SpeciesFromBattlePetLink(context.link)
            if tooltip.lines then
                for _, line in ipairs(tooltip.lines) do
                    AppendTooltipValue(parts, line.leftText)
                    AppendTooltipValue(parts, line.rightText)
                    AppendTooltipValue(parts, line.text)
                    AppendTooltipValue(parts, line.args)
                    NoteQuestLine(line, questIDs, seenQuestIDs)
                    CollectRestrictionState(line.leftText, line.leftColor, state)
                    CollectRestrictionState(line.rightText, line.rightColor, state)
                    CollectRestrictionState(line.text, line.color or line.leftColor, state)
                end
            end
        else
            tooltipReadFailed = true
        end
    end

    local needScanForText = #parts == 0
    local needScanForColor = state.sawRestrictionText and not state.sawRestrictionColor
        and not state.unmetRequirement
    -- SetBagItem on a battle pet calls BattlePetToolTip_Show, which copies
    -- GameTooltip:GetPoint(1). That point does not exist after a reload until
    -- the player has hovered something, and BugSack reports the SetPoint error.
    if needScanForText or needScanForColor then
        battlePetSpeciesID = battlePetSpeciesID or GetBattlePetSpeciesID(context)
    end
    if (needScanForText or needScanForColor) and not battlePetSpeciesID and not skipCompanionScan then
        local scanTooltip = EnsureScanTooltip(self)
        if scanTooltip then
            self:NoteMetric("fallbackTooltips")
            local companionShown = BattlePetTooltip and BattlePetTooltip.IsShown
                and BattlePetTooltip:IsShown()
            scanTooltip:ClearLines()
            pcall(scanTooltip.SetBagItem, scanTooltip, context.bag, context.slot)
            if not companionShown and self.HideCompanionTooltips then
                self:HideCompanionTooltips()
            end
            local tooltipName = scanTooltip:GetName()
            for lineNumber = 1, scanTooltip:NumLines() do
                local left = _G[tooltipName .. "TextLeft" .. lineNumber]
                local right = _G[tooltipName .. "TextRight" .. lineNumber]
                if needScanForText then
                    AppendTooltipValue(parts, left and left:GetText())
                    AppendTooltipValue(parts, right and right:GetText())
                end
                if FontStringHasFailedRequirement(left) or FontStringHasFailedRequirement(right) then
                    state.unmetRequirement = true
                end
            end
        end
    end

    -- French and other clients put a no-break space (U+00A0, U+202F)
    -- between a number and its noun: "10 verroteries". Patterns use spaces.
    local text = string.lower(table.concat(parts, "\n"))
    text = string.gsub(string.gsub(text, "\194\160", " "), "\226\128\175", " ")
    local hasUseText = HasUseText(text)
    local missingRestrictionColor = state.sawRestrictionText and not state.sawRestrictionColor
        and not state.unmetRequirement
    -- A fully loaded item can legitimately have NO Use: line: crafting
    -- reagents, equipment, ordinary materials, etc. Treating all such items
    -- as incomplete made each of them retry several times after every reload.
    -- Keep retrying genuinely suspicious short/name-only tooltips, since a
    -- Curio or another learnable may receive its Use: line asynchronously.
    -- Quest starters can be finished without any Use: line. Right-click
    -- containers such as a Loot-Filled Pumpkin never grow a Use: line either.
    local nameOnly = text ~= "" and context.name ~= nil
        and text == string.gsub(string.gsub(string.lower(context.name),
            "\194\160", " "), "\226\128\175", " ")
    local looksPartial = text == "" or not string.find(text, "\n", 1, true)
        or nameOnly
    -- Combat and utility Curios can initially have a long, otherwise complete
    -- tooltip (name, type, rank, flavour/effect) before their collection Use:
    -- line arrives. Ordinary multi-line equipment/reagents should NOT retry.
    -- A known Curio is intentionally complete even without an action line.
    local itemType = string.lower(context.itemType or "")
    local itemSubType = string.lower(context.itemSubType or "")
    -- The item class works on every client; the English type names remain a
    -- fallback for items whose class data is missing.
    local curioClass = IsCurioItemClass(context)
    local curioTooltip = curioClass
        or HasTooltipTypeLine(text, "combat curio")
        or HasTooltipTypeLine(text, "utility curio")
        or itemType == "combat curio" or itemType == "utility curio"
        or itemSubType == "combat curio" or itemSubType == "utility curio"
    local waitingForCurioUse = curioTooltip
        and not ContainsAny(text, curioText)
        and not (curioClass and HasTranslatedUseText(text))
        and not ContainsAny(text, knownText)
    -- Decor can expose its type and ownership before its deposit action loads.
    -- Do not cache that multi-line tooltip as a finished miss. Learned/owned
    -- decor can still be deposited; use the existing bounded slot retries.
    -- Housing alone is too broad: dyes and other housing items need no retry.
    local decorTooltip = (context.classID == HOUSING_CLASS_ID
            and context.subclassID == HOUSING_DECOR_SUBCLASS_ID)
        or HasTooltipTypeLine(text, "housing decor")
        or itemType == "decor" or itemType == "housing decor"
        or itemSubType == "housing decor" or itemSubType == "decoration"
    local waitingForDecorUse = decorTooltip and not hasUseText
        and not ContainsAny(text, knownText)
    local waitingForKnowledgeUse = IsWaitingForKnowledgeUse(self, context.itemID, text,
        state.unmetRequirement)
    local complete = not tooltipReadFailed
        and not missingRestrictionColor
        and not waitingForCurioUse
        and not waitingForDecorUse
        and not waitingForKnowledgeUse
        and (hasUseText or IsQuestStartAction(text) or IsRightClickOpen(text)
            or battlePetSpeciesID
            or context.hasLoot == true or inertNameOnlyItemIDs[context.itemID]
            or not looksPartial)
    if not complete then
        self:NoteMetric("incompleteTooltipReads")
    end

    context.tooltipSnapshot = {
        text = text,
        unmetRequirement = state.unmetRequirement,
        sawRestrictionText = state.sawRestrictionText == true,
        battlePetSpeciesID = battlePetSpeciesID,
        questIDs = questIDs[1] and questIDs or nil,
        questStarter = IsQuestStartAction(text),
        nameOnly = nameOnly == true,
        complete = complete,
    }
    if self.useScanCache and complete then
        self:SetSlotTooltipCache(context, context.tooltipSnapshot)
    end
    return context.tooltipSnapshot
end

function addon:GetTooltipText(context)
    return self:GetTooltipSnapshot(context).text
end

function addon:HasUnmetRequirement(context)
    return self:GetTooltipSnapshot(context).unmetRequirement
end

local function GetPetSpecies(context)
    local snapshot = addon:GetTooltipSnapshot(context)
    return snapshot.battlePetSpeciesID or GetBattlePetSpeciesID(context)
end

local function IsUncollectedPet(context, uncollectedOnly)
    if not (C_PetJournal and C_PetJournal.GetNumCollectedInfo) then
        return false
    end
    local speciesID = GetPetSpecies(context)
    if not speciesID then
        return false
    end
    local ok, owned, limit = pcall(C_PetJournal.GetNumCollectedInfo, speciesID)
    if not ok then
        return false
    end
    owned = tonumber(owned) or 0
    limit = tonumber(limit) or 3
    local learnable = owned < limit and not (uncollectedOnly and owned > 0)
    return learnable, speciesID, owned, limit
end

local function IsUncollectedMount(itemID)
    if not (C_MountJournal and C_MountJournal.GetMountFromItem and C_MountJournal.GetMountInfoByID) then
        return false
    end
    local mountID = C_MountJournal.GetMountFromItem(itemID)
    if not mountID then
        return false
    end
    local info = { C_MountJournal.GetMountInfoByID(mountID) }
    -- isCollected is nil while mount data is still loading; only an explicit
    -- false means the mount is uncollected. Report the loading state too, so
    -- the slot is checked again instead of being settled as not a mount.
    return info[11] == false, mountID, info[11] == nil
end

local function IsUncollectedToy(itemID)
    if not (C_ToyBox and C_ToyBox.GetToyInfo) then
        return false
    end
    local toyName = C_ToyBox.GetToyInfo(itemID)
    if not toyName then
        return false
    end
    local known
    if PlayerHasToy then
        known = PlayerHasToy(itemID)
    elseif C_ToyBox.IsToyKnown then
        known = C_ToyBox.IsToyKnown(itemID)
    end
    return known == false
end

local function QueryCollectedAppearance(query)
    if not query or not C_TransmogCollection then
        return false
    end

    if C_TransmogCollection.PlayerHasTransmogByItemInfo then
        local ok, collected = pcall(C_TransmogCollection.PlayerHasTransmogByItemInfo, query)
        if ok and collected == true then
            return true
        end
    end

    if type(query) == "number" and C_TransmogCollection.PlayerHasTransmog then
        local ok, collected = pcall(C_TransmogCollection.PlayerHasTransmog, query)
        if ok and collected == true then
            return true
        end
    end

    if C_TransmogCollection.GetItemInfo and C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance then
        local ok, _, sourceID = pcall(C_TransmogCollection.GetItemInfo, query)
        if ok and sourceID then
            local hasOk, hasAppearance = pcall(C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance, sourceID)
            if hasOk and hasAppearance == true then
                return true
            end
        end
    end

    return false
end

local function IsCollectedAppearance(itemID, itemLink)
    return QueryCollectedAppearance(itemID) or QueryCollectedAppearance(itemLink)
end

function addon:ClassifyItem(context)
    self:NoteMetric("itemsClassified")
    local tooltipText = self:GetTooltipText(context)
    local alreadyKnown = ContainsAny(tooltipText, knownText)
    if alreadyKnown or IsLocked(tooltipText) then
        return nil
    end

    local availableCount = tonumber(context.totalCount) or tonumber(context.stackCount) or 0
    local explicit = self.Rules[context.itemID]
    if explicit then
        if explicit.minCount and availableCount < explicit.minCount then
            return nil
        end
        if explicit.completedQuestID and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
            and C_QuestLog.IsQuestFlaggedCompleted(explicit.completedQuestID) then
            return nil
        end
        if explicit.requiresItemIDs then
            -- Depends on other bag items, so Inventory rechecks it on any change.
            context.dependsOnBagContents = true
            for _, requiredID in ipairs(explicit.requiresItemIDs) do
                if (tonumber(self.itemTotals and self.itemTotals[requiredID]) or 0) < 1 then
                    return nil
                end
            end
            -- Every part carries the same action; offer it once.
            context.uniqueKey = explicit.uniqueKey
        end
        if explicit.requireUsable
            and (not IsItemUsable(context.itemID) or self:HasUnmetRequirement(context)) then
            return nil
        end
        return explicit.category, explicit.reason
    end

    local isMount, _, mountDataPending = IsUncollectedMount(context.itemID)
    if mountDataPending then
        -- The tooltip is complete, but the journal is not. Inventory retries
        -- the slot with its bounded tooltip-retry delays, reusing the snapshot.
        context.collectionDataPending = true
    end
    if isMount then
        if self:HasUnmetRequirement(context) then
            return nil
        end
        return "mount", "Uncollected mount — click to learn"
    end

    if IsUncollectedToy(context.itemID) then
        if self:HasUnmetRequirement(context) then
            return nil
        end
        return "toy", "Uncollected toy — click to learn"
    end

    local isPet, speciesID, ownedPets, petLimit = IsUncollectedPet(context,
        self.db and self.db.petUncollectedOnly == true)
    context.petSpeciesID = speciesID
    if isPet then
        if self:HasUnmetRequirement(context) then
            return nil
        end
        context.uniqueKey = "pet:" .. speciesID
        if ownedPets > 0 then
            return "pet", ("Battle pet (%d/%d owned) — click to learn"):format(ownedPets, petLimit)
        end
        return "pet", "Uncollected battle pet — click to learn"
    end

    -- Some cosmetic companions do not expose battle-pet metadata consistently.
    -- Their standard use text is still an explicit learn action.
    if not speciesID and ContainsAny(tooltipText, companionText) then
        if self:HasUnmetRequirement(context) then
            return nil
        end
        return "pet", "Uncollected companion — click to learn"
    end

    if ContainsAny(tooltipText, curioText)
        or (IsCurioItemClass(context) and HasTranslatedUseText(tooltipText)) then
        if self:HasUnmetRequirement(context) then
            return nil
        end
        return "curio", "Companion Curio — click to add"
    end

    if IsProfessionKnowledgeItem(tooltipText) and not self:HasUnmetRequirement(context) then
        if IsItemUsable(context.itemID) then
            return "profession", "Profession knowledge — click to study"
        end
        -- No red requirement explains this, and IsUsableItem can report false
        -- while a login scan runs. Inventory rechecks it a few times from the
        -- same tooltip; an item that stays unusable stays hidden.
        context.usabilityPending = true
    end

    local fishMinimum = GetBulkFishProcessingMinimum(tooltipText)
    if fishMinimum and availableCount >= fishMinimum and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "profession", "Fish ready to gut and clean — click to process"
    end

    if IsSingleItemProfessionProcessingAction(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "profession", "Profession material ready — click to process"
    end

    local skillName, maximumSkill = GetPermanentSkillIncrease(tooltipText)
    if skillName and IsItemUsable(context.itemID) and not self:HasUnmetRequirement(context)
        and not HasReachedProfessionCap(skillName, maximumSkill)
        and not (NeedsFreeProfessionSlot(tooltipText) and not KnowsProfession(skillName)
            and not HasFreePrimaryProfessionSlot()) then
        return "profession", "Permanent profession skill increase — click to use"
    end

    local garrisonReason = GetGarrisonActionReason(tooltipText, context)
    if garrisonReason and IsItemUsable(context.itemID) and not self:HasUnmetRequirement(context) then
        return "progress", garrisonReason
    end

    local labyrinthReason = GetLabyrinthActionReason(tooltipText)
    if labyrinthReason and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "progress", labyrinthReason
    end

    if IsReputationGrantAction(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "progress", "Reputation token — click to use"
    end

    if IsQuestStartAction(tooltipText) and not IsCompletedQuestTooltip(tooltipText)
        and not IsStartQuestUnavailable(context) and not self:HasUnmetRequirement(context) then
        -- Some starters, such as Celestial Invitation, have no spell and no
        -- Use: line. IsUsableItem is false for those, but clicking still opens
        -- the quest. A real Use: line still has to pass the usable-item check.
        if not HasUseText(tooltipText) or IsItemUsable(context.itemID) then
            return "quest", "Quest starter — click to begin"
        end
    end

    local itemType = string.lower(context.itemType or "")
    local itemSubType = string.lower(context.itemSubType or "")

    -- Housing class 20, Decor subclass 0 (12.0), named on every client.
    local isDecorClass = context.classID == HOUSING_CLASS_ID
        and context.subclassID == HOUSING_DECOR_SUBCLASS_ID
    local isDecorType = isDecorClass
        or itemType == "housing"
        or itemType == "decor"
        or itemSubType == "housing decor"
        or itemSubType == "decoration"
    local hasDecorUse = ContainsAny(tooltipText, decorText)
        or (isDecorClass and HasTranslatedUseText(tooltipText))
        or MatchesAnyPattern(tooltipText, translated.houseChest)
    -- A House Chest deposit adds another copy, even when the decor is learned.
    -- Trust this explicit action if generic item usability reports false; keep
    -- the usability guard for other decor actions and all requirement checks.
    local isHouseChestDeposit = string.find("\n" .. tooltipText,
        "\n%s*use:%s+adds? this decor to your house chest%.") ~= nil
        or MatchesAnyPattern(tooltipText, translated.houseChest)
    if hasDecorUse and (isDecorType or string.find(tooltipText, "decor", 1, true))
        and (isHouseChestDeposit or IsItemUsable(context.itemID))
        and not self:HasUnmetRequirement(context) then
        return "decor", "Housing decor — click to add"
    end

    if IsDelveBotUpgrade(tooltipText) and not self:HasUnmetRequirement(context) then
        return "toy", "Delve-O-Bot upgrade — click to apply"
    end

    if IsLootSpecGearToken(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "transmog", "Gear token — click to create item"
    end

    if IsTierTokenAction(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "transmog", "Tier token — click to create set item"
    end

    if IsVisualEffectUnlock(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "transmog", "Visual effect unlock — click to learn"
    end

    if (IsCustomizationUnlock(tooltipText) or IsCustomizationItem(context, tooltipText))
        and IsItemUsable(context.itemID) and not self:HasUnmetRequirement(context) then
        return "transmog", "Mount customization — click to learn"
    end

    if IsDelverCosmeticUnlock(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "transmog", "Delver cosmetic — click to unlock"
    end

    -- The explicit costume-learning action is sufficient even when the
    -- usable-item API reports false. Keep known/restriction tooltip guards.
    if IsPepeCostumeUnlock(tooltipText) and not self:HasUnmetRequirement(context) then
        return "transmog", "Pepe costume — click to learn"
    end

    if IsWeaponIllusionUnlock(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "transmog", "Weapon illusion — click to learn"
    end

    -- Glyph-class items (16) only teach a glyph, like recipes, so their Use:
    -- wording is not matched and this works on every client.
    local glyphClassID = Enum and Enum.ItemClass and Enum.ItemClass.Glyph or 16
    if context.classID == glyphClassID and HasUseText(tooltipText)
        and IsItemUsable(context.itemID) and not self:HasUnmetRequirement(context) then
        return "transmog", "Glyph — click to learn"
    end

    if IsAppearanceCollectAction(tooltipText) then
        -- Warband tokens must still appear on the wrong armour class, so this
        -- path uses collection APIs instead of generic usability checks.
        if IsCollectedAppearance(context.itemID, context.link) then
            return nil
        end
        return "transmog", "Uncollected appearance — click to learn"
    end

    local recipeClassID = Enum and Enum.ItemClass and Enum.ItemClass.Recipe or 9
    local isRecipeClass = context.classID == recipeClassID
    local isRecipe = isRecipeClass or itemType == "recipe"
    if isRecipe and IsItemUsable(context.itemID) and not self:HasUnmetRequirement(context)
        and (ContainsAny(tooltipText, recipeText)
            or (isRecipeClass and HasTranslatedUseText(tooltipText))) then
        return "recipe", "Unlearned recipe — click to learn"
    end

    local combineMinimum = GetStackCombineMinimum(tooltipText)
    if combineMinimum and availableCount >= combineMinimum and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "container", ("Stack of %d ready — click to combine"):format(combineMinimum)
    end

    local namedCombine = not combineMinimum and GetNamedCombineList(tooltipText)
    if namedCombine then
        -- Depends on other bag items, so Inventory rechecks it on any change.
        context.dependsOnBagContents = true
        if HasAllNamedCombineParts(namedCombine, context.name, self:GetCarriedItemNames())
            and IsItemUsable(context.itemID) and not self:HasUnmetRequirement(context) then
            -- Every part carries the same action; offer it once.
            context.uniqueKey = "combine:" .. namedCombine
            return "container", "All parts ready — click to combine"
        end
    end

    local joinList = not combineMinimum and not namedCombine and GetJoinList(tooltipText)
    if joinList then
        -- Depends on other bag items, so Inventory rechecks it on any change.
        context.dependsOnBagContents = true
        if HasAllJoinParts(joinList, context.name, self:GetCarriedItemNames())
            and IsItemUsable(context.itemID) and not self:HasUnmetRequirement(context) then
            -- Every piece carries the same action; offer it once.
            context.uniqueKey = "combine:" .. joinList
            return "container", "All parts ready — click to combine"
        end
    end

    local fillBundles = GetFillBundleOptions(tooltipText)
    if fillBundles then
        -- Depends on other bag items, so Inventory rechecks it on any change.
        context.dependsOnBagContents = true
        if HasAnyFillBundle(fillBundles, self:GetCarriedItemCountsByName())
            and IsItemUsable(context.itemID) and not self:HasUnmetRequirement(context) then
            return "container", "Bundle ready — click to fill crate"
        end
        return nil
    end

    if IsBlingtronMessageAction(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "container", "Blingtron message — click to decode"
    end

    -- IsUsableItem can report false for sealed writs during the login scan,
    -- and the settled miss is not rechecked. The explicit tear-open line is
    -- enough; a red "Requires Level" line still hides an underlevel writ.
    if IsSealedWritAction(tooltipText) and not self:HasUnmetRequirement(context) then
        return "container", "Sealed writ — click to open"
    end

    if IsCreateItemAction(tooltipText) and IsItemUsable(context.itemID)
        and not self:HasUnmetRequirement(context) then
        return "container", "Makes an item — click to create"
    end

    if IsTreatClaimAction(tooltipText) then
        -- The claim spell has no item spell in the tooltip data, so
        -- IsUsableItem can stay false while the line is still usable. A red
        -- "Requires Hallow's End" line is the reliable off-season check.
        if self:HasUnmetRequirement(context) then
            return nil
        end
        return "container", "Hallow's End treats — click to claim"
    end

    if context.hasLoot or IsOpenAction(tooltipText) then
        return "container", "Openable container — click to open"
    end
end

-- What a stored tooltip snapshot contained, for /ifyi why.
function addon:DescribeSnapshot(snapshot)
    local text = snapshot.text or ""
    return {
        complete = snapshot.complete ~= false,
        hasUseText = HasUseText(text),
        knowledgeText = IsProfessionKnowledgeItem(text),
        unmetRequirement = snapshot.unmetRequirement == true,
    }
end

-- /ifyi why: classify one item from a fresh tooltip read and report each
-- check that can hide it, so a report from any client shows which one did.
function addon:ExplainItem(context)
    local savedCache = self.useScanCache
    local savedMetrics = self.metrics
    self.useScanCache = nil
    -- Keep this read out of /ifyi perf, which describes the automatic scans.
    self.metrics = nil
    context.tooltipSnapshot = nil
    local ok, category, reason = pcall(self.ClassifyItem, self, context)
    self.useScanCache = savedCache
    self.metrics = savedMetrics
    if not ok then
        return { error = tostring(category) }
    end

    local snapshot = context.tooltipSnapshot or self:GetTooltipSnapshot(context)
    local text = snapshot.text or ""
    return {
        category = category,
        reason = reason,
        complete = snapshot.complete ~= false,
        hasUseText = HasUseText(text),
        known = ContainsAny(text, knownText),
        locked = IsLocked(text),
        usable = IsItemUsable(context.itemID),
        unmetRequirement = snapshot.unmetRequirement == true,
        sawRestrictionText = snapshot.sawRestrictionText == true,
        explicitRule = self.Rules ~= nil and self.Rules[context.itemID] ~= nil,
        knowledgeText = IsProfessionKnowledgeItem(text),
        text = text,
    }
end

function addon:NotePendingItemLoad(itemID)
    if itemID == nil then
        return
    end
    self.pendingItemLoads = self.pendingItemLoads or {}
    self.pendingItemLoads[itemID] = true
end

function addon:ShouldRescanForLoadedItem(itemID, success)
    if success == false or itemID == nil then
        return false
    end
    if not self.pendingItemLoads or not self.pendingItemLoads[itemID] then
        return false
    end
    self.pendingItemLoads[itemID] = nil
    return true
end

function addon:BuildContext(bag, slot, info)
    local itemID = info.itemID or C_Container.GetContainerItemID(bag, slot)
    if not itemID then
        return nil
    end

    local itemName, itemLink, _, _, _, itemType, itemSubType, _, equipLocation, itemTexture,
        _, classID, subclassID = GetItemInfo(itemID)
    if not itemName then
        if C_Item and C_Item.RequestLoadItemDataByID then
            self:NotePendingItemLoad(itemID)
            C_Item.RequestLoadItemDataByID(itemID)
        end
        return nil
    end

    return {
        bag = bag,
        slot = slot,
        itemID = itemID,
        name = itemName,
        link = info.hyperlink or C_Container.GetContainerItemLink(bag, slot) or itemLink,
        icon = info.iconFileID or itemTexture,
        stackCount = info.stackCount or 1,
        hasLoot = info.hasLoot == true,
        isLocked = info.isLocked == true,
        itemType = itemType,
        itemSubType = itemSubType,
        equipLocation = equipLocation,
        classID = classID,
        subclassID = subclassID,
    }
end

-- Returns the macro, whether it targets a bag slot, and whether the macro
-- itself stops in combat (the button dims that action during combat).
function addon:BuildSecureUse(context, category)
    if category == "pet" and context.itemID == PET_CAGE_ITEM_ID then
        -- Cages share one item ID across species. Use the displayed cage,
        -- with the same combat and interaction guards as appearance tokens.
        return ("/stopmacro [combat]\n/use %d %d"):format(context.bag, context.slot), true, true
    end
    if category == "transmog" and context.equipLocation and context.equipLocation ~= "" then
        -- Item-ID macros prefer equipping equippable gear. Target the current
        -- bag slot so WoW follows the same use path as right-clicking the item.
        -- Appearance collection is not useful in combat, and blocking it there
        -- removes the only period where this slot cannot be refreshed safely.
        return ("/stopmacro [combat]\n/use %d %d"):format(context.bag, context.slot), true, true
    end

    -- IDs remain safest for containers and other non-equippable actions because
    -- vendor purchases and bag sorting can move their original slots.
    return ("/use item:%d"):format(context.itemID), false, false
end

