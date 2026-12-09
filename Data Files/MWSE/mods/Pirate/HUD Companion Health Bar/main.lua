--[[
	Mod Name: Companion Health Bars
	Author: mesafoo
	Nexus URL: https://www.nexusmods.com/morrowind/mods/46136
	Description: Adds health bars for your companions to the in-game HUD.
	Credits: NullCascade, Hrnchamd, and all the others that have worked on MWSE, MGE and the MCP over the years. Hrnchamd's UI Inspector which was a big help in making this happen.
	NullCascade again for the companion detection, blacklist, and MCM menu code I used. And the very generous MIT license his mods are released under.
	And a big thanks to all the friendly and helpful people on the Morrowind Modding Community discord.
]]

local i18n = mwse.loadTranslations("Pirate.HUD Companion Health Bar")
local config = require("Pirate.HUD Companion Health Bar.config")
local cf = require("Pirate.HUD Companion Health Bar.config").mcm
local log = mwse.Logger.new{
    modName = i18n("mcm.modname"),
    level   = config.mcm.logLevel
}
local mcm = require("Pirate.HUD Companion Health Bar.mcm")
local seph = include("seph.hudCustomizer.interop")
local hudCompanionId = tes3ui.registerID("HUD_Companion")
local menuCompanion

--The table that will hold most of our information
local companionHealthBars = {}

local function getEquippedWeapon(companionRef)
    return tes3.getEquippedItem({ 
        actor = companionRef.mobile, 
        objectType = tes3.objectType.weapon, 
    })
end

local function calculateSizes()
    -- Размер компаса
    local compassSizes = 18
    local compassVertices = compassSizes/2
    local compassSlotSizes = compassSizes + config.BorderSize*2
    -- высота поля имени компаньона, если компас выключен
    local nameBgHeight = 18
    -- высота поля имени компаньона, если компас включен
    if cf.compassSlot then nameBgHeight = compassSlotSizes end

    -- Ширина блока шкал (максимальная из видимых шкал)
    local BarWidth = 0
    if cf.healthBarPos == "combined" and cf.healthBarWidth then BarWidth = math.max(BarWidth, cf.healthBarWidth) end
    if cf.magickaBar and cf.magickaBarWidth then BarWidth = math.max(BarWidth, cf.magickaBarWidth) end
    if cf.fatigueBar and cf.fatigueBarWidth then BarWidth = math.max(BarWidth, cf.fatigueBarWidth) end
    if cf.encumbBar and cf.encumbBarWidth then BarWidth = math.max(BarWidth, cf.encumbBarWidth) end

    -- Высота блока шкал (сумма высот видимых шкал)
    local BarHeight = 0
    if cf.healthBarPos == "combined" and cf.healthBarHeight then BarHeight = BarHeight + cf.healthBarHeight end
    if cf.magickaBar and cf.magickaBarHeight then BarHeight = BarHeight + cf.magickaBarHeight end
    if cf.fatigueBar and cf.fatigueBarHeight then BarHeight = BarHeight + cf.fatigueBarHeight end
    if cf.encumbBar and cf.encumbBarHeight then BarHeight = BarHeight + cf.encumbBarHeight end

    -- Ширина общего блока, если слот выключен.
    local blockWidth = BarWidth + cf.blockSpacing*2
    -- размеры слота, если слот выключен.
    local SlotWidth = 0
    local SlotHeight = 0
    -- Высота блока оружия (Слот оружия + шкала состояния оружия), если слот выключен
    local blockSlotHeight = 0
    -- Ширина шкалы здоровья в режиме separate, если слот выключен.
    local AltBarWidth = cf.healthBarWidth
    if cf.weaponSlot then
        -- размеры слота, если слот включен.
        SlotWidth = cf.SlotIconSize + config.BorderSize * 2
        SlotHeight = cf.SlotIconSize + config.BorderSize * 2
        -- Ширина общего блока, если слот включен.
        blockWidth = blockWidth + SlotWidth + cf.blockSpacing * 2
        -- Ширина шкалы здоровья в режиме separate, если слот включен.
        AltBarWidth = cf.healthBarWidth + SlotWidth + cf.blockSpacing*2
        -- Высота блока оружия (Слот оружия + шкала состояния оружия), если слот включен, а шкала состояния оружия выключена
        blockSlotHeight = SlotHeight
        if cf.weaponBar then
            --weaponBarHeight = math.ceil(cf.SlotIconSize*3/16)
            --weaponBarHeight = cf.weaponBarHeight
            -- Высота блока оружия (Слот оружия + шкала состояния оружия), если слот включен и шкала состояния оружия включена.
            blockSlotHeight = SlotHeight + cf.weaponBarHeight
        end
    end
    -- Высота общего блока, если слот включен. (Максимальная из Блока шкал и Блока оружия + отступ)
    local blockHeight = math.max(BarHeight, blockSlotHeight) + cf.blockSpacing * 2
    return {
        compassSizes = compassSizes,
        compassVertices = compassVertices,
        compassSlotSizes = compassSlotSizes,
        nameBgHeight = nameBgHeight,
        BarWidth = BarWidth,
        BarHeight = BarHeight,
        blockWidth = blockWidth,
        blockHeight = blockHeight,
        SlotWidth = SlotWidth,
        SlotHeight = SlotHeight,
        AltBarWidth = AltBarWidth,
        blockSlotHeight = blockSlotHeight,
    }
end

local function inBlackList(actor)
	local reference = actor.reference

	--Get the ID. If we're looking at an instance, check against the base object instead.
	local id = reference.id
	if (reference.object.isInstance) then
		id = reference.object.baseObject.id
	end
	--Check blacklist for actor's id and return result
	--return table.find(cf.blackList, id)
return cf.blackList[id]
end

