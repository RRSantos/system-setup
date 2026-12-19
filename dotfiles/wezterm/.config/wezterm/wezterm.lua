local wezterm = require("wezterm")
local config = wezterm.config_builder()

-- Rendering
config.enable_wayland = false
config.front_end = "OpenGL"
config.max_fps = 60
config.animation_fps = 1

-- Fonts
local regular_font = wezterm.font("Ubuntu Sans Mono", {
	weight = "Regular",
})

local italic_font = wezterm.font("Ubuntu Sans Mono", {
	weight = "Regular",
	style = "Italic",
})

config.font = regular_font
config.font_size = 12.0

config.font_rules = {
	{ intensity = "Bold", italic = false, font = regular_font },
	{ intensity = "Bold", italic = true, font = italic_font },
	{ intensity = "Normal", italic = true, font = italic_font },
	{ intensity = "Half", italic = false, font = regular_font },
	{ intensity = "Half", italic = true, font = italic_font },
}

-- Cursor
config.default_cursor_style = "SteadyBlock"
config.cursor_blink_rate = 0

-- Terminal behavior
config.scrollback_lines = 10000
config.audible_bell = "SystemBeep"

-- Tab bar
config.enable_tab_bar = true
config.hide_tab_bar_if_only_one_tab = true
config.tab_bar_at_bottom = false
config.use_fancy_tab_bar = true
config.tab_max_width = 48

config.window_frame = {
	font = wezterm.font("RobotoMono Nerd Font", { weight = "Regular" }),
	font_size = 10.0,
}

-- Window appearance
config.window_decorations = "RESIZE"
config.window_background_opacity = 0.87
config.colors = {
	background = "#11111b",
}

config.window_padding = {
	left = "10pt",
	right = "10pt",
	top = "10pt",
	bottom = "10pt",
}

-- Initial window size
-- config.initial_cols = 80
-- config.initial_rows = 25

-- Inactive panes
config.inactive_pane_hsb = {
	saturation = 0.8,
	brightness = 0.2,
}

-- Colors
--config.color_scheme = "Catppuccin Frappe"
--config.color_scheme = "Gruvbox Dark (Gogh)"
config.color_scheme = "Monokai (terminal.sexy)"
--config.color_scheme = "Tartan (terminal.sexy)"
--local colors = wezterm.color.get_default_colors()
--colors.split = "#33ff77"
--requireconfig.colors = colors

-- Clipboard shortcuts
config.keys = {
	{
		key = "c",
		mods = "CTRL|SHIFT",
		action = wezterm.action.CopyTo("Clipboard"),
	},
	{
		key = "v",
		mods = "CTRL|SHIFT",
		action = wezterm.action.PasteFrom("Clipboard"),
	},
	{
		key = "q",
		mods = "CTRL|SHIFT",
		action = wezterm.action.CloseCurrentPane({ confirm = false }),
	},
	{
		key = "|",
		mods = "CTRL|SHIFT",
		action = wezterm.action.SplitHorizontal({ domain = "CurrentPaneDomain" }),
	},
	{
		key = "h",
		mods = "CTRL|SHIFT",
		action = wezterm.action.SplitVertical({ domain = "CurrentPaneDomain" }),
	},
	{
		key = "RightArrow",
		mods = "CTRL|SHIFT",
		action = wezterm.action.ActivatePaneDirection("Right"),
	},
	{
		key = "UpArrow",
		mods = "CTRL|SHIFT",
		action = wezterm.action.ActivatePaneDirection("Up"),
	},
	{
		key = "LeftArrow",
		mods = "CTRL|SHIFT",
		action = wezterm.action.ActivatePaneDirection("Left"),
	},
	{
		key = "DownArrow",
		mods = "CTRL|SHIFT",
		action = wezterm.action.ActivatePaneDirection("Down"),
	},
}

-- Keep mouse selection separate from the system clipboard.
config.mouse_bindings = {
	{
		event = { Up = { streak = 1, button = "Left" } },
		mods = "NONE",
		action = wezterm.action.CompleteSelectionOrOpenLinkAtMouseCursor("PrimarySelection"),
	},
	{
		event = { Up = { streak = 2, button = "Left" } },
		mods = "NONE",
		action = wezterm.action.CompleteSelection("PrimarySelection"),
	},
	{
		event = { Up = { streak = 3, button = "Left" } },
		mods = "NONE",
		action = wezterm.action.CompleteSelection("PrimarySelection"),
	},
}

return config
