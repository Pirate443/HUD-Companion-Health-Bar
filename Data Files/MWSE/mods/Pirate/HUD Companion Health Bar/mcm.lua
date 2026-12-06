local i18n = mwse.loadTranslations("Pirate.HUD Companion Health Bar")
local config = require("Pirate.HUD Companion Health Bar.config")
local presets = require("Pirate.HUD Companion Health Bar.presets")
local log = mwse.Logger.new()
local mcm = {}

local presetData = {
    presetName = ""
}

local weaponSlotPosDropdown
local HealthBarPosDropdown
local presetNameInput
local presetDropdown
local weaponSlotAlignYDropdown
local barBlockAlignYDropdown

local function addSideBar(component)
    component.sidebar:createCategory(i18n("mcm.modname")..i18n("mcm.version")..(config.modVersion or (i18n("mcm.metadata.eror"))))
    component.sidebar:createInfo{ text = i18n("mcm.ModDescription") }

    local linksCategory = component.sidebar:createCategory(i18n("mcm.Links"))
    linksCategory:createHyperLink{
        text = i18n("mcm.Nexus"),
        url = "https://www.nexusmods.com/morrowind/mods/60242"
    }
    linksCategory:createHyperLink{
        text = i18n("mcm.FullRest"),
        url = "https://www.fullrest.ru/files/interfeys-zdorovya-kompanonov"
    }
    linksCategory:createHyperLink{
        text = i18n("mcm.TESAll"),
        url = "https://tesall.ru/files/file/14646-interfeys-zdorovya-kompanonov/"
    }

    local creditsCategory = component.sidebar:createCategory(i18n("mcm.Credits"))
    creditsCategory:createHyperLink{
        text = i18n("mcm.Pirate"),
        url = "https://www.nexusmods.com/profile/Pirate443",
    }
    creditsCategory:createHyperLink{
        text = i18n("mcm.Spammer21"),
        url = "https://www.nexusmods.com/profile/Spammer21",
    }
    creditsCategory:createHyperLink{
        text = i18n("mcm.Mesafoo"),
        url = "https://www.nexusmods.com/profile/mesafoo",
    }
    creditsCategory:createHyperLink{
        text = i18n("mcm.Shanjaq"),
        url = "https://www.nexusmods.com/profile/AstralJam8",
    }

    --creditsCategory:createInfo{ text = credit.text }
end