local function validCompanionCheck(mobileActor)
	--The player shouldn't count as his own companion.
	if (mobileActor == tes3.mobilePlayer) then
		return false
	end
	--Make sure the friendly actor is currently following player.
	if (tes3.getCurrentAIPackageId(mobileActor) ~= tes3.aiPackage.follow) then
		return false
	end
	--Respect the blacklist.
	if (inBlackList(mobileActor)) then
		return false
	end
	--Make sure we don't get dead actors.
	local animState = mobileActor.actionData.animationAttackState
	if (mobileActor.health.current <= 0 or animState == tes3.animationState.dying or animState == tes3.animationState.dead) then
		return false
	end

	return true
end

local function updateAllHealthBarValues()
	--Iterate over and refresh bars with updated values
	for _, companionBar in pairs(companionHealthBars.healthBars) do
		local companionRef = companionBar.companionRef
		local bar0Widget = companionBar.barMenu0.widget
		local barWidget = companionBar.barMenu.widget
		local bar2Widget = companionBar.barMenu2.widget
		local bar3Widget = companionBar.barMenu3.widget
        local bar4Widget = companionBar.barMenu4.widget
		local image = companionBar.image
        local weaponBarWidget = companionBar.weaponFillBar.widget
		if not companionRef and not companionRef.mobile then return end
		local npcHealth = companionRef and companionRef.mobile and companionRef.mobile.health
		local npcMagicka = companionRef and companionRef.mobile and companionRef.mobile.magicka
		local npcFatigue = companionRef and companionRef.mobile and companionRef.mobile.fatigue
        local npcEncumb = companionRef and companionRef.mobile and companionRef.mobile.encumbrance
		companionBar.barMenu0.parent.visible = cf.healthBarPos == "separate"
		companionBar.barMenu.parent.visible = cf.healthBarPos == "combined"
		companionBar.barMenu2.parent.visible = cf.magickaBar
		companionBar.barMenu3.parent.visible = cf.fatigueBar
        companionBar.barMenu4.parent.visible = cf.encumbBar
		if not barWidget then return end
        bar0Widget.max = npcHealth.base
		bar0Widget.current = npcHealth.current
		barWidget.max = npcHealth.base
		barWidget.current = npcHealth.current
		bar2Widget.max = npcMagicka.base
		bar2Widget.current = npcMagicka.current
		bar3Widget.max = npcFatigue.base
		bar3Widget.current = npcFatigue.current
        bar4Widget.max = npcEncumb.base
        bar4Widget.current = npcEncumb.current
        local image1 = companionBar.image1
        local image2 = companionBar.image2
		local weapon = companionRef.mobile.readiedWeapon
		local magic1 = companionRef.mobile.currentEnchantedItem
		local magic2 = companionRef.mobile.currentSpell
        local EquippedWeapon = getEquippedWeapon(companionRef)
        if weapon and weapon.object and weapon.object.enchantment then
            image1.contentPath = "Textures\\menu_icon_magic_mini.tga"
            image1.visible = true
            image2.contentPath = "Icons\\"..weapon.object.icon
            image2.visible = true
            weaponBarWidget.current = weapon.itemData.condition
            weaponBarWidget.max = weapon.object.maxCondition
        elseif weapon and weapon.object then
            image1.visible = false
            image2.contentPath = "Icons\\"..weapon.object.icon
            image2.visible = true
            weaponBarWidget.current = weapon.itemData.condition
            weaponBarWidget.max = weapon.object.maxCondition
        elseif magic1 and magic1.object then
            image1.contentPath = "Textures\\menu_icon_magic_mini.tga"
            image1.visible = true
            image2.contentPath = "Icons\\"..magic1.object.icon
            image2.visible = true
            weaponBarWidget.current = 0
            weaponBarWidget.max = 100
        elseif magic2 then
            image1.visible = false
            image2.contentPath = "Icons\\"..magic2.effects[1].object.bigIcon
            image2.visible = true
            weaponBarWidget.current = 0
            weaponBarWidget.max = 100
        elseif EquippedWeapon and EquippedWeapon.object and EquippedWeapon.object.enchantment then
            image1.contentPath = "Textures\\menu_icon_magic_mini.tga"
            image1.visible = true
            image2.contentPath = "Icons\\"..EquippedWeapon.object.icon
            image2.visible = true
            weaponBarWidget.current = EquippedWeapon.itemData.condition
            weaponBarWidget.max = EquippedWeapon.object.maxCondition
        elseif EquippedWeapon and EquippedWeapon.object then
            image1.visible = false
            image2.contentPath = "Icons\\"..EquippedWeapon.object.icon
            image2.visible = true
            weaponBarWidget.current = EquippedWeapon.itemData.condition
            weaponBarWidget.max = EquippedWeapon.object.maxCondition
        else
            image1.visible = false
            image2.contentPath = "Icons\\k\\Stealth_HandToHand.tga"
            image2.visible = true
        end
        --image.parent.visible = cf.weaponSlot

        local compass = companionBar.compass
        --update compass. Код обновления компаса взят из мода "Compass for Companion HealthBars MWSE" от Shanjaq.
        if cf.compassSlot and compass.sceneNode then
            local comp = companionBar.companionRef
            --if not comp then goto continue end
            --if not comp.sceneNode then goto continue end

            local p = tes3.player.sceneNode.worldTransform
            local f = comp.sceneNode.worldTransform

            local direction = p.rotation:transpose() * (f.translation - p.translation)
            local angle = -math.atan2(direction.x, direction.y)

            local m = tes3matrix33.new()
            m:toRotationY(angle)

            --origin is actually the center of the texture - Greatness7
            local trishape = compass.sceneNode.children[1]
            if trishape and trishape.data then
                local v = trishape.data.vertices
                log:trace("compass verts: %s %s %s | %s %s %s | %s %s %s | %s %s %s",
                v[1].x, v[1].y, v[1].z,
                v[2].x, v[2].y, v[2].z,
                v[3].x, v[3].y, v[3].z,
                v[4].x, v[4].y, v[4].z)
            end
            --if trishape.name ~= "modified" then
                --trishape.name = "modified"
                trishape.data.vertices[1] = tes3vector3.new(-9,0,9)
                trishape.data.vertices[2] = tes3vector3.new(-9,0,-9)
                trishape.data.vertices[3] = tes3vector3.new(9,0,9)
                trishape.data.vertices[4] = tes3vector3.new(9,0,-9)
                trishape.data:markAsChanged()
                trishape:update()
            --end

            compass.sceneNode.rotation = m

            compass.sceneNode:update()
        end
        --::continue::
	end
