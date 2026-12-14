local gameState = "playing" -- playing, gameover, won
local currentLevel = 1
local gravity = 800
local jumpForce = -400
local fallDeathY = 640
local score = 0
local totalCoins = 0
local cameraX = 0
local enemySpawnPulse = 0

local player = {}
local level = {}
local coins = {}
local enemies = {}
local goal = {}

local music
local jumpSound
local coinSound
local stompSound
local enemySpawnSound
local deathSound
local winSound

local levelsData = {
    {
        name = "Stage 1 - Rooftops",
        spawn = {x = 80, y = 450},
        goal = {x = 180, y = 64, width = 36, height = 36},
        platforms = {
            {x = 0, y = 500, width = 260, height = 20},
            {x = 310, y = 500, width = 180, height = 20},
            {x = 50, y = 400, width = 110, height = 20},
            {x = 200, y = 300, width = 120, height = 20},
            {x = 350, y = 200, width = 110, height = 20},
            {x = 150, y = 100, width = 110, height = 20}
        },
        coins = {
            {x = 100, y = 365, width = 20, height = 20},
            {x = 250, y = 265, width = 20, height = 20},
            {x = 395, y = 165, width = 20, height = 20}
        },
        enemies = {
            {x = 150, y = 468, w = 32, h = 32, dir = 1, range = 65},
            {x = 245, y = 268, w = 32, h = 32, dir = -1, range = 40}
        }
    },
    {
        name = "Stage 2 - Sky Gaps",
        spawn = {x = 60, y = 450},
        goal = {x = 390, y = 84, width = 36, height = 36},
        platforms = {
            {x = 0, y = 500, width = 150, height = 20},
            {x = 210, y = 450, width = 130, height = 20},
            {x = 390, y = 380, width = 130, height = 20},
            {x = 220, y = 290, width = 120, height = 20},
            {x = 80, y = 210, width = 110, height = 20},
            {x = 360, y = 120, width = 120, height = 20}
        },
        coins = {
            {x = 265, y = 415, width = 20, height = 20},
            {x = 270, y = 255, width = 20, height = 20},
            {x = 125, y = 175, width = 20, height = 20},
            {x = 410, y = 85, width = 20, height = 20}
        },
        enemies = {
            {x = 250, y = 418, w = 32, h = 32, dir = 1, range = 40},
            {x = 430, y = 348, w = 32, h = 32, dir = -1, range = 40},
            {x = 115, y = 178, w = 32, h = 32, dir = 1, range = 30}
        }
    },
    {
        name = "Stage 3 - Summit",
        spawn = {x = 50, y = 450},
        goal = {x = 80, y = 64, width = 36, height = 36},
        platforms = {
            {x = 0, y = 500, width = 140, height = 20},
            {x = 190, y = 430, width = 110, height = 20},
            {x = 350, y = 360, width = 120, height = 20},
            {x = 200, y = 270, width = 110, height = 20},
            {x = 40, y = 190, width = 110, height = 20},
            {x = 210, y = 130, width = 110, height = 20},
            {x = 50, y = 100, width = 100, height = 20}
        },
        coins = {
            {x = 235, y = 395, width = 20, height = 20},
            {x = 400, y = 325, width = 20, height = 20},
            {x = 245, y = 235, width = 20, height = 20},
            {x = 255, y = 95, width = 20, height = 20}
        },
        enemies = {
            {x = 225, y = 398, w = 32, h = 32, dir = 1, range = 35},
            {x = 390, y = 328, w = 32, h = 32, dir = -1, range = 40},
            {x = 235, y = 238, w = 32, h = 32, dir = 1, range = 35},
            {x = 245, y = 98, w = 32, h = 32, dir = -1, range = 35}
        }
    }
}

local function makeEnemy(x, y, width, height, direction, patrolRange)
    return {
        spawnX = x,
        spawnY = y,
        x = x,
        y = y,
        width = width,
        height = height,
        moving = true,
        direction = direction or 1,
        speed = 65,
        patrolRange = patrolRange or 70,
        respawnTimer = 0,
        active = true
    }
end

-- Smooth envelope helper: prevents harsh clicks and pops
local function adsrEnvelope(progress, attack, release)
    local env = 1.0
    if attack > 0 and progress < attack then
        env = progress / attack
    end
    if release > 0 and progress > (1.0 - release) then
        local rem = (1.0 - progress) / release
        env = math.min(env, math.max(0, rem))
    end
    return env * env
end