local function registerMCM()
    local template = mwse.mcm.createTemplate{ name = i18n("mcm.modname"),
    --headerImagePath = "textures/headerImageName.dds"
    }

    template.onClose = function ()
        mwse.saveConfig(config.configPath, config.mcm)
        mcm.updateOptions()
    end
    --template:saveOnClose(config.configPath, config.mcm)
    template:register()
        
    local generalPage = template:createSideBarPage { label = i18n("mcm.generalSettings"), showReset = true, showDefaultSetting = true }
    addSideBar(generalPage)

    local displayHUDCompanion = generalPage:createCategory{
    label = i18n("mcm.HealthBars.label"),
    description = i18n("mcm.HealthBars.desc"),
    }

    if tes3.isLuaModActive("seph.hudCustomizer") then
        displayHUDCompanion:createYesNoButton {
            label = i18n("mcm.seph.YesNo.label"),
            description = i18n("mcm.seph.YesNo.desc"),
            defaultSetting = config.mcmDefault.sephIntegration,
            restartRequired = true,
            variable = mwse.mcm.createTableVariable{ id = "sephIntegration", table = config.mcm }
        }
    end

    displayHUDCompanion:createSlider{
        label = i18n("mcm.HUD.PosX.label") .. " %s%%",
        description = i18n("mcm.HUD.PosX.desc"),
        defaultSetting = config.mcmDefault.HUDPositionX,
        min = 0,
        max = 100,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "HUDPositionX", table = config.mcm},
        callback = function()
            mcm.updatePosition()
        end
    }

    displayHUDCompanion:createSlider{
        label = i18n("mcm.HUD.PosY.label") .. " %s%%",
        description = i18n("mcm.HUD.PosY.desc"),
        defaultSetting = config.mcmDefault.HUDPositionY,
        min = 0,
        max = 100,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "HUDPositionY", table = config.mcm},
        callback = function()
            mcm.updatePosition()
        end
    }

    displayHUDCompanion:createYesNoButton {
        label = i18n("mcm.drag.YesNo.label"),
        description = i18n("mcm.drag.YesNo.desc"),
        defaultSetting = config.mcmDefault.mouseDragging,
        restartRequired = true,
        variable = mwse.mcm.createTableVariable{ id = "mouseDragging", table = config.mcm }
    }

    local UpdateHealthBars = generalPage:createCategory{
    label = i18n("mcm.UpdateHealthBars.label"),
    description = i18n("mcm.UpdateHealthBars.desc"),
    }

    UpdateHealthBars:createSlider{
        label = i18n("mcm.UpdateInterval.label") .. " %s " .. i18n("mcm.MS"),
        description = i18n("mcm.UpdateInterval.desc"),
        defaultSetting = config.mcmDefault.pollRate,
        min = 1,
        max = 5,
        step = 1,
        jump = 1,
        variable = mwse.mcm.createTableVariable{id = "pollRate", table = config.mcm}
    }

    UpdateHealthBars:createOnOffButton {
        label = i18n("mcm.eventUpdate.label"),
        description = i18n("mcm.eventUpdate.desc"),
        defaultSetting = config.mcmDefault.enableEvents,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "enableEvents", table = config.mcm }
    }

    local miscSetting = generalPage:createCategory{
    label = i18n("mcm.debug.label"),
    description = i18n("mcm.debug.desc"),
    }

    miscSetting:createLogLevelOptions{
        defaultSetting = config.mcmDefault.logLevel,
        variable = mwse.mcm.createTableVariable{id = "logLevel", table = config.mcm},
        callback = function(self)
            log.level = self.variable.value
        end
    }

    local presetsPage = template:createSideBarPage { label = i18n("mcm.presets.page.label"), showReset = true, showDefaultSetting = true }
    addSideBar(presetsPage)

    local presetsCategory = presetsPage:createCategory{
        label = i18n("mcm.presets.cat.label"),
        description = i18n("mcm.presets.cat.desc"),
    }

    presetDropdown = presetsCategory:createDropdown{
        label = i18n("mcm.presets.select.label"),
        description = i18n("mcm.presets.select.desc"),
        defaultSetting = config.mcmDefault.selectedPreset,
        options = presets.getOptions(),
        variable = mwse.mcm.createTableVariable{ id = "selectedPreset", table = config.mcm }
    }

    presetsCategory:createButton{
        buttonText = i18n("mcm.presets.load.label"),
        description = i18n("mcm.presets.load.desc"),
        callback = function()
            presets.load()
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
            if weaponSlotPosDropdown then
                weaponSlotPosDropdown.selectedOption = nil
            end
            if HealthBarPosDropdown then
                HealthBarPosDropdown.selectedOption = nil
            end
            if weaponSlotAlignYDropdown then
                weaponSlotAlignYDropdown.selectedOption = nil
            end
            if barBlockAlignYDropdown then
                barBlockAlignYDropdown.selectedOption = nil
            end
            if presetNameInput then
            local data = presets.loadPresetData(config.mcm.selectedPreset)
                presetNameInput.variable.value = data.presetName
            end
            if template and presetsPage then
                template:clickTab(presetsPage)
            end
        end
    }

    presetNameInput = presetsCategory:createTextField{
        label = i18n("mcm.presets.name.label"),
        description = i18n("mcm.presets.name.desc"),
        variable = mwse.mcm.createTableVariable{ id = "presetName", table = presetData },
    }

    presetsCategory:createButton{
        buttonText = i18n("mcm.presets.save.label"),
        description = i18n("mcm.presets.save.desc"),
        callback = function()
            local presetName = presetNameInput.variable.value or ""
            if presetName == "" then
                tes3ui.showMessageMenu({
                    message = i18n("mcm.presets.save.empty"),
                    buttons = { { text = i18n("mcm.presets.delete.ok") } }
                })
                return
            end
            if presets.isProtected(presetName) then
                tes3ui.showMessageMenu({
                    message = i18n("mcm.presets.save.protected"),
                    buttons = { { text = i18n("mcm.presets.delete.ok") } }
                })
                return
            end
            if presets.save(presetName) then
                tes3.messageBox(i18n("mcm.presets.save.msg") .. " " .. presetName)
                if presetDropdown then
                    presetDropdown.options = presets.getOptions()
                    presetDropdown.selectedOption = nil
                end
                if template and presetsPage then
                    template:clickTab(presetsPage)
                end
            else
                tes3.messageBox(i18n("mcm.presets.save.error"))
            end
        end
    }

    presetsCategory:createButton{
        buttonText = i18n("mcm.presets.delete.label"),
        description = i18n("mcm.presets.delete.desc"),
        callback = function()
            local presetName = presetDropdown.variable.value or ""
            if presetName == "" then
                tes3ui.showMessageMenu({
                    message = i18n("mcm.presets.delete.notfound"),
                    buttons = { { text = i18n("mcm.presets.delete.ok") } }
                })
                return
            end
            if presets.isProtected(presetName) then
                tes3ui.showMessageMenu({
                    message = i18n("mcm.presets.delete.protected"),
                    buttons = { { text = i18n("mcm.presets.delete.ok") } }
                })
                return
            end
            tes3ui.showMessageMenu({
                message = i18n("mcm.presets.delete.confirm") .. " " .. presetName .. "?",
                buttons = {
                    {
                        text = i18n("mcm.presets.delete.yes"),
                        callback = function()
                            presets.delete(presetName)
                            if presetDropdown then
                                presetDropdown.options = presets.getOptions()
                                presetDropdown.selectedOption = nil
                            end
                            if presetNameInput then
                                presetNameInput.variable.value = ""
                            end
                            if template and presetsPage then
                                template:clickTab(presetsPage)
                            end
                            tes3.messageBox(i18n("mcm.presets.delete.msg") .. " " .. presetName)
                        end
                    },
                    {
                        text = i18n("mcm.presets.delete.no")
                    }
                }
            })
        end
    }

    local detailedPage = template:createSideBarPage { label = i18n("mcm.detailed.page.label"), showReset = true, showDefaultSetting = true }
    addSideBar(detailedPage)

    local category1 = detailedPage:createCategory{
    label = i18n("mcm.category1.label"),
    description = i18n("mcm.category1.desc"),
    }

    category1:createSlider{
        label = i18n("mcm.HUD.BgAlpha.label") .. " %s%%",
        description = i18n("mcm.HUD.BgAlpha.desc"),
        defaultSetting = config.mcmDefault.HUDBackgroundAlpha,
        restartRequired = false,
        min = 0,
        max = 100,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{ id = "HUDBackgroundAlpha", table = config.mcm },
        callback = function()
            mcm.updateBgAlpha()
        end
    }

    category1:createSlider{
        label = i18n("mcm.block.Spacing.label"),
        description = i18n("mcm.block.Spacing.desc"),
        defaultSetting = config.mcmDefault.blockSpacing,
        min = 0,
        max = 5,
        step = 1,
        jump = 1,
        variable = mwse.mcm.createTableVariable{id = "blockSpacing", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category1:createSlider{
        label = i18n("mcm.comp.Spacing.label"),
        description = i18n("mcm.comp.Spacing.desc"),
        defaultSetting = config.mcmDefault.companionSpacing,
        min = 0,
        max = 7,
        step = 1,
        jump = 1,
        variable = mwse.mcm.createTableVariable{id = "companionSpacing", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    local category2 = detailedPage:createCategory{
    label = i18n("mcm.category2.label"),
    --description = i18n("mcm.category2.desc"),
    }

    category2:createSlider{
        label = i18n("mcm.name.BgAlpha.label") .. " %s%%",
        description = i18n("mcm.name.BgAlpha.desc"),
        defaultSetting = config.mcmDefault.NameBackgroundAlpha,
        restartRequired = false,
        min = 0,
        max = 100,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{ id = "NameBackgroundAlpha", table = config.mcm },
        callback = function()
            mcm.updateNameplateBgAlpha()
        end
    }

    category2:createOnOffButton {
        label = i18n("mcm.compass.OnOff.label"),
        description = i18n("mcm.compass.OnOff.desc"),
        defaultSetting = config.mcmDefault.compassSlot,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "compassSlot", table = config.mcm },
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category2:createSlider{
        label = i18n("mcm.compass.BgAlpha.label") .. " %s%%",
        description = i18n("mcm.compass.BgAlpha.desc"),
        defaultSetting = config.mcmDefault.compassBgAlpha,
        restartRequired = false,
        min = 0,
        max = 100,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{ id = "compassBgAlpha", table = config.mcm },
        callback = function()
            mcm.updateCompassBgAlpha()
        end
    }

    local category3 = detailedPage:createCategory{
    label = i18n("mcm.category3.label"),
    --description = i18n("mcm.category3.desc"),
    }

    HealthBarPosDropdown = category3:createDropdown {
        label = i18n("mcm.HealthBar.Pos.label"),
        description = i18n("mcm.HealthBar.Pos.desc"),
        defaultSetting = config.mcmDefault.healthBarPos,
        options  = {
            { label = i18n("mcm.HealthBar.Pos.combined"), value = "combined" },
            { label = i18n("mcm.HealthBar.Pos.separate"), value = "separate" },
        },
        variable = mwse.mcm.createTableVariable { id = "healthBarPos", table = config.mcm },
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category3:createOnOffButton {
        label = i18n("mcm.showValuesHealth.label"),
        description = i18n("mcm.showValuesHealth.desc"),
        defaultSetting = config.mcmDefault.showValuesHealth,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "showValuesHealth", table = config.mcm },
        callback = function()
            mcm.updateShowValues()
        end
    }

    category3:createSlider{
        label = i18n("mcm.healthBarWidth.label"),
        description = i18n("mcm.healthBarWidth.desc"),
        defaultSetting = config.mcmDefault.healthBarWidth,
        restartRequired = false,
        min = 30,
        max = 200,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "healthBarWidth", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category3:createSlider{
        label = i18n("mcm.healthBarHeight.label"),
        description = i18n("mcm.healthBarHeight.desc"),
        defaultSetting = config.mcmDefault.healthBarHeight,
        restartRequired = false,
        min = 5,
        max = 32,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "healthBarHeight", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    local category4 = detailedPage:createCategory{
    label = i18n("mcm.category4.label"),
    --description = i18n("mcm.category4.desc"),
    }

    category4:createOnOffButton {
        label = i18n("mcm.magickaBar.label"),
        description = i18n("mcm.magickaBar.desc"),
        defaultSetting = config.mcmDefault.magickaBar,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "magickaBar", table = config.mcm },
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category4:createOnOffButton {
        label = i18n("mcm.showValuesMagicka.label"),
        description = i18n("mcm.showValuesMagicka.desc"),
        defaultSetting = config.mcmDefault.showValuesMagicka,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "showValuesMagicka", table = config.mcm },
        callback = function()
            mcm.updateShowValues()
        end
    }

    category4:createSlider{
        label = i18n("mcm.magickaBarWidth.label"),
        description = i18n("mcm.magickaBarWidth.desc"),
        defaultSetting = config.mcmDefault.magickaBarWidth,
        restartRequired = false,
        min = 30,
        max = 200,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "magickaBarWidth", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category4:createSlider{
        label = i18n("mcm.magickaBarHeight.label"),
        description = i18n("mcm.magickaBarHeight.desc"),
        defaultSetting = config.mcmDefault.magickaBarHeight,
        restartRequired = false,
        min = 5,
        max = 32,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "magickaBarHeight", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    local category5 = detailedPage:createCategory{
    label = i18n("mcm.category5.label"),
    --description = i18n("mcm.category5.desc"),
    }

    category5:createOnOffButton {
        label = i18n("mcm.fatigueBar.label"),
        description = i18n("mcm.fatigueBar.desc"),
        defaultSetting = config.mcmDefault.fatigueBar,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "fatigueBar", table = config.mcm },
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category5:createOnOffButton {
        label = i18n("mcm.showValuesFatigue.label"),
        description = i18n("mcm.showValuesFatigue.desc"),
        defaultSetting = config.mcmDefault.showValuesFatigue,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "showValuesFatigue", table = config.mcm },
        callback = function()
            mcm.updateShowValues()
        end
    }

    category5:createSlider{
        label = i18n("mcm.fatigueBarWidth.label"),
        description = i18n("mcm.fatigueBarWidth.desc"),
        defaultSetting = config.mcmDefault.fatigueBarWidth,
        restartRequired = false,
        min = 30,
        max = 200,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "fatigueBarWidth", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category5:createSlider{
        label = i18n("mcm.fatigueBarHeight.label"),
        description = i18n("mcm.fatigueBarHeight.desc"),
        defaultSetting = config.mcmDefault.fatigueBarHeight,
        restartRequired = false,
        min = 5,
        max = 32,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "fatigueBarHeight", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    local categoryEncumb = detailedPage:createCategory{
    label = i18n("mcm.categoryEncumb.label"),
    --description = i18n("mcm.categoryEncumb.desc"),
    }

    categoryEncumb:createOnOffButton {
        label = i18n("mcm.encumbBar.label"),
        description = i18n("mcm.encumbBar.desc"),
        defaultSetting = config.mcmDefault.encumbBar,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "encumbBar", table = config.mcm },
        callback = function()
            mcm.updateHUDSize()
        end
    }

    categoryEncumb:createOnOffButton {
        label = i18n("mcm.showValuesEncumb.label"),
        description = i18n("mcm.showValuesEncumb.desc"),
        defaultSetting = config.mcmDefault.showValuesEncumb,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "showValuesEncumb", table = config.mcm },
        callback = function()
            mcm.updateShowValues()
        end
    }

    categoryEncumb:createSlider{
        label = i18n("mcm.encumbBarWidth.label"),
        description = i18n("mcm.encumbBarWidth.desc"),
        defaultSetting = config.mcmDefault.encumbBarWidth,
        restartRequired = false,
        min = 30,
        max = 200,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "encumbBarWidth", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    categoryEncumb:createSlider{
        label = i18n("mcm.encumbBarHeight.label"),
        description = i18n("mcm.encumbBarHeight.desc"),
        defaultSetting = config.mcmDefault.encumbBarHeight,
        restartRequired = false,
        min = 5,
        max = 32,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "encumbBarHeight", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    local category6 = detailedPage:createCategory{
    label = i18n("mcm.category6.label"),
    --description = i18n("mcm.category6.desc"),
    }

    category6:createSlider{
        label = i18n("mcm.Bar.BgAlpha.label") .. " %s%%",
        description = i18n("mcm.Bar.BgAlpha.desc"),
        defaultSetting = config.mcmDefault.BarBackgroundAlpha,
        restartRequired = false,
        min = 0,
        max = 100,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{ id = "BarBackgroundAlpha", table = config.mcm },
        callback = function()
            mcm.updateBarBgAlpha()
        end
    }

    barBlockAlignYDropdown = category6:createDropdown {
        label = i18n("mcm.barBlock.AlignY.label"),
        description = i18n("mcm.barBlock.AlignY.desc"),
        defaultSetting = config.mcmDefault.barBlockAlignY,
        options  = {
            { label = i18n("mcm.barBlock.AlignY.top"), value = 0 },
            { label = i18n("mcm.barBlock.AlignY.center"), value = 0.5 },
            { label = i18n("mcm.barBlock.AlignY.bottom"), value = 1 },
        },
        variable = mwse.mcm.createTableVariable { id = "barBlockAlignY", table = config.mcm },
        callback = function()
            mcm.updateBarBlockAlign()
        end
    }

    local category7 = detailedPage:createCategory{
    label = i18n("mcm.category7.label"),
    --description = i18n("mcm.category7.desc"),
    }

    category7:createOnOffButton {
        label = i18n("mcm.weaponSlot.OnOff.label"),
        description = i18n("mcm.weaponSlot.OnOff.desc"),
        defaultSetting = config.mcmDefault.weaponSlot,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "weaponSlot", table = config.mcm },
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category7:createSlider{
        label = i18n("mcm.SloticonSize.label"),
        description = i18n("mcm.SloticonSize.desc"),
        defaultSetting = config.mcmDefault.SlotIconSize,
        restartRequired = false,
        min = 20,
        max = 96,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "SlotIconSize", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category7:createSlider{
        label = i18n("mcm.icon.BgAlpha.label") .. " %s%%",
        description = i18n("mcm.icon.BgAlpha.desc"),
        defaultSetting = config.mcmDefault.iconBackgroundAlpha,
        restartRequired = false,
        min = 0,
        max = 100,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{ id = "iconBackgroundAlpha", table = config.mcm },
        callback = function()
            mcm.updateIconBgAlpha()
        end
    }

    weaponSlotPosDropdown = category7:createDropdown {
        label = i18n("mcm.weaponSlot.Pos.label"),
        description = i18n("mcm.weaponSlot.Pos.desc"),
        defaultSetting = config.mcmDefault.weaponSlotPos,
        options  = {
            { label = i18n("mcm.weaponSlot.Pos.left"), value = "left" },
            { label = i18n("mcm.weaponSlot.Pos.right"), value = "right" },
        },
        variable = mwse.mcm.createTableVariable { id = "weaponSlotPos", table = config.mcm },
        callback = function()
            mcm.updateSlotPosition()
        end
    }

    weaponSlotAlignYDropdown = category7:createDropdown {
        label = i18n("mcm.weaponSlot.AlignY.label"),
        description = i18n("mcm.weaponSlot.AlignY.desc"),
        defaultSetting = config.mcmDefault.weaponSlotAlignY,
        options  = {
            { label = i18n("mcm.weaponSlot.AlignY.top"), value = 0 },
            { label = i18n("mcm.weaponSlot.AlignY.center"), value = 0.5 },
            { label = i18n("mcm.weaponSlot.AlignY.bottom"), value = 1 },
        },
        variable = mwse.mcm.createTableVariable { id = "weaponSlotAlignY", table = config.mcm },
        callback = function()
            mcm.updateWeaponSlotAlign()
        end
    }

    category7:createOnOffButton {
        label = i18n("mcm.weaponBar.label"),
        description = i18n("mcm.weaponBar.desc"),
        defaultSetting = config.mcmDefault.weaponBar,
        restartRequired = false,
        variable = mwse.mcm.createTableVariable{ id = "weaponBar", table = config.mcm },
        callback = function()
            mcm.updateHUDSize()
        end
    }

    category7:createSlider{
        label = i18n("mcm.weaponBarHeight.label"),
        description = i18n("mcm.weaponBarHeight.desc"),
        defaultSetting = config.mcmDefault.weaponBarHeight,
        restartRequired = false,
        min = 5,
        max = 32,
        step = 1,
        jump = 10,
        variable = mwse.mcm.createTableVariable{id = "weaponBarHeight", table = config.mcm},
        callback = function()
            mcm.updateHUDSize()
        end
    }

    local BlacklistPage = template:createExclusionsPage{
        label = i18n("mcm.CompanionBlacklist.label"),
        description = i18n("mcm.CompanionBlacklist.desc"),
        leftListLabel = i18n("mcm.CompanionBlacklist.left"),
        rightListLabel = i18n("mcm.CompanionBlacklist.right"),
        showAllBlocked = true,
        variable = mwse.mcm.createTableVariable{ id = "blackList", table = config.mcm },
        filters = {
            {
                label = i18n("mcm.CompanionBlacklist.right"),
                callback = function()
                    local list = {}
                    local macp = tes3.mobilePlayer
                    if (macp) then
                        for actor in tes3.iterate(macp.friendlyActors) do
                            if (actor ~= macp) then
                                local reference = actor.reference
                                local id = reference.id
                                if (reference.object.isInstance) then
                                    id = reference.object.baseObject.id
                                end
                                table.insert(list, id)
                            end
                        end
                    end
                    return list
                end
            },
        }
    }

end
event.register("modConfigReady", registerMCM)

return mcm