end

local function createNewHealthBars(companions)
    local sizes = calculateSizes()
    local compassSizes = sizes.compassSizes
    local compassVertices = sizes.compassVertices
    local compassSlotSizes = sizes.compassSlotSizes
    local nameBgHeight = sizes.nameBgHeight
    local BarWidth   = sizes.BarWidth
    local BarHeight  = sizes.BarHeight
    local blockWidth = sizes.blockWidth
    local blockHeight = sizes.blockHeight
    local SlotWidth  = sizes.SlotWidth
    local SlotHeight = sizes.SlotHeight
    local AltBarWidth = sizes.AltBarWidth
    local blockSlotHeight = sizes.blockSlotHeight
	--Iterate through the list of companions that don't currently have a health bar
	for i = #companions, 1, -1 do
		local companionRef = companions[i]
		--Create a label with the companion's name to go above the health bar
		local labelMenuID = tes3ui.registerID("CompanionHealthBars:"..companionRef.id..".label")
		local labelMenu = companionHealthBars.mainHealthBarMenu.menu:createBlock({id = labelMenuID})
		--labelMenu.minWidth = 200
		labelMenu.autoWidth = true
		labelMenu.autoHeight = true
		labelMenu.flowDirection = "left_to_right"
        -- отступ сверху, между компаньонами
        labelMenu.borderTop = cf.companionSpacing

        --create compass
        local compassSlot = labelMenu:createThinBorder():createRect()
        compassSlot.parent.width = compassSlotSizes
        compassSlot.parent.height = compassSlotSizes
        --compassSlot.parent.borderAllSides = cf.blockSpacing
        compassSlot.parent.borderLeft = cf.blockSpacing
        compassSlot.parent.borderRight = cf.blockSpacing
        compassSlot.alpha = cf.compassBgAlpha / 100
        compassSlot.width = compassSizes
        compassSlot.height = compassSizes
        compassSlot.absolutePosAlignY = 0.5
        compassSlot.absolutePosAlignX = 0.5
        --compassSlot.borderAllSides = cf.blockSpacing
        local compass = compassSlot:createBlock():createImage({id = "CompanionCompass", path = "Textures\\compass.dds"})
        compass.parent.width = compassVertices
        compass.parent.height = compassVertices
        compass.parent.absolutePosAlignY = 1
        compass.parent.absolutePosAlignX = 1
        compass.scaleMode = true
        compass.width = compassVertices
        compass.height = compassVerticess
        compassSlot.parent.visible = cf.compassSlot

        --создаем строку с именем компаньона
        local nameplate = labelMenu:createRect():createTextSelect{
            text = companionRef.object.name
        }
        --Add a top border to create some space between individual bars
        --nameplate.parent.borderTop = 2
        nameplate.parent.autoWidth = true
        --nameplate.parent.autoHeight = true
        nameplate.parent.height = nameBgHeight
        nameplate.parent.alpha = cf.NameBackgroundAlpha / 100
        --nameplate.parent.borderAllSides = cf.blockSpacing
        nameplate.parent.borderLeft = cf.blockSpacing
        --nameplate.parent.absolutePosAlignY = 1
        nameplate.absolutePosAlignY = 0.5
        nameplate.borderLeft = 2
        nameplate.borderRight = 2
        -- выделить имя другим цветом при наведении курсора.
        nameplate.widget.idleActive = tes3ui.getPalette("normal_pressed_color")

        -- если выключено перетаскивание HUD мышью
        if not cf.mouseDragging then
            -- начать диалог с компаньоном при клике на его имя в списке.
            nameplate:registerAfter("mouseClick", function()
                tes3.runLegacyScript({ reference = companionRef, command = "ForceGreeting" })
            end)
        end

		--Create a bar with the companion's current/max health
		local healthBarMenuID = tes3ui.registerID("CompanionHealthBars:"..companionRef.id..".bar")

        -- блок для шкалы здоровья в режиме separate
        local blockHealth = companionHealthBars.mainHealthBarMenu.menu:createBlock()
        blockHealth.autoWidth = true
        blockHealth.autoHeight = true
        local healthBarMenuAlt = blockHealth:createRect():createFillBar{
            id = healthBarMenuID.."0",
            current = companionRef.mobile.health.current,
            max = companionRef.mobile.health.base
        }
        healthBarMenuAlt.parent.alpha = cf.BarBackgroundAlpha / 100
        healthBarMenuAlt.parent.borderAllSides = cf.blockSpacing
        healthBarMenuAlt.parent.borderTop = 1
        healthBarMenuAlt.parent.width = AltBarWidth
        healthBarMenuAlt.parent.height = cf.healthBarHeight
        healthBarMenuAlt.parent.visible = cf.healthBarPos == "separate"
        healthBarMenuAlt.width = AltBarWidth
        healthBarMenuAlt.height = cf.healthBarHeight
        healthBarMenuAlt.widget.showText = cf.showValuesHealth
		local block = companionHealthBars.mainHealthBarMenu.menu:createBlock()
        block.width = blockWidth
        block.height = blockHeight
		block.flowDirection = "left_to_right"
		local block2 = block:createBlock()
        block2.width = BarWidth
        block2.height = BarHeight
        block2.absolutePosAlignY = cf.barBlockAlignY
		block2.flowDirection = "top_to_bottom"
        block2.borderAllSides = cf.blockSpacing
		local healthBarMenu = block2:createRect():createFillBar{
			id = healthBarMenuID,
			current = companionRef.mobile.health.current,
			max = companionRef.mobile.health.base
		}
		local magickaBarMenu = block2:createRect():createFillBar{
			id = healthBarMenuID.."m",
			current = companionRef.mobile.magicka.current,
			max = companionRef.mobile.magicka.base
		}
		local fatigueBarMenu = block2:createRect():createFillBar{
			id = healthBarMenuID.."f",
			current = companionRef.mobile.fatigue.current,
			max = companionRef.mobile.fatigue.base
		}
		local encumbBarMenu = block2:createRect():createFillBar{
			id = healthBarMenuID.."e",
			current = companionRef.mobile.encumbrance.current,
			max = companionRef.mobile.encumbrance.base
		}
        healthBarMenu.parent.width = cf.healthBarWidth
        healthBarMenu.parent.height = cf.healthBarHeight
        healthBarMenu.parent.alpha = cf.BarBackgroundAlpha / 100
        healthBarMenu.widget.fillColor = tes3ui.getPalette("health_color")
        healthBarMenu.width = cf.healthBarWidth
        healthBarMenu.height = cf.healthBarHeight
        healthBarMenu.widget.showText = cf.showValuesHealth
        healthBarMenu.parent.visible = cf.healthBarPos == "combined"

        magickaBarMenu.parent.width = cf.magickaBarWidth
        magickaBarMenu.parent.height = cf.magickaBarHeight
        magickaBarMenu.parent.alpha = cf.BarBackgroundAlpha / 100
		magickaBarMenu.widget.fillColor = tes3ui.getPalette("magic_color")
        magickaBarMenu.width = cf.magickaBarWidth
        magickaBarMenu.height = cf.magickaBarHeight
        magickaBarMenu.widget.showText = cf.showValuesMagicka
        magickaBarMenu.parent.visible = cf.magickaBar

        fatigueBarMenu.parent.width = cf.fatigueBarWidth
        fatigueBarMenu.parent.height = cf.fatigueBarHeight
        fatigueBarMenu.parent.alpha = cf.BarBackgroundAlpha / 100
		fatigueBarMenu.widget.fillColor = tes3ui.getPalette("fatigue_color")
        fatigueBarMenu.width = cf.fatigueBarWidth
        fatigueBarMenu.height = cf.fatigueBarHeight
        fatigueBarMenu.widget.showText = cf.showValuesFatigue
        fatigueBarMenu.parent.visible = cf.fatigueBar

        encumbBarMenu.parent.width = cf.encumbBarWidth
        encumbBarMenu.parent.height = cf.encumbBarHeight
        encumbBarMenu.parent.alpha = cf.BarBackgroundAlpha / 100
        encumbBarMenu.widget.fillColor = tes3ui.getPalette("normal_pressed_color")
        encumbBarMenu.width = cf.encumbBarWidth
        encumbBarMenu.height = cf.encumbBarHeight
        encumbBarMenu.widget.showText = cf.showValuesEncumb
        encumbBarMenu.parent.visible = cf.encumbBar

        -- Weapon Slot
        local blockWeapon = block:createBlock()
        blockWeapon.width = SlotWidth
        blockWeapon.height = blockSlotHeight
        blockWeapon.flowDirection = "top_to_bottom"
        blockWeapon.borderAllSides = cf.blockSpacing
		local image = blockWeapon:createThinBorder():createRect({id = "CHB_SpaFork_images", color = {0,0,0}})
        image.parent.width = SlotWidth
        image.parent.height = SlotHeight
        --image.parent.borderAllSides = cf.blockSpacing
        --image.parent.absolutePosAlignY = cf.weaponSlotAlignY
        image.parent.paddingAllSides = config.BorderSize
		image.alpha = cf.iconBackgroundAlpha / 100
        image.scaleMode = true
        image.width = cf.SlotIconSize
        image.height = cf.SlotIconSize
		image.flowDirection = "left_to_right"
		image.absolutePosAlignX = 0.5
        image.absolutePosAlignY = 0.5
        local image1 = image:createImage({})
        image1.visible = false
        image1.scaleMode = true
        image1.width = cf.SlotIconSize
        image1.height = cf.SlotIconSize
        image1.absolutePosAlignX = 0.5
        image1.absolutePosAlignY = 0.5
        local image2 = image:createImage({})
        image2.visible = false
        image2.scaleMode = true
        image2.width = cf.SlotIconSize
        image2.height = cf.SlotIconSize
        image2.absolutePosAlignX = 0.5
        image2.absolutePosAlignY = 0.5
        local weaponFillBar = blockWeapon:createRect():createFillBar{
            --id = weaponFillBarID,
            current = 0,
            max = 100,
        }
        weaponFillBar.parent.width = SlotWidth
        weaponFillBar.parent.height = cf.weaponBarHeight
        weaponFillBar.parent.alpha = cf.iconBackgroundAlpha / 100
        weaponFillBar.width = SlotWidth
        weaponFillBar.height = cf.weaponBarHeight
        weaponFillBar.widget.showText = false
        weaponFillBar.widget.fillColor = tes3ui.getPalette("weapon_fill_color")
		local weapon = companionRef.mobile.readiedWeapon
		local magic1 = companionRef.mobile.currentEnchantedItem
		local magic2 = companionRef.mobile.currentSpell
        local EquippedWeapon = getEquippedWeapon(companionRef)
        if weapon and weapon.object and weapon.object.enchantment then
            image1.contentPath = "Textures\\menu_icon_magic_mini.tga"
            image1.visible = true
            image2.contentPath = "Icons\\"..weapon.object.icon
            image2.visible = true
            weaponFillBar.widget.current = weapon.itemData.condition
            weaponFillBar.widget.max = weapon.object.maxCondition
        elseif weapon and weapon.object then
            image1.visible = false
            image2.contentPath = "Icons\\"..weapon.object.icon
            image2.visible = true
            weaponFillBar.widget.current = weapon.itemData.condition
            weaponFillBar.widget.max = weapon.object.maxCondition
        elseif magic1 and magic1.object then
            image1.contentPath = "Textures\\menu_icon_magic_mini.tga"
            image1.visible = true
            image2.contentPath = "Icons\\"..magic1.object.icon
            image2.visible = true
            weaponFillBar.widget.current = 0
            weaponFillBar.widget.max = 100
        elseif magic2 then
            image1.visible = false
            image2.contentPath = "Icons\\"..magic2.effects[1].object.bigIcon
            image2.visible = true
            weaponFillBar.widget.current = 0
            weaponFillBar.widget.max = 100
        elseif EquippedWeapon and EquippedWeapon.object and EquippedWeapon.object.enchantment then
            image1.contentPath = "Textures\\menu_icon_magic_mini.tga"
            image1.visible = true
            image2.contentPath = "Icons\\"..EquippedWeapon.object.icon
            image2.visible = true
            weaponFillBar.widget.current = EquippedWeapon.itemData.condition
            weaponFillBar.widget.max = EquippedWeapon.object.maxCondition
        elseif EquippedWeapon and EquippedWeapon.object then
            image1.visible = false
            image2.contentPath = "Icons\\"..EquippedWeapon.object.icon
            image2.visible = true
            weaponFillBar.widget.current = EquippedWeapon.itemData.condition
            weaponFillBar.widget.max = EquippedWeapon.object.maxCondition
        else
            image1.visible = false
            image2.contentPath = "Icons\\k\\Stealth_HandToHand.tga"
            image2.visible = true
        end
        --image.parent.visible = cf.weaponSlot
        blockWeapon.visible = cf.weaponSlot
        weaponFillBar.parent.visible = cf.weaponBar
        if cf.weaponSlot and cf.weaponSlotPos == "left" then
            block:reorderChildren(0, blockWeapon, 1)
        end
		companionHealthBars.healthBars[companionRef] = {
			companionRef = companionRef,
			labelMenuID = labelMenuID,
			labelMenu = labelMenu,
			barMenuID = healthBarMenuID,
			barMenu = healthBarMenu,
			barMenu2 = magickaBarMenu,
			barMenu3 = fatigueBarMenu,
			image = image,
            image1 = image1,
            image2 = image2,
            block = block,
            block2 = block2,
            blockHealth = blockHealth,
            barMenu0 = healthBarMenuAlt,
            nameplate = nameplate,
            compassSlot = compassSlot,
            compass = compass,
            barMenu4 = encumbBarMenu,
            blockWeapon = blockWeapon,
            weaponFillBar = weaponFillBar,
		}
	end
