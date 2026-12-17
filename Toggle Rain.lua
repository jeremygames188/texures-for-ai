local shaderName = "rain"
local activeCams = {game = false, hud = false}
local rainIntensity = 0.5
local rainTimescale = 1.0
local rainScale = 1.0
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
    if name == "Toggle Rain" and shadersEnabled then
        -- Parse Value 1 ([Intensity], [Timescale], [Scale])
        local rawValues = {}
        if value1 ~= nil and value1 ~= "" then
            for val in string.gmatch(tostring(value1), "[^,]+") do
                table.insert(rawValues, tonumber(val))
            end
        end

        if rawValues[1] ~= nil then rainIntensity = rawValues[1] end
        if rawValues[2] ~= nil then rainTimescale = rawValues[2] end
        if rawValues[3] ~= nil then rainScale = rawValues[3] end

        -- Parse Value 2 robustly (supports comma or space separation like "on,game" or "off both")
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
                if targetGame then manageLayer("game", true) end
                if targetHud then manageLayer("hud", true) end
            elseif actionOff then
                if targetGame then manageLayer("game", false) end
                if targetHud then manageLayer("hud", false) end
            end
        end
    end
end

function manageLayer(cam, turnOn)
    activeCams[cam] = turnOn

    if turnOn then
        runHaxeCode([[
            if(game.variables.get('cam_rain_]]..cam..[[') == null) {
                var shader = game.createRuntimeShader(']]..shaderName..[[');
                if(shader != null) {
                    game.variables.set('cam_rain_]]..cam..[[', new openfl.filters.ShaderFilter(shader));
                }
            }
        ]])
    else
        runHaxeCode("game.variables.set('cam_rain_"..cam.."', null);")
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
        shaderTime = shaderTime + (elapsed * rainTimescale)
        
        if activeCams.game then updateUniforms("game") end
        if activeCams.hud then updateUniforms("hud") end
    end
end

function updateUniforms(cam)
    runHaxeCode([[
        var filter = game.variables.get('cam_rain_]]..cam..[[');
        if(filter != null && filter.shader != null && filter.shader.data != null) {
            try {
                var camera = (']]..cam..[[' == "hud") ? game.camHUD : game.camGame;
                
                if(Reflect.hasField(filter.shader.data, 'uTime')) {
                    filter.shader.data.uTime.value = []]..shaderTime..[[];
                }
                if(Reflect.hasField(filter.shader.data, 'uIntensity')) {
                    filter.shader.data.uIntensity.value = []]..rainIntensity..[[];
                }
                if(Reflect.hasField(filter.shader.data, 'uScale')) {
                    filter.shader.data.uScale.value = []]..rainScale..[[];
                }
                if(Reflect.hasField(filter.shader.data, 'uCameraBounds') && camera != null) {
                    filter.shader.data.uCameraBounds.value = [
                        camera.scroll.x, 
                        camera.scroll.y, 
                        camera.scroll.x + (camera.width / camera.zoom), 
                        camera.scroll.y + (camera.height / camera.zoom)
                    ];
                }
            } catch(e) {}
        }
    ]])
end