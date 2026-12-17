local shaderName = "vhsShift"
local activeCams = {game = false, hud = false}
local intensityMultiplier = 1.0
local shaderTime = 0.0

-- Master filter stack list for Psych Engine 0.7.3 camera filters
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
        initLuaShader(shaderName)
    end
end

function onEvent(name, value1, value2)
    if name == "Toggle VHS" and shadersEnabled then
        -- Parse Value 1 (Speed Multiplier)
        local parsedIntensity = tonumber(value1)
        intensityMultiplier = parsedIntensity and parsedIntensity or 1.0

        -- Parse Value 2 robustly (supports commas or spaces like "on,game" or "on game")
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

            if actionOn or actionOff then
                if not targetGame and not targetHud then
                    targetGame = true
                    targetHud = true
                end
            elseif targetGame or targetHud then
                actionOn = true
            end

            if actionOn then
                if targetGame then manageLayer("game", true) end
                if targetHud then manageLayer("hud", true) end
            elseif actionOff then
                if targetGame then manageLayer("game", false) end
                if targetHud then manageLayer("hud", false) end
            end
        elseif value2 == "" then
            if not activeCams.game and not activeCams.hud then
                manageLayer("game", true)
                manageLayer("hud", true)
            end
        end
    end
end

function manageLayer(cam, turnOn)
    activeCams[cam] = turnOn

    if turnOn then
        runHaxeCode([[
            if(game.variables.get('cam_]]..shaderName..[[_]]..cam..[[') == null) {
                var shader = game.createRuntimeShader(']]..shaderName..[[');
                if(shader != null) {
                    game.variables.set('cam_]]..shaderName..[[_]]..cam..[[', new openfl.filters.ShaderFilter(shader));
                }
            }
        ]])
    else
        runHaxeCode("game.variables.set('cam_"..shaderName.."_"..cam.."', null);")
    end
    
    rebuildFilters(cam)
end

function rebuildFilters(cam)
    local targetCam = (cam == "hud") and "camHUD" or "camGame"
    
    local hxArrayElements = {}
    for _, filterName in ipairs(masterFilters) do
        table.insert(hxArrayElements, "'" .. filterName .. "'")
    end
    local hxArrayStr = "[" .. table.concat(hxArrayElements, ", ") .. "]"

    runHaxeCode([[
        var camera = game.]]..targetCam..[[;
        var finalFilters = new Array();
        var checkKeys = ]]..hxArrayStr..[[;
        
        for (key in checkKeys) {
            var filter = game.variables.get('cam_' + key + '_]]..cam..[[');
            if (filter != null) {
                finalFilters.push(filter);
            }
        }
        camera.setFilters(finalFilters.length > 0 ? finalFilters : null);
    ]])
end

function onUpdatePost(elapsed)
    if shadersEnabled and (activeCams.game or activeCams.hud) then
        shaderTime = shaderTime + (elapsed * intensityMultiplier)
        
        if activeCams.game then updateUniforms("game") end
        if activeCams.hud then updateUniforms("hud") end
    end
end

function updateUniforms(cam)
    runHaxeCode([[
        var filter = game.variables.get('cam_]]..shaderName..[[_]]..cam..[[');
        if(filter != null && filter.shader != null && filter.shader.data != null) {
            try {
                if(Reflect.hasField(filter.shader.data, 'iTime')) {
                    filter.shader.data.iTime.value = []]..shaderTime..[[];
                }
            } catch(e) {}
        }
    ]])
end