end

local function removeExpiredHealthBars(companionTable)
	--Iterate over all the current health bars we have
	for companionRefID, companionBar in pairs(companionHealthBars.healthBars) do
		local stillValid = false
		for i = #companionTable, 1, -1 do
			--Remove valid companions that already have a bar from the list
			if companionTable[i] == companionBar.companionRef then
				stillValid = true
				table.remove(companionTable, i)
				break
			end
		end
		--Destroy any bars that exist for references that are no longer valid companions
		if stillValid == false then
			local labelMenu = companionHealthBars.mainHUD.menu:findChild(companionBar.labelMenuID)
            local barMenu0 = companionHealthBars.mainHUD.menu:findChild(companionBar.barMenuID.."0")
			local barMenu = companionHealthBars.mainHUD.menu:findChild(companionBar.barMenuID)
			local barMenu2 = companionHealthBars.mainHUD.menu:findChild(companionBar.barMenuID.."m")
			local barMenu3 = companionHealthBars.mainHUD.menu:findChild(companionBar.barMenuID.."f")
			if labelMenu ~= nil and barMenu ~= nil and barMenu0 ~= nil then
				labelMenu:destroy()
                barMenu0.parent.parent:destroy()
				barMenu.parent.parent.parent:destroy()
				--barMenu2:destroy()
				--barMenu3:destroy()
				companionHealthBars.healthBars[companionBar.companionRef] = nil
				--labelMenu = nil
				--barMenu = nil

			else
				log:error("Failed to find and destroy health bar for %q", companionRefID)
			end
		end
	end
