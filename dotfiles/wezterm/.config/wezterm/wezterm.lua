-- Configuração do WezTerm baseada nas opções ativas do Kitty.
-- Imagem de fundo e atalhos ficam fora desta migração.
local wezterm = require "wezterm"
local config = wezterm.config_builder()

local regular_font = wezterm.font("Ubuntu Sans Mono", { weight = "Regular" })
local italic_font = wezterm.font("Ubuntu Sans Mono", {
  weight = "Regular",
  style = "Italic",
})

config.font = regular_font
config.font_size = 12.0
-- Kitty has bold_font=no; render bold text with the regular weight.
config.font_rules = {
  { intensity = "Bold", italic = false, font = regular_font },
  { intensity = "Bold", italic = true, font = italic_font },
  { intensity = "Normal", italic = true, font = italic_font },
  { intensity = "Half", italic = false, font = regular_font },
  { intensity = "Half", italic = true, font = italic_font },
}

config.default_cursor_style = "BlinkingBlock"
config.cursor_blink_rate = 500
config.scrollback_lines = 10000
config.audible_bell = "SystemBeep"

config.enable_tab_bar = true
config.hide_tab_bar_if_only_one_tab = false
-- Retro tab bar is the closest built-in style to the Kitty Powerline bar.
config.use_fancy_tab_bar = false

config.window_background_opacity = 0.8
-- Approximates Kitty single_window_margin_width (0 top/bottom, 5pt sides).
-- WezTerm has one window_padding setting rather than separate margin/padding.
config.window_padding = {
  left = "5pt",
  right = "5pt",
  top = "0pt",
  bottom = "0pt",
}

-- Approximation of Kitty initial 640x400 pixel window, expressed in cells.
config.initial_cols = 80
config.initial_rows = 25

-- Kitty dims only inactive text; WezTerm dims the inactive pane as a whole.
config.inactive_pane_hsb = {
  saturation = 1.0,
  brightness = 0.5,
}

-- WezTerm supports one split color; Kitty uses separate active/inactive colors.
local colors = wezterm.color.get_default_colors()
colors.split = "#33ff77"
config.colors = colors

-- No stable WezTerm equivalents for the hollow unfocused cursor, cursor trail,
-- per-tab bell marker, remembered window position/size, or Tall startup layout.
-- Kitty centered cell alignment is nightly-only in WezTerm, so it is omitted.

return config
