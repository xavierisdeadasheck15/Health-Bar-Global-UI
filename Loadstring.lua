--[[
================================================================================
	HEALTH DETECTOR  --  Loader  (Loadstring)
================================================================================

	WHAT THIS DOES
	--------------
	Downloads MainSource.lua from your GitHub repo and runs it. MainSource then
	shows the on-screen menu where you pick:

		* PLAYER HEALTH  -- overhead bars above every player
		* RIG / NPC      -- overhead bars above every rig / NPC

	Both modes display health by NUMBER and PERCENTAGE (e.g. "87 | 72%").

	--------------------------------------------------------------------------------
	BEFORE YOU USE IT  --  SET YOUR URL
	--------------------------------------------------------------------------------
	SOURCE_URL below is already set to this project's raw link:

		https://raw.githubusercontent.com/xavierisdeadasheck15/Health-Bar-Global-UI/main/MainSource.lua

	Two rules if you ever change it:
		* It must be the RAW link, not the normal github.com page:
		  https://raw.githubusercontent.com/<user>/<repo>/<branch>/MainSource.lua
		* Tip: point at a commit hash instead of a branch (e.g. /a1b2c3d/) so what
		  you run is pinned and cannot change under you.

	--------------------------------------------------------------------------------
	IMPORTANT NOTE  --  READ THIS
	--------------------------------------------------------------------------------
	This script is a VISUAL MEASUREMENT TOOL ONLY.

	It is NOT a hack, NOT a cheat, and NOT an exploit.

		* It does not modify the game, the server, or any other player.
		* It grants no advantage. It only READS and DISPLAYS health values that
		  the client is already allowed to see, by number and percentage.
		* It never writes to DataStores, never fires RemoteEvents, and sends no
		  data anywhere.
		* Everything it creates lives only on your machine, so no other player
		  sees it.

	--------------------------------------------------------------------------------
	REQUIREMENTS  --  PLEASE READ, THIS IS IMPORTANT
	--------------------------------------------------------------------------------
	`loadstring` and `game:HttpGet` DO NOT EXIST in a published Roblox game and
	do not exist on the Roblox client at all. They are provided by script
	executors. That means:

		* This loader only works in a script executor that provides both
		  `loadstring` and `game:HttpGet`.
		* It will NOT work in a normal game, and it will NOT work in a plain
		  LocalScript / Script inside Roblox Studio.

	If you just want to use the health UI in Studio, skip this file completely
	and paste MainSource.lua into the Studio command bar instead (or place it as
	a LocalScript in StarterPlayer > StarterPlayerScripts).

	--------------------------------------------------------------------------------
	SECURITY NOTE
	--------------------------------------------------------------------------------
	Running code downloaded from the internet means you are trusting that URL.
	If the repository or file is ever changed, the new code runs with your full
	client permissions. Prefer your own repo, pin to a commit hash, and read the
	source once so you know exactly what you are executing. This loader does no
	hiding, obfuscation or anti-detection -- what you see here is all it does.
================================================================================
]]

--==================== CONFIGURATION ====================--
-- RAW URL of MainSource.lua in your GitHub repo.
-- Repo: xavierisdeadasheck15/Health-Bar-Global-UI  (branch: main)
-- This is the raw link the loader downloads; the github.com/blob/ page will NOT work.
local SOURCE_URL = "https://raw.githubusercontent.com/xavierisdeadasheck15/Health-Bar-Global-UI/main/MainSource.lua"

-- Name shown in error messages and used as the chunk name for stack traces.
local SCRIPT_NAME = "HealthDetector"

--==================== CHECKS ====================--
-- Fail early and clearly if the placeholder URL was left untouched.
if SOURCE_URL:find("YOUR_GITHUB_USER") or SOURCE_URL:find("YOUR_REPO") then
	warn("[" .. SCRIPT_NAME .. "] SOURCE_URL has not been set yet.")
	warn("[" .. SCRIPT_NAME .. "] Open Loadstring.lua and replace the placeholder with "
		.. "the raw URL of MainSource.lua, e.g. "
		.. "https://raw.githubusercontent.com/<user>/<repo>/<branch>/MainSource.lua")
	return
end

-- loadstring is provided by script executors only (see REQUIREMENTS above).
if type(loadstring) ~= "function" then
	warn("[" .. SCRIPT_NAME .. "] `loadstring` is not available here, so the source "
		.. "cannot be executed. Run this in a script executor that provides "
		.. "loadstring, or paste MainSource.lua directly instead.")
	return
end

--==================== DOWNLOAD ====================--
-- game:HttpGet is an executor function. HTTP is not available on the Roblox
-- client, which is the other reason this loader is executor-only.
local fetchOk, source = pcall(function()
	return game:HttpGet(SOURCE_URL)
end)

if not fetchOk then
	warn("[" .. SCRIPT_NAME .. "] Download failed: " .. tostring(source))
	warn("[" .. SCRIPT_NAME .. "] Check the URL, your internet connection, and that "
		.. "the file is reachable.")
	return
end

if type(source) ~= "string" or #source == 0 then
	warn("[" .. SCRIPT_NAME .. "] The download returned no data. Make sure the URL "
		.. "is the RAW file link, not the github.com page.")
	return
end

--==================== COMPILE ====================--
local chunk, compileError = loadstring(source, SCRIPT_NAME)

if not chunk then
	warn("[" .. SCRIPT_NAME .. "] Downloaded source could not be compiled: "
		.. tostring(compileError))
	return
end

--==================== RUN ====================--
local runOk, runError = pcall(chunk)

if not runOk then
	warn("[" .. SCRIPT_NAME .. "] The source ran with an error: " .. tostring(runError))
	return
end

print("[" .. SCRIPT_NAME .. "] Loaded successfully from " .. SOURCE_URL)