end

local function createParentMenu()
	--Create the menu that holds the individual health bars and set some initial settings for it
	local menuID = tes3ui.registerID("CompanionHealthBars:Menu")
	if menuID ~= nil then
		local mainHUDMenu = companionHealthBars.mainHUD.menu
		local menuElement = menuCompanion:createRect{ id = menuID, { 1.0, 1.0, 1.0 } }
		if menuElement ~= nil then
			--Auto adjust dimensions to fit the health bars
			menuElement.autoHeight = true
			menuElement.autoWidth = true

			--Propagate downwards as we add bars
			menuElement.flowDirection = "top_to_bottom"
			--Make it a bit transparent
            menuElement.alpha = cf.HUDBackgroundAlpha / 100
			--Add some padding so it overlaps the bars a bit
			menuElement.paddingAllSides = 4
            if cf.mouseDragging and not (seph and cf.sephIntegration) then
			    --Register for the events needed to allow repositioning the menu
			    --Enable mouse capture in case cursor moves off menu while dragging
			    menuElement:registerAfter("mouseDown", function()
				    tes3ui.captureMouseDrag(true)
			    end)
			    --Set menu position to current mouse position while still dragging
			    menuElement:registerAfter("mouseStillPressed", function(e)
				    --Clamping position to account for the ~10px frame at the edges of the screen
				    menuCompanion.absolutePosAlignX = math.clamp(((mainHUDMenu.width * 0.5) + e.data0), 0, mainHUDMenu.width) / mainHUDMenu.width
				    menuCompanion.absolutePosAlignY = 1.0 - math.clamp(((mainHUDMenu.height * 0.5) + e.data1), 0, mainHUDMenu.height) / mainHUDMenu.height
				    mainHUDMenu:updateLayout()
			    end)
			    --Release mouse capture after we're done with it and save the new position
			    menuElement:registerAfter("mouseRelease", function()
				    tes3ui.captureMouseDrag(false)
                    cf.HUDPositionX = menuCompanion.absolutePosAlignX * 100
                    cf.HUDPositionY = menuCompanion.absolutePosAlignY * 100
				    mwse.saveConfig(config.configPath, cf)
			    end)
            end
			--Cache the info in our main table so we don't need to recreate this menu more than needed
			companionHealthBars.mainHealthBarMenu = { id = menuID, menu = menuElement }
		end
	end
	return (companionHealthBars.mainHealthBarMenu ~= nil and companionHealthBars.mainHealthBarMenu.menu ~= nil)
