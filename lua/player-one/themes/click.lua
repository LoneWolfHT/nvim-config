-- by LandarVargan (AI-written), MIT
--- @brief Clicky, percussive theme: short noise transients with thin musical blips

local Utils = require("player-one.utils")
local Config = require("player-one.config")

local M = {}

---@type PlayerOne.Theme
return {
	{
		event = "VimEnter",
		sound = {
			{
				wave_type = 3,
				base_freq = 1000.0,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.01,
				env_punch = 30,
			},
			{
				wave_type = 0,
				base_freq = 659.25,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.05,
				env_punch = 20,
				duty = 25,
			},
			{
				wave_type = 0,
				base_freq = 880.0,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.05,
				env_punch = 20,
				duty = 25,
			},
			{
				wave_type = 0,
				base_freq = 1318.51,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.08,
				env_punch = 20,
				duty = 25,
			},
		},
		callback = function(sound)
			Utils.append(sound)
			vim.defer_fn(function()
				Config._is_cursormoved_enabled = true
			end, 1000)
		end,
	},
	{
		event = "CursorMoved",
		sound = {
			wave_type = 0,
			base_freq = 1760.0,
			env_attack = 0.0,
			env_sustain = 0.001,
			env_decay = 0.02,
			env_punch = 25,
			duty = 20,
			volume = 0.5,
		},
		callback = function(sound)
			if Config._is_cursormoved_enabled == true then
				Utils.append(sound)
			end
		end,
	},
	{
		event = "VimLeavePre",
		sound = {
			{ wave_type = 0, base_freq = 1318.51, env_decay = 0.05, duty = 25, volume = 0.7 },
			{ wave_type = 0, base_freq = 880.0, env_decay = 0.05, duty = 25, volume = 0.7 },
			{ wave_type = 3, base_freq = 800.0, env_sustain = 0.001, env_decay = 0.02, volume = 0.5 },
		},
		callback = "play_and_wait",
	},
	{
		event = "BufWritePost",
		sound = {
			{
				wave_type = 3,
				base_freq = 1200.0,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.015,
				env_punch = 40,
				volume = 0.6,
			},
			{
				wave_type = 0,
				base_freq = 1046.5,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.06,
				duty = 25,
				volume = 0.8,
			},
		},
		callback = "append",
	},
	{
		event = "TextChangedI",
		sound = {
			wave_type = 3,
			base_freq = 1400.0,
			env_attack = 0.0,
			env_sustain = 0.001,
			env_decay = 0.015,
			env_punch = 40,
			volume = 0.45,
		},
	},
	{
		event = "TextYankPost",
		sound = {
			{
				wave_type = 0,
				base_freq = 987.77,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.05,
				duty = 25,
				volume = 0.7,
			},
			{
				wave_type = 0,
				base_freq = 1318.51,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.07,
				duty = 25,
				volume = 0.7,
			},
		},
		callback = "append",
	},
	{
		event = "CmdlineEnter",
		sound = {
			{
				wave_type = 3,
				base_freq = 900.0,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.012,
				env_punch = 30,
				volume = 0.5,
			},
			{
				wave_type = 0,
				base_freq = 659.25,
				env_attack = 0.0,
				env_sustain = 0.001,
				env_decay = 0.04,
				duty = 20,
				volume = 0.6,
			},
		},
		callback = "append",
	},
	{
		event = "CmdlineChanged",
		sound = {
			wave_type = 0,
			base_freq = 1567.98,
			env_attack = 0.0,
			env_sustain = 0.001,
			env_decay = 0.015,
			env_punch = 30,
			duty = 15,
			volume = 0.4,
		},
	},
}
