# Meow - Super Mario Style Lua Game

A fun Super Mario-style platformer game written in Lua using the LÖVE (Love2D) framework.

## How to Run

### Option 1: Using LÖVE2D (Recommended)
1. Install LÖVE2D from https://love2d.org/
2. Run: `love meow-game/`

### Option 2: Using Lua Player
If you have Lua installed, you can try running with a Lua interpreter, but LÖVE2D is required for graphics and sound.

### Option 3: Python Alternative
If you have Python with pygame installed:
```bash
pip install pygame
python -m love_simulator
```

## Controls
- **Arrow keys / WASD**: Move left/right
- **Space**: Jump
- **R**: Restart game (after game over)
- **Escape**: Quit

## Game Features
- Platform jumping across multiple levels
- Collectible coins for points
- Enemy stomping mechanics
- Score tracking
- Background music (placeholder if no audio files)
- Cat-themed player character

## Project Structure
```
meow-game/
├── main.lua          -- Main game code
├── assets/
│   ├── music/        -- Background music files
│   └── sounds/       -- Sound effects (OGG/WAV)
└── README.md         -- This file
```

## Development
Built with LÖVE2D framework. All game logic, physics, and rendering is handled purely in Lua.

The game includes placeholder audio generation that creates sine wave sound effects if actual music files aren't available. Replace `assets/music/` and `assets/sounds/` with your own `.ogg`/`.mp3` files for real audio.