end

local function updateHealthBarMenu(companions)
	--Create our main menu if we don't have one yet
	if companionHealthBars.mainHealthBarMenu ~= nil or createParentMenu() == true then
		--Initialize subtable if it hasn't been already
		companionHealthBars.healthBars = companionHealthBars.healthBars or {}
		--Remove old health bars for invalid companions and cull companions list of companions already with bars
		removeExpiredHealthBars(companions)
		--Create bars for anyone remaining in companion list
		createNewHealthBars(companions)
		--Call updateLayout on the main health bar menu to update for any added/removed bars
		--companionHealthBars.mainHealthBarMenu.menu:updateLayout()
        if companionHealthBars.mainHealthBarMenu and companionHealthBars.mainHealthBarMenu.menu then
            companionHealthBars.mainHealthBarMenu.menu:updateLayout()
        end
		--Update the health values
		updateAllHealthBarValues()
	end
end

local function getMainHUD()
	--Try to get the menu for the game's main HUD that we'll be embedding our menu in
	local hudMenuID = tes3ui.registerID("MenuMulti")
	if hudMenuID ~= nil then
		local hudMenuElement = tes3ui.findMenu(hudMenuID)
		if hudMenuElement ~= nil then
			--Cache it in the main table for later use
			companionHealthBars.mainHUD = { id = hudMenuID, menu = hudMenuElement }
		end
	end
	return (companionHealthBars.mainHUD ~= nil and companionHealthBars.mainHUD.menu ~= nil)
end

local function createHUDCompanion(e)
    if not e.newlyCreated then return end
    menuCompanion = e.element:createRect({ id = hudCompanionId })
    menuCompanion.color = {0.0, 0.0, 0.0}
    menuCompanion.alpha = 0
    menuCompanion.autoWidth = true
    menuCompanion.autoHeight = true
    menuCompanion.flowDirection = "top_to_bottom"
    if not (seph and cf.sephIntegration) then
        menuCompanion.absolutePosAlignX = cf.HUDPositionX / 100
        menuCompanion.absolutePosAlignY = cf.HUDPositionY / 100
    end
end
event.register(tes3.event.uiActivated, createHUDCompanion, { filter = "MenuMulti" })

