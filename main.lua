local mode = "menu" -- menu, playing, dead, won
local selectedStage = 1
local stageNum = 1
local gravity = 820
local jumpPower = -410
local pitY = 630

local score = 0
local camX = 0
local muted = false
local t = 0

local cat = {}
local tiles = {}
local coins = {}
local baddies = {}
local flag = {}
local popups = {}

local sprites = {}
local sounds = {}
local tracks = {}
local activeTrack = nil

local playBtn = {x = 120, y = 265, w = 160, h = 44}

local levels = {
    {
        name = "Rooftops",
        spawn = {70, 450},
        goal = {185, 64, 36, 36},
        tiles = {
            {0, 500, 250, 20},
            {305, 500, 190, 20},
            {50, 400, 110, 20},
            {200, 300, 120, 20},
            {350, 200, 110, 20},
            {150, 100, 110, 20}
        },
        coins = {{100, 368}, {250, 268}, {395, 168}},
        baddies = {
            {150, 468, 1, 65},
            {245, 268, -1, 40}
        }
    },
    {
        name = "Sky Gaps",
        spawn = {55, 450},
        goal = {395, 84, 36, 36},
        tiles = {
            {0, 500, 145, 20},
            {210, 450, 130, 20},
            {390, 380, 130, 20},
            {220, 290, 120, 20},
            {80, 210, 110, 20},
            {360, 120, 120, 20}
        },
        coins = {{265, 418}, {270, 258}, {125, 178}, {410, 88}},
        baddies = {
            {250, 418, 1, 40},
            {430, 348, -1, 40},
            {115, 178, 1, 30}
        }
    },
    {
        name = "Summit",
        spawn = {50, 450},
        goal = {80, 64, 36, 36},
        tiles = {
            {0, 500, 140, 20},
            {190, 430, 110, 20},
            {350, 360, 120, 20},
            {200, 270, 110, 20},
            {40, 190, 110, 20},
            {210, 130, 110, 20},
            {50, 100, 100, 20}
        },
        coins = {{235, 398}, {400, 328}, {245, 238}, {255, 98}},
        baddies = {
            {225, 398, 1, 35},
            {390, 328, -1, 40},
            {235, 238, 1, 35},
            {245, 98, -1, 35}
        }
    }
}

local function makeSprite(w, h, pixelFn)
    local data = love.image.newImageData(w, h)
    data:mapPixel(pixelFn)
    local img = love.graphics.newImage(data)
    img:setFilter("nearest", "nearest")
    return img
end

local function makeSound(dur, fn, vol, loop)
    local rate = 44100
    local n = math.floor(rate * dur)
    local sd = love.sound.newSoundData(n)
    for i = 0, n - 1 do
        local sec = i / rate
        local p = i / math.max(1, n - 1)
        sd:setSample(i, fn(sec, p) * (vol or 0.25))
    end
    local src = love.audio.newSource(sd, "static")
    src:setLooping(loop or false)
    return src
end

local function makeLoopTrack(notes, step, vol, waveMode)
    return makeSound(#notes * step, function(sec)
        local idx = math.floor(sec / step) % #notes + 1
        local lt = sec % step
        local lp = lt / step
        local env = math.sin(math.min(1, lp * 6) * math.pi * 0.5) * (1 - lp * 0.65)
        local f = notes[idx]
        local base = math.sin(2 * math.pi * f * lt)
        if waveMode == "tri" then
            local phase = (f * lt) % 1.0
            base = (4.0 * math.abs(phase - 0.5) - 1.0) * 0.65 + base * 0.35
        elseif waveMode == "fifth" then
            base = base * 0.7 + math.sin(2 * math.pi * (f * 1.5) * lt) * 0.25
        else
            base = base * 0.75 + math.sin(2 * math.pi * (f * 2) * lt) * 0.2
        end
        return base * env
    end, vol or 0.14, true)
end

local function setMusic(key)
    local nextTrack = tracks[key]
    if activeTrack and activeTrack ~= nextTrack then
        activeTrack:stop()
    end
    activeTrack = nextTrack
    if activeTrack and not muted then
        activeTrack:play()
    end
