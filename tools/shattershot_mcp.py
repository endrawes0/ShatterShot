# /// script
# requires-python = ">=3.11"
# dependencies = ["mcp==1.30.0"]
# ///
"""Local stdio MCP server for a frame-stepped ShatterShot play session."""

import asyncio
import json
import os
import shutil
import sys
from contextlib import asynccontextmanager
from pathlib import Path
from tempfile import TemporaryDirectory
from typing import Annotated, Any

from mcp.server.fastmcp import FastMCP
from pydantic import Field

ROOT = Path(__file__).resolve().parents[1]
REPLY = b"SHATTERSHOT "


def godot_binary() -> str:
    if binary := os.environ.get("GODOT_BIN"):
        return binary
    for directory in (ROOT.parent, ROOT / "builds/tools"):
        binary = directory / "Godot_v4.5.1"
        if os.access(binary, os.X_OK):
            return str(binary)
    if binary := shutil.which("godot"):
        return binary
    raise RuntimeError("Set GODOT_BIN to a Godot 4.5.1 executable.")


class Session:
    def __init__(self):
        self.lock = asyncio.Lock()
        self.process = None
        self.workspace = None
        self.windowed = False

    async def start(self):
        binary = godot_binary()
        # Keep imports, editor caches and player progress out of the live game.
        cache = ROOT / ".godot"
        cache.mkdir(exist_ok=True)
        self.workspace = TemporaryDirectory(prefix="play-", dir=cache)
        project = Path(self.workspace.name)
        for folder in ("assets", "data", "scenes", "scripts", "themes"):
            shutil.copytree(ROOT / folder, project / folder)
        # Release builds buffer stdout by default. Set this in the packed
        # project so each step replies before Godot waits for the next input.
        settings = (ROOT / "project.godot").read_text().replace(
            "[application]", '[application]\nrun/flush_stdout_on_print=true', 1
        ).replace('config/name="ShatterShot"', 'config/name="ShatterShot MCP"', 1)
        (project / "project.godot").write_text(settings)
        shutil.copy(ROOT / "tools/play.gd", project)
        env = dict(os.environ, XDG_DATA_HOME=str(project / ".userdata"))
        command = [binary, "--path", str(project)]
        self.process = await asyncio.create_subprocess_exec(
            *command, "--headless", "--import", env=env, stdout=asyncio.subprocess.DEVNULL
        )
        if await self.process.wait():
            raise RuntimeError("Godot project import failed. Check the MCP server log.")
        # Use the matching release runtime with a fresh pack, so edited game
        # scripts take effect without having to rebuild the platform executable.
        release = ROOT / "builds/linux/ShatterShot.x86_64"
        if sys.platform == "linux" and os.access(release, os.X_OK):
            shutil.copy(ROOT / "export_presets.cfg", project)
            pack = project / ".godot/play.pck"
            self.process = await asyncio.create_subprocess_exec(
                *command, "--headless", "--export-pack", "Linux", str(pack),
                env=env, stdout=asyncio.subprocess.DEVNULL,
            )
            if await self.process.wait() or not pack.is_file():
                raise RuntimeError("Could not export the MCP gameplay pack.")
            command = [str(release), "--main-pack", str(pack)]
        if self.windowed:
            env["SHATTERSHOT_WINDOW_OVERRIDE"] = "1"
            env["SHATTERSHOT_COMMAND"] = str(project / ".command")
            command.extend(["--windowed", "--resolution", "1120x720", "--rendering-method", "gl_compatibility"])
            if env.get("WAYLAND_DISPLAY") and Path("/mnt/wslg").is_dir():
                command.extend(["--display-driver", "wayland", "--rendering-driver", "opengl3_es"])
        else:
            command.append("--headless")
        self.process = await asyncio.create_subprocess_exec(
            *command, "--fixed-fps", "60", "--script", "res://play.gd",
            env=env, stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE,
        )

    async def close(self):
        if self.process is not None and self.process.returncode is None:
            if self.windowed and self.process.stdin:
                self.send_window_command("")
            elif self.process.stdin:
                self.process.stdin.close()
            try:
                await asyncio.wait_for(self.process.wait(), timeout=1)
            except TimeoutError:
                self.process.kill()
                await self.process.wait()
        self.process = None
        if self.workspace:
            self.workspace.cleanup()
            self.workspace = None

    def send_window_command(self, message):
        path = Path(self.workspace.name) / ".command"
        temporary = path.with_suffix(".tmp")
        temporary.write_text(message)
        temporary.replace(path)

    async def command(self, command, *, windowed=None, **args):
        async with self.lock:
            try:
                async with asyncio.timeout(45):
                    if windowed is not None and self.windowed != windowed:
                        await self.close()
                        self.windowed = windowed
                    if self.process is None:
                        await self.start()
                    message = json.dumps({"command": command, **args})
                    if self.windowed:
                        self.send_window_command(message)
                    else:
                        self.process.stdin.write((message + "\n").encode())
                        await self.process.stdin.drain()
                    while line := await self.process.stdout.readline():
                        if line.startswith(REPLY):
                            result = json.loads(line[len(REPLY):])
                            break
                        sys.stderr.buffer.write(line)
                    else:
                        raise RuntimeError("Godot closed the session. Start a new run.")
            except BaseException:
                # A cancelled command can leave an unread reply. Discard its session.
                await self.close()
                raise
            if "error" in result:
                raise ValueError(result["error"])
            return result


session = Session()


@asynccontextmanager
async def lifespan(server: FastMCP):
    try:
        yield {}
    finally:
        await session.close()


mcp = FastMCP(
    "ShatterShot",
    instructions=(
        "Start a run, press the displayed action IDs, then advance to steer during volleys. "
        "The game waits between calls. Positions are pixels from top left. Paddle is [x,y,half_width], "
        "balls and bonus_balls are [x,y,vx,vy,damage], bricks are [x,y,hp,optional flags]. "
        "Advance through animations when no actions are available."
    ),
    lifespan=lifespan,
)


@mcp.tool()
async def new_run(
    seed: Annotated[int, Field(ge=0, le=2147483647)] = 0,
    windowed: bool = False,
) -> dict[str, Any]:
    """Start a fresh run. Zero picks a random seed. Set windowed=true to watch on the desktop."""
    return await session.command("new_run", seed=seed, windowed=windowed)


@mcp.tool()
async def observe() -> dict[str, Any]:
    """Inspect the board, stats and available action IDs without advancing time."""
    return await session.command("observe")


@mcp.tool()
async def press(action: str) -> dict[str, Any]:
    """Use a current action ID to choose a room, play a card, launch, shop or claim a reward."""
    return await session.command("press", action=action)


@mcp.tool()
async def advance(
    frames: Annotated[int, Field(ge=1, le=1800)] = 30,
    target_x: Annotated[float | None, Field(ge=0, allow_inf_nan=False)] = None,
    follow_ball: bool = False,
) -> dict[str, Any]:
    """Run up to 30 seconds at 60 fps, stopping on phase change. Move toward target_x
    at normal paddle speed. Optional follow_ball tracks the lowest descending ball.
    Steer after a clear to catch bonuses before taking rewards.
    """
    return await session.command("advance", frames=frames, target_x=target_x, follow_ball=follow_ball)


if __name__ == "__main__":
    mcp.run(transport="stdio")