local companionTable = {}
local function companionCheck()
	--Only update if not in menu mode.
	if tes3ui.menuMode() == false then
		if companionHealthBars.mainHUD ~= nil or getMainHUD() == true then
			--Create a list of player's current valid companions
			for mobileActor in tes3.iterate(tes3.mobilePlayer.friendlyActors) do
				if (validCompanionCheck(mobileActor)) then
					companionTable[#companionTable + 1] = mobileActor.reference
				end
			end
			--Only update things if we found at least one valid companion
			if #companionTable ~= 0 then
				updateHealthBarMenu(companionTable)
				table.clear(companionTable)
			--Otherwise destroy the main health bar menu container and any of its child menus
			elseif companionHealthBars.mainHealthBarMenu ~= nil then
				companionHealthBars.mainHealthBarMenu.menu:destroy()
				companionHealthBars.mainHealthBarMenu = nil
				--Ensure the healthBar table is empty since the validCompanionCheck is occasionally wrong during cell changes
				table.clear(companionHealthBars.healthBars)
				--Update the main HUD
				companionHealthBars.mainHUD.menu:updateLayout()
			end
		else
			log:error("Error getting mainHUD.")
		end
	end
end

--If the actor passed in has a health bar, update the values on it
local function updateHealthBarValues(npcReference)
    local healthBars = companionHealthBars.healthBars
    if not healthBars then return end
    local npcBar = healthBars[npcReference]
    if not npcBar then return end
    local npcHealth = npcReference.mobile and npcReference.mobile.health
    if not npcHealth then return end

    if npcBar.barMenu and npcBar.barMenu.widget then
        npcBar.barMenu.widget.max = npcHealth.base
        npcBar.barMenu.widget.current = npcHealth.current
    end
    if npcBar.barMenu0 and npcBar.barMenu0.widget then
        npcBar.barMenu0.widget.max = npcHealth.base
        npcBar.barMenu0.widget.current = npcHealth.current
    end

end

--Update health bar values on damage being taken
local function damagedCallback(e)
	updateHealthBarValues(e.reference)
end

--Update health bar values on restore health spelltick
local function spellTickCallback(e)
	if e.effectId == tes3.effect.restoreHealth then
		updateHealthBarValues(e.target)
	end
end

function mcm.updatePosition()
    if seph and cf.sephIntegration then return end
    if menuCompanion then
        menuCompanion.absolutePosAlignX = cf.HUDPositionX / 100
        menuCompanion.absolutePosAlignY = cf.HUDPositionY / 100
        menuCompanion:updateLayout()
    end
end

function mcm.updateBarBgAlpha()
    if not companionHealthBars.healthBars then return end
    for _, companionBar in pairs(companionHealthBars.healthBars) do
        companionBar.barMenu0.parent.alpha = cf.BarBackgroundAlpha / 100
        companionBar.barMenu.parent.alpha = cf.BarBackgroundAlpha / 100
        companionBar.barMenu2.parent.alpha = cf.BarBackgroundAlpha / 100
        companionBar.barMenu3.parent.alpha = cf.BarBackgroundAlpha / 100
        companionBar.barMenu4.parent.alpha = cf.BarBackgroundAlpha / 100
    end
end

function mcm.updateNameplateBgAlpha()
    if not companionHealthBars.healthBars then return end
    for _, companionBar in pairs(companionHealthBars.healthBars) do
        companionBar.nameplate.parent.alpha = cf.NameBackgroundAlpha / 100
    end
end

function mcm.updateCompassBgAlpha()
    if not companionHealthBars.healthBars then return end
    for _, companionBar in pairs(companionHealthBars.healthBars) do
        companionBar.compassSlot.alpha = cf.compassBgAlpha / 100
    end
end

function mcm.updateBgAlpha()
    if companionHealthBars.mainHealthBarMenu and companionHealthBars.mainHealthBarMenu.menu then
        companionHealthBars.mainHealthBarMenu.menu.alpha = cf.HUDBackgroundAlpha / 100
        companionHealthBars.mainHealthBarMenu.menu:updateLayout()
    end
end

function mcm.updateIconBgAlpha()
    if not companionHealthBars.healthBars then return end
    for _, companionBar in pairs(companionHealthBars.healthBars) do
        if companionBar.image then
            companionBar.image.alpha = cf.iconBackgroundAlpha / 100
        end
        if companionBar.weaponFillBar then
            companionBar.weaponFillBar.parent.alpha = cf.iconBackgroundAlpha / 100
        end
    end
end

function mcm.updateShowValues()
    if not companionHealthBars.healthBars then return end
    for _, companionBar in pairs(companionHealthBars.healthBars) do
        if companionBar.barMenu0 then
            companionBar.barMenu0.widget.showText = cf.showValuesHealth
        end
        if companionBar.barMenu then
            companionBar.barMenu.widget.showText = cf.showValuesHealth
        end
        if companionBar.barMenu2 then
            companionBar.barMenu2.widget.showText = cf.showValuesMagicka
        end
        if companionBar.barMenu3 then
            companionBar.barMenu3.widget.showText = cf.showValuesFatigue
        end
        if companionBar.barMenu4 then
            companionBar.barMenu4.widget.showText = cf.showValuesEncumb
        end
    end
end

function mcm.updateSlotPosition()
    if not companionHealthBars.healthBars then return end
    for _, companionBar in pairs(companionHealthBars.healthBars) do
        if companionBar.block then
            if cf.weaponSlot then
                if cf.weaponSlotPos == "left" then
                    companionBar.block:reorderChildren(0, companionBar.blockWeapon, 1)
                elseif cf.weaponSlotPos == "right" then
                companionBar.block:reorderChildren(2, companionBar.blockWeapon, 1)
                end
            end
        end
    end
end

function mcm.updateWeaponSlotAlign()
    if not companionHealthBars.healthBars then return end
    for _, companionBar in pairs(companionHealthBars.healthBars) do
        if companionBar.blockWeapon then
            companionBar.blockWeapon.absolutePosAlignY = cf.weaponSlotAlignY --0.5
        end
    end
end

function mcm.updateBarBlockAlign()
    if not companionHealthBars.healthBars then return end
    for _, companionBar in pairs(companionHealthBars.healthBars) do
        if companionBar.block2 then
            companionBar.block2.absolutePosAlignY = cf.barBlockAlignY
        end
    end
end

function mcm.updateHUDSize()
    if not companionHealthBars.healthBars then return end

    local sizes = calculateSizes()
    local nameBgHeight = sizes.nameBgHeight
    local BarWidth   = sizes.BarWidth
    local BarHeight  = sizes.BarHeight
    local blockWidth = sizes.blockWidth
    local blockHeight = sizes.blockHeight
    local SlotWidth  = sizes.SlotWidth
    local SlotHeight = sizes.SlotHeight
    local AltBarWidth = sizes.AltBarWidth
    local blockSlotHeight = sizes.blockSlotHeight

    for _, companionBar in pairs(companionHealthBars.healthBars) do
        if companionBar.labelMenu then
        companionBar.labelMenu.borderTop = cf.companionSpacing
        end
        if companionBar.compassSlot then
            --companionBar.compassSlot.parent.borderAllSides = cf.blockSpacing
            companionBar.compassSlot.parent.borderLeft = cf.blockSpacing
            companionBar.compassSlot.parent.borderRight = cf.blockSpacing
            companionBar.compassSlot.parent.visible = cf.compassSlot
        end
        if companionBar.nameplate then
            companionBar.nameplate.parent.height = nameBgHeight
            --companionBar.nameplate.parent.borderAllSides = cf.blockSpacing
            companionBar.nameplate.parent.borderLeft = cf.blockSpacing
        end
        if companionBar.barMenu0 then
            companionBar.barMenu0.parent.borderAllSides = cf.blockSpacing
            companionBar.barMenu0.parent.width = AltBarWidth
            companionBar.barMenu0.parent.height = cf.healthBarHeight
            companionBar.barMenu0.parent.visible = cf.healthBarPos == "separate"
            companionBar.barMenu0.width = AltBarWidth
            companionBar.barMenu0.height = cf.healthBarHeight
        end
        if companionBar.block then
        companionBar.block.width = blockWidth
        companionBar.block.height = blockHeight
        end
        if companionBar.block2 then
            companionBar.block2.width = BarWidth
            companionBar.block2.height = BarHeight
            companionBar.block2.borderAllSides = cf.blockSpacing
        end
        if companionBar.barMenu then
            companionBar.barMenu.parent.width = cf.healthBarWidth
            companionBar.barMenu.parent.height = cf.healthBarHeight
            companionBar.barMenu.width = cf.healthBarWidth
            companionBar.barMenu.height = cf.healthBarHeight
            companionBar.barMenu.parent.visible = cf.healthBarPos == "combined"
        end
        if companionBar.barMenu2 then
            companionBar.barMenu2.parent.width = cf.magickaBarWidth
            companionBar.barMenu2.parent.height = cf.magickaBarHeight
            companionBar.barMenu2.width = cf.magickaBarWidth
            companionBar.barMenu2.height = cf.magickaBarHeight
            companionBar.barMenu2.parent.visible = cf.magickaBar
        end
        if companionBar.barMenu3 then
            companionBar.barMenu3.parent.width = cf.fatigueBarWidth
            companionBar.barMenu3.parent.height = cf.fatigueBarHeight
            companionBar.barMenu3.width = cf.fatigueBarWidth
            companionBar.barMenu3.height = cf.fatigueBarHeight
            companionBar.barMenu3.parent.visible = cf.fatigueBar
        end
        if companionBar.barMenu4 then
            companionBar.barMenu4.parent.width = cf.encumbBarWidth
            companionBar.barMenu4.parent.height = cf.encumbBarHeight
            companionBar.barMenu4.width = cf.encumbBarWidth
            companionBar.barMenu4.height = cf.encumbBarHeight
            companionBar.barMenu4.parent.visible = cf.encumbBar
        end
        if companionBar.blockWeapon then
            companionBar.blockWeapon.width = SlotWidth
            companionBar.blockWeapon.height = blockSlotHeight
            companionBar.blockWeapon.visible = cf.weaponSlot
            companionBar.blockWeapon.borderAllSides = cf.blockSpacing
        end
        if companionBar.weaponFillBar then
            companionBar.weaponFillBar.parent.width = SlotWidth
            companionBar.weaponFillBar.parent.height = cf.weaponBarHeight
            companionBar.weaponFillBar.width = SlotWidth
            companionBar.weaponFillBar.height = cf.weaponBarHeight
            companionBar.weaponFillBar.parent.visible = cf.weaponBar
        end
        if companionBar.image then
            companionBar.image.width = cf.SlotIconSize
            companionBar.image.height = cf.SlotIconSize
            companionBar.image.parent.width = SlotWidth
            companionBar.image.parent.height = SlotHeight
            --companionBar.image.parent.visible = cf.weaponSlot
            --companionBar.image.parent.borderAllSides = cf.blockSpacing
        end
        if companionBar.image1 then
            companionBar.image1.width = cf.SlotIconSize
            companionBar.image1.height = cf.SlotIconSize
            companionBar.image1.scaleMode = true
        end
        if companionBar.image2 then
            companionBar.image2.width = cf.SlotIconSize
            companionBar.image2.height = cf.SlotIconSize
            companionBar.image2.scaleMode = true
        end
    end
end

local companionCheckTimer
local eventsRegistered = false
--Function for reinitializing our timer and events. Called on initial game loaded event and after our mcm menu is closed to reflect any potential option changes
function mcm.updateOptions()
    log:info("updateOptions called")
	if companionCheckTimer ~= nil then
		companionCheckTimer:cancel()
	end
	companionCheckTimer = timer.start({ duration = cf.pollRate, callback = companionCheck, iterations = -1 })

	if not cf.enableEvents and eventsRegistered == true then
		event.unregister("damaged", damagedCallback)
		event.unregister("spellTick", spellTickCallback)
		eventsRegistered = false
	elseif cf.enableEvents and eventsRegistered == false then
		event.register("damaged", damagedCallback)
		event.register("spellTick", spellTickCallback)
		eventsRegistered = true
	end
    mcm.updatePosition()
    mcm.updateBarBgAlpha()
    mcm.updateNameplateBgAlpha()
    mcm.updateCompassBgAlpha()
    mcm.updateBgAlpha()
    mcm.updateIconBgAlpha()
    mcm.updateShowValues()
    mcm.updateSlotPosition()
    mcm.updateWeaponSlotAlign()
    mcm.updateBarBlockAlign()
    mcm.updateHUDSize()
end

local function tooltips()
    if not tes3.menuMode() then return end
    if not companionHealthBars.healthBars then return end
	for _, companionBar in pairs(companionHealthBars.healthBars) do
		local companionRef = companionBar.companionRef
		local image = companionBar.image
		if not companionRef or not companionRef:isValid() or not companionRef.mobile then return end
		local weapon = companionRef.mobile.readiedWeapon
		local magic1 = companionRef.mobile.currentEnchantedItem
		local magic2 = companionRef.mobile.currentSpell
        local EquippedWeapon = getEquippedWeapon(companionRef)
        if weapon and weapon.object then
            image:register(tes3.uiEvent.help, function()
                tes3ui.createTooltipMenu({ item = weapon.object, itemData = weapon.itemData})
            end)
        elseif magic1 and magic1.object then
            image:register(tes3.uiEvent.help, function()
                tes3ui.createTooltipMenu({ item = magic1.object, itemData = magic1.itemData})
            end)
        elseif magic2 then
            image:register(tes3.uiEvent.help, function()
                tes3ui.createTooltipMenu({ spell = magic2 })
            end)
        elseif EquippedWeapon and EquippedWeapon.object then
            image:register(tes3.uiEvent.help, function()
                tes3ui.createTooltipMenu({ item = EquippedWeapon.object, itemData = EquippedWeapon.itemData})
            end)
        else
            -- рукопашный бой
            image:register(tes3.uiEvent.help, function()
                local toolTip = tes3ui.createTooltipMenu()
                local toolTipBlock = toolTip:createRect()
                toolTipBlock.autoHeight = true
                toolTipBlock.autoWidth = true
                toolTipBlock.flowDirection = "left_to_right"
                local image = toolTipBlock:createImage({path = "Icons\\k\\Stealth_HandToHand.tga"})
                image.scaleMode = true
                image.width = 32
                image.height = 32
                local Label = toolTipBlock:createLabel{ text = i18n("toolTip.Label") }
                Label.absolutePosAlignY = 0.5
                Label.borderLeft = 8
            end)
        end
    end
end

local function initialized()
    if seph and cf.sephIntegration then
        seph:registerElement(
        "HUD_Companion",
        i18n("mcm.modname"),
        {
        positionX = 0,
        positionY = 0,
        visible = true
        },
        {
        position = true,
        --visibility = true,
        })
    end

    event.register("loaded", mcm.updateOptions)
    event.register("load", (function() table.clear(companionHealthBars) end))
    event.register("mouseAxis", tooltips)

    log:info("Version: "..config.modVersion.." Initialized!")
end
event.register("initialized", initialized)