end

local function loadAllAssets()
    sprites.cat = makeSprite(16, 16, function(x, y)
        local ear = (y < 5 and ((x >= 2 and x <= 5) or (x >= 10 and x <= 13)))
        local body = (y >= 4 and y <= 14 and x >= 2 and x <= 13)
        if not (ear or body) then return 0, 0, 0, 0 end
        if y == 7 and (x == 9 or x == 11) then return 0.1, 0.1, 0.12, 1 end
        if y == 9 and x == 12 then return 1, 0.5, 0.6, 1 end
        return 0.96, 0.58, 0.12, 1
    end)

    sprites.enemy = makeSprite(16, 16, function(x, y)
        if x < 1 or x > 14 or y < 2 or y > 14 then return 0, 0, 0, 0 end
        if y >= 5 and y <= 7 and (x == 4 or x == 11) then return 0.1, 0.1, 0.12, 1 end
        return 0.9, 0.22, 0.25, 1
    end)

    sprites.coin = makeSprite(12, 12, function(x, y)
        local dx = x - 5.5
        local dy = y - 5.5
        if dx * dx + dy * dy <= 22 then
            return 1, 0.84, 0.12, 1
        end
        return 0, 0, 0, 0
    end)

    sprites.tile = makeSprite(16, 16, function(_, y)
        if y < 4 then return 0.28, 0.78, 0.38, 1 end
        return 0.45, 0.42, 0.48, 1
    end)

    sprites.flag = makeSprite(16, 16, function(x, y)
        if x >= 1 and x <= 3 then return 0.92, 0.92, 0.96, 1 end
        if x > 3 and x <= 14 and y >= 2 and y <= 9 then return 0.15, 0.85, 0.35, 1 end
        return 0, 0, 0, 0
    end)

    sounds.jump = makeSound(0.14, function(_, p)
        local env = (1 - p) * math.min(1, p * 10)
        return math.sin(2 * math.pi * (260 + p * 300) * p * 0.14) * env
    end, 0.24)

    sounds.coin = makeSound(0.18, function(sec, p)
        local freq = (p < 0.4) and 987.77 or 1318.51
        return math.sin(2 * math.pi * freq * sec) * ((1 - p) ^ 1.5)
    end, 0.22)

    sounds.stomp = makeSound(0.16, function(sec, p)
        local freq = 320 - p * 160
        return math.sin(2 * math.pi * freq * sec) * ((1 - p) ^ 1.4)
    end, 0.28)

    sounds.die = makeSound(0.40, function(sec, p)
        return math.sin(2 * math.pi * (380 - p * 220) * sec) * (1 - p)
    end, 0.24)

    sounds.win = makeSound(0.44, function(sec, p)
        local notes = {523.25, 659.25, 783.99, 1046.5}
        local idx = math.min(#notes, math.floor(p * #notes) + 1)
        return math.sin(2 * math.pi * notes[idx] * sec) * (1 - p * 0.4)
    end, 0.22)

    -- Chill cozy title screen loop
    tracks.menu = makeLoopTrack({392.00, 493.88, 587.33, 659.25, 587.33, 493.88, 440.00, 493.88}, 0.26, 0.13, "tri")
    -- Stage 1: upbeat major bounce
    tracks.stage1 = makeLoopTrack({523.25, 659.25, 783.99, 659.25, 587.33, 783.99, 659.25, 440.00}, 0.20, 0.14, "bell")
    -- Stage 2: airy sky fifths
    tracks.stage2 = makeLoopTrack({440.00, 523.25, 659.25, 783.99, 698.46, 659.25, 523.25, 587.33}, 0.19, 0.14, "fifth")
    -- Stage 3: brisk summit climb
    tracks.stage3 = makeLoopTrack({587.33, 739.99, 880.00, 987.77, 880.00, 783.99, 659.25, 739.99}, 0.17, 0.15, "tri")

    setMusic("menu")
end

local function playSound(snd, pitch)
    if muted or not snd then return end
    snd:stop()
    snd:setPitch(pitch or 1)
    snd:play()
end

local function spawnPopup(x, y, label, col)
    table.insert(popups, {x = x, y = y, vy = -45, life = 0.75, label = label, col = col})
end

local function startStage(n, resetScore)
    stageNum = ((n - 1) % #levels) + 1
    selectedStage = stageNum
    if resetScore then score = 0 end

    local data = levels[stageNum]
    mode = "playing"
    camX = 0
    popups = {}
    setMusic("stage" .. stageNum)

    cat = {
        x = data.spawn[1],
        y = data.spawn[2],
        w = 32,
        h = 32,
        vx = 0,
        vy = 0,
        grounded = false,
        coyote = 0,
        jumpBuffer = 0,
        facingRight = true,
        step = 0
    }

    tiles = {}
    for _, p in ipairs(data.tiles) do
        table.insert(tiles, {x = p[1], y = p[2], w = p[3], h = p[4]})
    end

    coins = {}
    for _, c in ipairs(data.coins) do
        table.insert(coins, {x = c[1], y = c[2], w = 20, h = 20, got = false})
    end

    baddies = {}
    for _, e in ipairs(data.baddies) do
        table.insert(baddies, {
            homeX = e[1], homeY = e[2],
            x = e[1], y = e[2],
            w = 32, h = 32,
            dir = e[3], range = e[4],
            speed = 65,
            alive = true,
            respawn = 0
        })
    end

    flag = {x = data.goal[1], y = data.goal[2], w = data.goal[3], h = data.goal[4]}
end

local function hitBox(a, b)
    return a.x < b.x + b.w and a.x + a.w > b.x and
           a.y < b.y + b.h and a.y + a.h > b.y
end

local function killCat()
    if mode == "dead" then return end
    mode = "dead"
    playSound(sounds.die)
end

local function finishStage()
    if mode == "won" then return end
    mode = "won"
    score = score + 250
    playSound(sounds.win)
end

local function drawSprite(img, x, y, w, h, flip)
    love.graphics.setColor(1, 1, 1)
    if not img then
        love.graphics.rectangle("fill", x, y, w, h)
        return
    end
    local sx = (w / img:getWidth()) * (flip and -1 or 1)
    local sy = h / img:getHeight()
    local drawX = flip and (x + w) or x
    love.graphics.draw(img, drawX, y, 0, sx, sy)
end

local function drawMenu()
    love.graphics.setColor(0.08, 0.1, 0.16, 0.72)
    love.graphics.rectangle("fill", 36, 95, 328, 370, 12, 12)

    love.graphics.setColor(1, 0.78, 0.25)
    love.graphics.printf("MEOW", 0, 122, 400, "center")

    drawSprite(sprites.cat, 180, 156, 40, 40, false)

    love.graphics.setColor(0.85, 0.9, 0.98)
    love.graphics.printf("Stage: " .. selectedStage .. " - " .. levels[selectedStage].name, 0, 212, 400, "center")
    love.graphics.printf("Use Left/Right or 1-3 to switch", 0, 234, 400, "center")

    local hover = false
    local mx, my = love.mouse.getPosition()
    if mx >= playBtn.x and mx <= playBtn.x + playBtn.w and my >= playBtn.y and my <= playBtn.y + playBtn.h then
        hover = true
    end
    love.graphics.setColor(hover and 0.3 or 0.2, hover and 0.85 or 0.72, 0.42)
    love.graphics.rectangle("fill", playBtn.x, playBtn.y, playBtn.w, playBtn.h, 8, 8)
    love.graphics.setColor(0.08, 0.1, 0.12)
    love.graphics.printf("PLAY", playBtn.x, playBtn.y + 14, playBtn.w, "center")

    love.graphics.setColor(0.9, 0.92, 0.96)
    love.graphics.printf("Move: A/D or Arrows   Jump: Space/W", 0, 336, 400, "center")
    love.graphics.printf("Stomp red baddies, grab coins, hit flag", 0, 358, 400, "center")
    love.graphics.printf("Fall below screen = Game Over", 0, 380, 400, "center")
    love.graphics.printf("M: " .. (muted and "Unmute" or "Mute") .. "   |   Esc: Quit", 0, 418, 400, "center")
end

function love.load()
    love.window.setTitle("Meow")
    love.window.setMode(400, 600)
    loadAllAssets()
end

function love.update(dt)
    t = t + dt

    for i = #popups, 1, -1 do
        local p = popups[i]
        p.y = p.y + p.vy * dt
        p.life = p.life - dt
        if p.life <= 0 then table.remove(popups, i) end
    end

    if mode == "playing" then
        local dir = 0
        if love.keyboard.isDown("left", "a") then dir = dir - 1 end
        if love.keyboard.isDown("right", "d") then dir = dir + 1 end

        if dir ~= 0 then
            cat.vx = dir * 205
            cat.facingRight = dir > 0
            cat.step = cat.step + dt * 10
        else
            cat.vx = cat.vx * (1 - math.min(1, dt * 18))
            if math.abs(cat.vx) < 4 then cat.vx = 0 end
            cat.step = 0
        end

        cat.coyote = cat.grounded and 0.09 or math.max(0, cat.coyote - dt)
        cat.jumpBuffer = math.max(0, cat.jumpBuffer - dt)

        if cat.jumpBuffer > 0 and cat.coyote > 0 then
            cat.vy = jumpPower
            cat.grounded = false
            cat.coyote = 0
            cat.jumpBuffer = 0
            playSound(sounds.jump, 0.96 + math.random() * 0.08)
        end

        cat.vy = cat.vy + gravity * dt
        cat.x = math.max(0, cat.x + cat.vx * dt)

        local oldBottom = cat.y + cat.h
        cat.y = cat.y + cat.vy * dt
        local newBottom = cat.y + cat.h

        cat.grounded = false
        for _, plat in ipairs(tiles) do
            if cat.vy >= 0 and
               cat.x + cat.w > plat.x and
               cat.x < plat.x + plat.w and
               oldBottom <= plat.y + 7 and
               newBottom >= plat.y then
                cat.y = plat.y - cat.h
                cat.vy = 0
                cat.grounded = true
            end
        end

        if cat.y > pitY then
            killCat()
        end

        for _, e in ipairs(baddies) do
            if e.alive then
                e.x = e.x + e.dir * e.speed * dt
                if e.x > e.homeX + e.range then
                    e.x = e.homeX + e.range
                    e.dir = -1
                elseif e.x < e.homeX - e.range then
                    e.x = e.homeX - e.range
                    e.dir = 1
                end

                if hitBox(cat, e) then
                    if cat.vy > 0 and oldBottom <= e.y + e.h * 0.65 then
                        e.alive = false
                        e.respawn = 4.0
                        cat.vy = jumpPower * 0.65
                        score = score + 100
                        spawnPopup(e.x, e.y - 8, "+100", {1, 0.9, 0.3})
                        playSound(sounds.stomp)
                    else
                        killCat()
                    end
                end
            else
                e.respawn = e.respawn - dt
                if e.respawn <= 0 then
                    e.alive = true
                    e.x = e.homeX
                    e.y = e.homeY
                end
            end
        end

        for _, c in ipairs(coins) do
            if not c.got and hitBox(cat, c) then
                c.got = true
                score = score + 10
                spawnPopup(c.x, c.y - 6, "+10", {1, 0.95, 0.4})
                playSound(sounds.coin)
            end
        end

        if hitBox(cat, flag) then
            finishStage()
        end
    end

    if mode ~= "menu" and cat.x then
        camX = math.max(0, cat.x - love.graphics.getWidth() * 0.5 + cat.w * 0.5)
    end
end

function love.mousepressed(x, y, button)
    if button == 1 and mode == "menu" then
        if x >= playBtn.x and x <= playBtn.x + playBtn.w and y >= playBtn.y and y <= playBtn.y + playBtn.h then
            startStage(selectedStage, true)
        end
    end
end

function love.keypressed(key)
    if key == "escape" then
        if mode == "menu" then
            love.event.quit()
        else
            mode = "menu"
            setMusic("menu")
        end
    elseif key == "m" then
        muted = not muted
        if activeTrack then
            if muted then activeTrack:pause() else activeTrack:play() end
        end
    elseif mode == "menu" then
        if key == "1" then selectedStage = 1
        elseif key == "2" then selectedStage = 2
        elseif key == "3" then selectedStage = 3
        elseif key == "left" or key == "a" then
            selectedStage = ((selectedStage - 2) % #levels) + 1
        elseif key == "right" or key == "d" then
            selectedStage = (selectedStage % #levels) + 1
        elseif key == "return" or key == "space" then
            startStage(selectedStage, true)
        end
    elseif mode == "playing" then
        if key == "space" or key == "w" or key == "up" then
            cat.jumpBuffer = 0.12
        end
    elseif key == "r" and mode == "dead" then
        startStage(stageNum, false)
    elseif (key == "n" or key == "return") and mode == "won" then
        if stageNum < #levels then
            startStage(stageNum + 1, false)
        else
            mode = "menu"
            setMusic("menu")
        end
    end
end

function love.draw()
    love.graphics.clear(0.45, 0.72, 0.98)

    if mode == "menu" then
        drawMenu()
        return
    end

    love.graphics.push()
    love.graphics.translate(-camX, 0)

    drawSprite(sprites.flag, flag.x, flag.y, flag.w, flag.h, false)

    for _, plat in ipairs(tiles) do
        if sprites.tile then
            local tw = sprites.tile:getWidth()
            local count = math.max(1, math.ceil(plat.w / tw))
            for i = 0, count - 1 do
                local segW = math.min(tw, plat.w - i * tw)
                drawSprite(sprites.tile, plat.x + i * tw, plat.y, segW, plat.h, false)
            end
        else
            love.graphics.setColor(0.45, 0.42, 0.48)
            love.graphics.rectangle("fill", plat.x, plat.y, plat.w, plat.h)
        end
    end

    for _, c in ipairs(coins) do
        if not c.got then
            drawSprite(sprites.coin, c.x, c.y, c.w, c.h, false)
        end
    end

    for _, e in ipairs(baddies) do
        if e.alive then
            drawSprite(sprites.enemy, e.x, e.y, e.w, e.h, e.dir < 0)
        end
    end

    local hop = cat.grounded and (math.abs(math.sin(cat.step)) * -2) or 0
    drawSprite(sprites.cat, cat.x, cat.y + hop, cat.w, cat.h, not cat.facingRight)

    for _, p in ipairs(popups) do
        love.graphics.setColor(p.col[1], p.col[2], p.col[3], math.min(1, p.life * 1.6))
        love.graphics.print(p.label, p.x, p.y)
    end

    love.graphics.pop()

    local remaining = 0
    for _, c in ipairs(coins) do if not c.got then remaining = remaining + 1 end end
    love.graphics.setColor(0.1, 0.12, 0.18, 0.65)
    love.graphics.rectangle("fill", 8, 8, 225, 42, 6, 6)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Stage " .. stageNum .. "/" .. #levels .. "   Score " .. score, 16, 13)
    love.graphics.print("Coins " .. (#coins - remaining) .. "/" .. #coins .. (muted and "   [Muted]" or ""), 16, 31)

    if mode == "dead" then
        love.graphics.setColor(0, 0, 0, 0.72)
        love.graphics.rectangle("fill", 0, 0, 400, 600)
        love.graphics.setColor(1, 0.35, 0.35)
        love.graphics.printf("YOU DIED", 0, 225, 400, "center")
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("Score: " .. score, 0, 255, 400, "center")
        love.graphics.printf("Press R to retry   |   Esc for menu", 0, 290, 400, "center")
    elseif mode == "won" then
        love.graphics.setColor(0, 0, 0, 0.72)
        love.graphics.rectangle("fill", 0, 0, 400, 600)
        love.graphics.setColor(0.35, 1, 0.55)
        local heading = (stageNum < #levels) and "STAGE CLEAR" or "YOU BEAT ALL STAGES"
        love.graphics.printf(heading, 0, 225, 400, "center")
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("Score: " .. score, 0, 255, 400, "center")
        local nextHint = (stageNum < #levels) and "Press N or Enter for next stage" or "Press N or Enter for menu"
        love.graphics.printf(nextHint, 0, 290, 400, "center")
    end
end

