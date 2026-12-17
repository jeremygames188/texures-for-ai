local shaderName = "TVStatic"
local activeCams = {game = false, hud = false}

local shaderTime = 0.0
local isReady = false

local strengthMultiVal = 1.0
local lazyNameVal = 0.0

local masterFilters = {
    "vhs", "vhsShift", "warping", "wiggle", "wtf", "aberration", "adaptive_colors", 
    "addColor", "adjustColor", "adjustColorShader", "blendModes", "bloom", "bloom2", 
    "Blur", "blur3", "bnw", "brightness-contrast", "brimstoneCamEffects", "building", 
    "camEffects", "Chomatic", "chrom", "chromaticAbber", "ChromaticAbberation", 
    "chromatic-aberration", "chromaticPincush", "chromaticRadialBlur", "CircleDistort", 
    "colorShit", "contrast", "customBlend", "Cyber", "darkenColor", "delirium", 
    "demon_blur", "desat", "dick", "distortion", "DropShadow", "Example", "ferzyShader", 
    "flip", "Fortnite", "gaussianBlur", "glitch", "glitch4", "grayscale", "grey", 
    "hexEffect", "hexEffect-tankman", "hsv", "InverseDots", "invert", "invertColor", 
    "Light Shader", "mainPixel", "mosaic", "multiplyColor", "NewGlitch2", "pixel", 
    "pixelate", "puddle radial-blur", "rain", "rainbow", "readme", "rgb effect", 
    "rgb effect2", "rgbeffect3", "rgbsplit", "RTXLighting", "saturation", "scroll", 
    "scrollFas", "scrollRain", "sepia", "shader", "shit", "static", "subtractColor", 
    "test3", "test5", "theshader", "tuart", "TVStatic", "uh", "vcr with glitch", 
    "vcr with no glitch", "VCR", "vcrShader"
}

function onCreatePost()
    if shadersEnabled then
        initShader("game")
        initShader("hud")
        isReady = true
    end
end

function initShader(cam)
    runHaxeCode([[
        if(!game.variables.exists('cam_TVStatic_]]..cam..[[')) {
            var shader = game.createRuntimeShader('TVStatic');
            if(shader != null) {
                var filter = new ShaderFilter(shader);
                game.variables.set('cam_TVStatic_]]..cam..[[', filter);
            }
        }
    ]])
end

function onEvent(name, value1, value2)
    if name == "Toggle TVStatic" and shadersEnabled then
        -- Parse Value 1 ([Strength Multiplier], [Lazy Noise Offset])
        if value1 ~= nil and value1 ~= "" then
            local configs = {}
            for val in string.gmatch(value1, "[^,]+") do
                table.insert(configs, tonumber(string.match(val, "^%s*(.-)%s*$")))
            end
            strengthMultiVal = configs[1] or 1.0
            lazyNameVal      = configs[2] or 0.0
        else
            strengthMultiVal = 1.0
            lazyNameVal = 0.0
        end

        -- Parse Value 2 robustly (supports both commas and spaces like "on,game" or "on game")
        local actionOn = false
        local actionOff = false
        local targetGame = false
        local targetHud = false

        local v2Parts = {}
        if value2 ~= nil and value2 ~= "" then
            for part in string.gmatch(tostring(value2), "[^,%s]+") do
                table.insert(v2Parts, part:lower())
            end
        end

        if #v2Parts > 0 then
            for _, p in ipairs(v2Parts) do
                if p == "on" or p == "true" or p == "1" then
                    actionOn = true
                elseif p == "off" or p == "false" or p == "0" then
                    actionOff = true
                elseif p == "game" then
                    targetGame = true
                elseif p == "hud" then
                    targetHud = true
                elseif p == "both" then
                    targetGame = true
                    targetHud = true
                end
            end

            -- Smart defaults if action or camera target is omitted
            if actionOn or actionOff then
                if not targetGame and not targetHud then
                    targetGame = true
                    targetHud = true
                end
            elseif targetGame or targetHud then
                actionOn = true
            end

            if actionOn then
                if targetGame then toggleCamFilter("game", true) end
                if targetHud then toggleCamFilter("hud", true) end
            elseif actionOff then
                if targetGame then toggleCamFilter("game", false) end
                if targetHud then toggleCamFilter("hud", false) end
            end
        elseif value2 == "" then
            -- If Value 2 is left blank, update parameters on the fly if active, or default to both on
            if not activeCams.game and not activeCams.hud then
                toggleCamFilter("game", true)
                toggleCamFilter("hud", true)
            end
        end
    end
end

function toggleCamFilter(cam, turnOn)
    activeCams[cam] = turnOn
    if not turnOn then
        runHaxeCode([[ game.variables.set('cam_TVStatic_]]..cam..[[', null); ]])
    else
        initShader(cam)
    end
    rebuildFilters(cam)
end

function rebuildFilters(cam)
    if not isReady then return end
    local targetCam = (cam == "hud") and "camHUD" or "camGame"
    local hxArrayElements = {}
    for _, filterName in ipairs(masterFilters) do table.insert(hxArrayElements, "'" .. filterName .. "'") end
    local hxArrayStr = "[" .. table.concat(hxArrayElements, ", ") .. "]"

    runHaxeCode([[
        var camera = game.]]..targetCam..[[;
        if(camera != null) {
            var finalFilters = new Array();
            var checkKeys = ]]..hxArrayStr..[[;
            for (key in checkKeys) {
                var filter = game.variables.get('cam_' + key + '_]]..cam..[[');
                if (filter != null) finalFilters.push(filter);
            }
            camera.setFilters(finalFilters.length > 0 ? finalFilters : null);
        }
    ]])
end

function onUpdatePost(elapsed)
    if shadersEnabled and (activeCams.game or activeCams.hud) then
        shaderTime = shaderTime + elapsed
        if activeCams.game then updateUniforms("game") end
        if activeCams.hud then updateUniforms("hud") end
    end
end

function updateUniforms(cam)
    if not isReady then return end
    runHaxeCode([[
        var filter = game.variables.get('cam_TVStatic_]]..cam..[[');
        if(filter != null && filter.shader != null && filter.shader.data != null) {
            try {
                if(Reflect.hasField(filter.shader.data, 'iTime')) {
                    filter.shader.data.iTime.value = []]..shaderTime..[[];
                }
                if(Reflect.hasField(filter.shader.data, 'strengthMulti')) {
                    filter.shader.data.strengthMulti.value = []]..strengthMultiVal..[[];
                }
                if(Reflect.hasField(filter.shader.data, 'imtoolazytonamethis')) {
                    filter.shader.data.imtoolazytonamethis.value = []]..lazyNameVal..[[];
                }
            } catch(e) {}
        }
    ]])
end