-- Warm triangle + soft octave bell melody loop
local function createPlaceholderMusic()
    local sampleRate = 44100
    -- Pleasant major pentatonic progression (C5, E5, G5, A5, G5, E5, D5, G4)
    local notes = {523.25, 659.25, 783.99, 880.00, 783.99, 659.25, 587.33, 392.00}
    local noteDuration = 0.20
    local length = math.floor(sampleRate * (#notes * noteDuration))
    local data = love.sound.newSoundData(length)

    for i = 0, length - 1 do
        local t = i / sampleRate
        local noteIdx = math.floor(t / noteDuration) % #notes + 1
        local localT = t % noteDuration
        local p = localT / noteDuration
        local freq = notes[noteIdx]

        -- Triangle wave for soft body + quiet sine overtone
        local phase = (freq * localT) % 1.0
        local tri = 4.0 * math.abs(phase - 0.5) - 1.0
        local bell = math.sin(2 * math.pi * freq * localT) * 0.65 +
                     math.sin(2 * math.pi * (freq * 2) * localT) * 0.12
        local mix = (tri * 0.45 + bell * 0.55) * adsrEnvelope(p, 0.08, 0.35)
        data:setSample(i, mix * 0.18)
    end

    local source = love.audio.newSource(data, "static")
    source:setLooping(true)
    source:setVolume(0.45)
    source:play()
    return source
end

-- Soft rising hop sound
local function createJumpSound()
    local sampleRate = 44100
    local duration = 0.16
    local length = math.floor(sampleRate * duration)
    local data = love.sound.newSoundData(length)

    for i = 0, length - 1 do
        local p = i / (length - 1)
        local t = i / sampleRate
        local freq = 260 + (p ^ 0.7) * 320
        local env = adsrEnvelope(p, 0.06, 0.55)
        local sample = math.sin(2 * math.pi * freq * t) * 0.8 +
                       math.sin(2 * math.pi * freq * 1.5 * t) * 0.15
        data:setSample(i, sample * 0.24 * env)
    end

    return love.audio.newSource(data, "static")
end

-- Bright two-note coin chime (B5 -> E6)
local function createCoinSound()
    local sampleRate = 44100
    local duration = 0.22
    local length = math.floor(sampleRate * duration)
    local data = love.sound.newSoundData(length)

    for i = 0, length - 1 do
        local p = i / (length - 1)
        local t = i / sampleRate
        local freq = (p < 0.38) and 987.77 or 1318.51
        local localP = (p < 0.38) and (p / 0.38) or ((p - 0.38) / 0.62)
        local env = adsrEnvelope(localP, 0.05, 0.7)
        local tone = math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(2 * math.pi * freq * 2 * t)
        data:setSample(i, tone * 0.20 * env)
    end

    return love.audio.newSource(data, "static")
end

-- Punchy low-mid bounce thud + sparkle
local function createStompSound()
    local sampleRate = 44100
    local duration = 0.18
    local length = math.floor(sampleRate * duration)
    local data = love.sound.newSoundData(length)

    for i = 0, length - 1 do
        local p = i / (length - 1)
        local t = i / sampleRate
        local freq = 340 - p * 170 + (p > 0.5 and 220 or 0)
        local env = adsrEnvelope(p, 0.05, 0.6)
        local sample = math.sin(2 * math.pi * freq * t) * 0.75 +
                       math.sin(2 * math.pi * (freq * 0.5) * t) * 0.25
        data:setSample(i, sample * 0.28 * env)
    end

    return love.audio.newSource(data, "static")
end

-- Gentle shimmer scaled by spawnX position
local function createEnemySpawnSound()
    local sampleRate = 44100
    local duration = 0.24
    local length = math.floor(sampleRate * duration)
    local data = love.sound.newSoundData(length)

    for i = 0, length - 1 do
        local p = i / (length - 1)
        local t = i / sampleRate
        local freq = 330 + p * 330
        local env = adsrEnvelope(p, 0.12, 0.55)
        local sample = math.sin(2 * math.pi * freq * t) * 0.7 +
                       math.sin(2 * math.pi * freq * 2 * t) * 0.2
        data:setSample(i, sample * 0.18 * env)
    end

    return love.audio.newSource(data, "static")
end

-- Descending gentle slide for game over
local function createDeathSound()
    local sampleRate = 44100
    local duration = 0.45
    local length = math.floor(sampleRate * duration)
    local data = love.sound.newSoundData(length)

    for i = 0, length - 1 do
        local p = i / (length - 1)
        local t = i / sampleRate
        local freq = 392.0 * (1.0 - p * 0.58)
        local env = adsrEnvelope(p, 0.05, 0.6)
        local sample = math.sin(2 * math.pi * freq * t) * 0.75 +
                       math.sin(2 * math.pi * freq * 0.5 * t) * 0.25
        data:setSample(i, sample * 0.24 * env)
    end

    return love.audio.newSource(data, "static")
end

-- Cheerful ascending arpeggio for clearing a stage
local function createWinSound()
    local sampleRate = 44100
    local notes = {523.25, 659.25, 783.99, 1046.50}
    local noteLen = 0.10
    local totalLen = #notes * noteLen
    local length = math.floor(sampleRate * totalLen)
    local data = love.sound.newSoundData(length)

    for i = 0, length - 1 do
        local t = i / sampleRate
        local idx = math.min(#notes, math.floor(t / noteLen) + 1)
        local lp = (t % noteLen) / noteLen
        local env = adsrEnvelope(lp, 0.08, 0.5)
        local freq = notes[idx]
        local sample = math.sin(2 * math.pi * freq * t) * 0.75 +
                       math.sin(2 * math.pi * freq * 2 * t) * 0.2
        data:setSample(i, sample * 0.22 * env)
    end

    return love.audio.newSource(data, "static")
end

local function loadAssets()
    local ok, loadedMusic = pcall(function()
        return love.audio.newSource("assets/music/overworld.ogg", "stream")
    end)
    if ok and loadedMusic then
        music = loadedMusic
        music:setLooping(true)
        music:play()
    else
        music = createPlaceholderMusic()
    end

    local okJump, loadedJump = pcall(function()
        return love.audio.newSource("assets/sounds/jump.ogg", "static")
    end)
    jumpSound = (okJump and loadedJump) and loadedJump or createJumpSound()
    jumpSound:setVolume(0.5)

    local okCoin, loadedCoin = pcall(function()
        return love.audio.newSource("assets/sounds/coin.ogg", "static")
    end)
    coinSound = (okCoin and loadedCoin) and loadedCoin or createCoinSound()
    coinSound:setVolume(0.65)

    local okStomp, loadedStomp = pcall(function()
        return love.audio.newSource("assets/sounds/stomp.ogg", "static")
    end)
    stompSound = (okStomp and loadedStomp) and loadedStomp or createStompSound()
    stompSound:setVolume(0.75)

    enemySpawnSound = createEnemySpawnSound()
    deathSound = createDeathSound()
    winSound = createWinSound()
end

local function triggerGameOver()
    if gameState ~= "gameover" then
        gameState = "gameover"
        if deathSound then
            deathSound:stop()
            deathSound:play()
        end
    end
end

local function triggerWin()
    if gameState ~= "won" then
        gameState = "won"
        score = score + 250
        if winSound then
            winSound:stop()
            winSound:play()
        end
    end
end

local function loadLevel(idx, resetScore)
    currentLevel = ((idx - 1) % #levelsData) + 1
    if resetScore then
        score = 0
    end

    local data = levelsData[currentLevel]
    gameState = "playing"
    cameraX = 0
    enemySpawnPulse = 0

    player = {
        x = data.spawn.x,
        y = data.spawn.y,
        width = 32,
        height = 32,
        dy = 0,
        onGround = false,
        facingRight = true,
        animationFrame = 1,
        animationTimer = 0
    }

    level = {}
    for i, p in ipairs(data.platforms) do
        level[i] = {x = p.x, y = p.y, width = p.width, height = p.height or 20}
    end

    coins = {}
    for i, c in ipairs(data.coins) do
        coins[i] = {x = c.x, y = c.y, width = c.width or 20, height = c.height or 20, collected = false}
    end

    enemies = {}
    for i, e in ipairs(data.enemies) do
        enemies[i] = makeEnemy(e.x, e.y, e.w or 32, e.h or 32, e.dir or 1, e.range or 60)
    end

    goal = {
        x = data.goal.x,
        y = data.goal.y,
        width = data.goal.width or 36,
        height = data.goal.height or 36
    }

    totalCoins = #coins
end

local function spawnEnemyAt(enemy)
    enemy.x = enemy.spawnX
    enemy.y = enemy.spawnY
    enemy.active = true
    enemy.respawnTimer = 0
    enemySpawnPulse = 1.0

    if enemySpawnSound then
        local pitch = 0.85 + ((enemy.spawnX % 200) / 200) * 0.45
        enemySpawnSound:setPitch(pitch)
        enemySpawnSound:play()
    end
end

local function checkCollision(a, b)
    if not a or not b then
        return false
    end
    local aw = a.width or a.w
    local ah = a.height or a.h or 20
    local bw = b.width or b.w
    local bh = b.height or b.h or 20
    if not (a.x and a.y and aw and ah and b.x and b.y and bw and bh) then
        return false
    end

    return a.x < b.x + bw and
           a.x + aw > b.x and
           a.y < b.y + bh and
           a.y + ah > b.y
end

local function countUncollectedCoins()
    local count = 0
    for _, coin in ipairs(coins) do
        if not coin.collected then
            count = count + 1
        end
    end
    return count
end

local function drawPlayer(x, y, w, h)
    love.graphics.setColor(1, 0.65, 0)
    love.graphics.rectangle("fill", x, y, w, h)
    love.graphics.polygon("fill", x + 3, y, x + 9, y - 7, x + 13, y)
    love.graphics.polygon("fill", x + w - 13, y, x + w - 9, y - 7, x + w - 3, y)
    love.graphics.setColor(0, 0, 0)
    love.graphics.circle("fill", x + w * 0.65, y + h * 0.35, 3)
end

local function drawBackground()
    for i = 0, love.graphics.getWidth() do
        local ratio = i / love.graphics.getWidth()
        love.graphics.setColor(0.3 + ratio * 0.2, 0.6, 1.0)
        love.graphics.points(i, 0)
    end

    love.graphics.setColor(1, 1, 1)
    love.graphics.ellipse("fill", 50, 80, 40, 20)
    love.graphics.ellipse("fill", 200, 60, 50, 25)
    love.graphics.ellipse("fill", 350, 70, 30, 15)

    love.graphics.setColor(1, 0.8, 0.2)
    love.graphics.circle("fill", 380, 50, 25)
end

function love.load()
    love.window.setTitle("Meow - Super Mario Style")
    love.window.setMode(400, 600)
    loadAssets()
    loadLevel(1, true)
end

function love.update(dt)
    if enemySpawnPulse > 0 then
        enemySpawnPulse = math.max(0, enemySpawnPulse - dt * 2.5)
    end

    if music and music.setPitch then
        local nearestDist = 9999
        for _, enemy in ipairs(enemies) do
            if enemy.active then
                local dx = enemy.x - player.x
                local dy = enemy.y - player.y
                local dist = math.sqrt(dx * dx + dy * dy)
                if dist < nearestDist then
                    nearestDist = dist
                end
            end
        end
        local tension = math.max(0, 1 - (nearestDist / 260))
        music:setPitch(1.0 + tension * 0.14)
    end

    if gameState == "playing" then
        player.dy = player.dy + gravity * dt

        if love.keyboard.isDown("right") or love.keyboard.isDown("d") then
            player.x = player.x + 200 * dt
            player.facingRight = true
        end
        if love.keyboard.isDown("left") or love.keyboard.isDown("a") then
            player.x = player.x - 200 * dt
            player.facingRight = false
        end

        if (love.keyboard.isDown("space") or love.keyboard.isDown("w") or love.keyboard.isDown("up")) and player.onGround then
            player.dy = jumpForce
            player.onGround = false
            jumpSound:stop()
            jumpSound:play()
        end

        local prevBottom = player.y + player.height
        player.y = player.y + player.dy * dt
        local currBottom = player.y + player.height

        player.onGround = false
        for _, platform in ipairs(level) do
            if player.dy >= 0 and
               player.x + player.width > platform.x and
               player.x < platform.x + platform.width and
               prevBottom <= platform.y + 6 and
               currBottom >= platform.y then
                player.y = platform.y - player.height
                player.dy = 0
                player.onGround = true
            end
        end

        if player.y > fallDeathY then
            triggerGameOver()
        end

        for _, enemy in ipairs(enemies) do
            if enemy.active then
                if enemy.moving then
                    enemy.x = enemy.x + enemy.direction * enemy.speed * dt
                    if enemy.x > enemy.spawnX + enemy.patrolRange then
                        enemy.x = enemy.spawnX + enemy.patrolRange
                        enemy.direction = -1
                    elseif enemy.x < enemy.spawnX - enemy.patrolRange then
                        enemy.x = enemy.spawnX - enemy.patrolRange
                        enemy.direction = 1
                    end
                end

                if checkCollision(player, enemy) then
                    if player.dy > 0 and prevBottom <= enemy.y + enemy.height * 0.65 then
                        enemy.active = false
                        enemy.respawnTimer = 4.0
                        player.dy = jumpForce * 0.65
                        score = score + 100
                        stompSound:stop()
                        stompSound:play()
                    else
                        triggerGameOver()
                    end
                end
            else
                enemy.respawnTimer = enemy.respawnTimer - dt
                if enemy.respawnTimer <= 0 then
                    spawnEnemyAt(enemy)
                end
            end
        end

        for _, coin in ipairs(coins) do
            if not coin.collected and checkCollision(player, coin) then
                coin.collected = true
                score = score + 10
                coinSound:stop()
                coinSound:play()
            end
        end

        if checkCollision(player, goal) then
            triggerWin()
        end

        if player.x < 0 then
            player.x = 0
        end

        player.animationTimer = player.animationTimer + dt
        if player.animationTimer > 0.1 then
            player.animationTimer = player.animationTimer - 0.1
            player.animationFrame = player.animationFrame == 1 and 2 or 1
        end
    end

    cameraX = math.max(0, player.x - love.graphics.getWidth() / 2 + player.width / 2)
end

function love.keypressed(key)
    if key == "escape" then
        love.event.quit()
    elseif key == "r" and gameState == "gameover" then
        loadLevel(currentLevel, false)
    elseif (key == "n" or key == "return") and gameState == "won" then
        if currentLevel < #levelsData then
            loadLevel(currentLevel + 1, false)
        else
            loadLevel(1, true)
        end
    end
end

function love.draw()
    love.graphics.clear(0.5, 0.8, 1.0)
    drawBackground()
    love.graphics.translate(-cameraX, 0)

    love.graphics.setColor(0.15, 0.85, 0.35)
    love.graphics.rectangle("fill", goal.x, goal.y, goal.width, goal.height)
    love.graphics.setColor(1, 1, 1)
    love.graphics.rectangle("line", goal.x, goal.y, goal.width, goal.height)

    love.graphics.setColor(0.5, 0.5, 0.5)
    for _, platform in ipairs(level) do
        love.graphics.rectangle("fill", platform.x, platform.y, platform.width, platform.height or 20)
    end

    love.graphics.setColor(1, 0.84, 0)
    for _, coin in ipairs(coins) do
        if not coin.collected then
            love.graphics.circle("fill", coin.x + coin.width / 2, coin.y + coin.height / 2, 8)
            love.graphics.circle("fill", coin.x + 4, coin.y + 4, 4)
            love.graphics.circle("fill", coin.x + coin.width - 4, coin.y + coin.height - 4, 4)
        end
    end

    for _, enemy in ipairs(enemies) do
        love.graphics.setColor(1, 0.2, 0.2, 0.35)
        love.graphics.circle("line", enemy.spawnX + enemy.width / 2, enemy.spawnY + enemy.height / 2, 6)

        if enemy.active then
            love.graphics.setColor(1, 0.2, 0.2)
            love.graphics.rectangle("fill", enemy.x, enemy.y, enemy.width, enemy.height)
            love.graphics.setColor(0, 0, 0)
            love.graphics.circle("fill", enemy.x + 6, enemy.y + 8, 3)
            love.graphics.circle("fill", enemy.x + enemy.width - 6, enemy.y + 8, 3)
        end
    end

    if not player.facingRight then
        love.graphics.scale(-1, 1)
        drawPlayer(-(player.x + player.width), player.y, player.width, player.height)
        love.graphics.scale(-1, 1)
    else
        drawPlayer(player.x, player.y, player.width, player.height)
    end

    love.graphics.translate(cameraX, 0)

    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Level: " .. currentLevel .. "/" .. #levelsData .. "  Score: " .. score, 10, 10)
    love.graphics.print("Coins: " .. (totalCoins - countUncollectedCoins()) .. "/" .. totalCoins, 10, 30)

    if gameState == "gameover" then
        love.graphics.setColor(0, 0, 0, 0.78)
        love.graphics.rectangle("fill", 40, 180, 320, 210)
        love.graphics.setColor(1, 0.25, 0.25)
        love.graphics.print("YOU DIED", 160, 205)
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Level: " .. currentLevel .. " | Score: " .. score, 115, 240)
        love.graphics.print("Press 'R' to retry level", 115, 285)
        love.graphics.print("Press 'Esc' to quit", 115, 315)
    elseif gameState == "won" then
        love.graphics.setColor(0, 0, 0, 0.78)
        love.graphics.rectangle("fill", 40, 180, 320, 210)
        love.graphics.setColor(0.25, 1, 0.45)
        if currentLevel < #levelsData then
            love.graphics.print("STAGE CLEARED!", 140, 205)
        else
            love.graphics.print("ALL STAGES WON!", 138, 205)
        end
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Score: " .. score, 155, 240)
        if currentLevel < #levelsData then
            love.graphics.print("Press 'N' or 'Enter' for next level", 85, 285)
        else
            love.graphics.print("Press 'N' or 'Enter' to play again", 85, 285)
        end
        love.graphics.print("Press 'Esc' to quit", 120, 315)
    end
end
