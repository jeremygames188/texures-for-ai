local shaderName = "VCR"
local activeCams = {game = false, hud = false}

-- CONFIGURATION SETTINGS
local enableBend = false -- Set to true for CRT screen curvature, false for flat screen

local intensityMultiplier = 1.0
local shaderActiveTimes = {game = 0.0, hud = 0.0}
local isReady = false

-- Your dynamic master filter stack registry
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
        isReady = true
    end
end

function initShader(cam)
    runHaxeCode([[
        import openfl.filters.ShaderFilter;

        if (!game.variables.exists('cam_VCR_]]..cam..[[')) {
            var shader = game.createRuntimeShader(']]..shaderName..[[');
            if (shader != null) {
                var filter = new ShaderFilter(shader);
                game.variables.set('cam_VCR_]]..cam..[[' , filter);
            }
        }
    ]])
end

function onEvent(name, value1, value2)
    if name == "Toggle VCR" and shadersEnabled then
        if value1 ~= nil and value1 ~= "" then
            intensityMultiplier = tonumber(value1) or 1.0
        else
            intensityMultiplier = 1.0
        end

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
                if targetGame then toggleCamFilter("game", true) end
                if targetHud then toggleCamFilter("hud", true) end
            elseif actionOff then
                if targetGame then toggleCamFilter("game", false) end
                if targetHud then toggleCamFilter("hud", false) end
            end
        else
            local anyActive = activeCams.game or activeCams.hud
            toggleCamFilter("game", not anyActive)
            toggleCamFilter("hud", not anyActive)
        end
    end
end

function toggleCamFilter(cam, turnOn)
    if activeCams[cam] ~= turnOn then
        activeCams[cam] = turnOn
        if turnOn then
            shaderActiveTimes[cam] = 0.0
            initShader(cam)
        else
            runHaxeCode("game.variables.set('cam_VCR_"..cam.."', null);")
        end
        rebuildFilters(cam)
        if turnOn then updateUniforms(cam, 0.0) end
    end
end

function rebuildFilters(cam)
    if not isReady then return end
    local targetCam = (cam == "hud") and "camHUD" or "camGame"
    
    local hxArrayElements = {}
    for _, filterName in ipairs(masterFilters) do
        table.insert(hxArrayElements, "'" .. filterName .. "'")
    end
    local hxArrayStr = "[" .. table.concat(hxArrayElements, ", ") .. "]"

    runHaxeCode([[
        var camera = game.]]..targetCam..[[;
        if (camera != null) {
            var finalFilters = new Array();
            var checkKeys = ]]..hxArrayStr..[[;
            
            for (key in checkKeys) {
                var filter = game.variables.get('cam_' + key + '_]]..cam..[[');
                if (filter != null) {
                    finalFilters.push(filter);
                }
            }
            
            var vcrFilter = game.variables.get('cam_VCR_]]..cam..[[');
            var isActive = ]]..tostring(activeCams[cam])..[[;
            
            if (isActive && vcrFilter != null) {
                if (finalFilters.indexOf(vcrFilter) == -1) {
                    finalFilters.push(vcrFilter);
                }
            } else if (!isActive && vcrFilter != null) {
                finalFilters.remove(vcrFilter);
            }
            
            camera.setFilters(finalFilters.length > 0 ? finalFilters : null);
        }
    ]])
end

function onUpdatePost(elapsed)
    if shadersEnabled then
        if activeCams.game then
            shaderActiveTimes.game = shaderActiveTimes.game + (elapsed * intensityMultiplier)
            updateUniforms("game", shaderActiveTimes.game)
        end
        if activeCams.hud then
            shaderActiveTimes.hud = shaderActiveTimes.hud + (elapsed * intensityMultiplier)
            updateUniforms("hud", shaderActiveTimes.hud)
        end
    end
end

function updateUniforms(cam, curTime)
    if not isReady then return end
    local bendVal = enableBend and 1.0 or 0.0
    
    runHaxeCode([[
        var filter = game.variables.get('cam_VCR_]]..cam..[[');
        if (filter != null && filter.shader != null && filter.shader.data != null) {
            try {
                if (Reflect.hasField(filter.shader.data, 'iTime')) {
                    filter.shader.data.iTime.value = []]..curTime..[[];
                }
                if (Reflect.hasField(filter.shader.data, 'uBend')) {
                    filter.shader.data.uBend.value = []]..bendVal..[[];
                }
            } catch(e:Dynamic) {}
        }
    ]])
end