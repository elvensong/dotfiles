config.load_autoconfig()
config.set("content.javascript.clipboard", "access-paste")
# Focus tab 1 through 9 with Alt+1 through Alt+9
config.bind('<Alt-x>', 'tab-focus 1')
config.bind('<Alt-c>', 'tab-focus 2')
config.bind('<Alt-d>', 'tab-focus 3')
config.bind('<Alt-r>', 'tab-focus 4')
config.bind('<Alt-s>', 'tab-focus 5')
config.bind('<Alt-t>', 'tab-focus 6')
config.bind('<Alt-w>', 'tab-focus 7')
config.bind('<Alt-f>', 'tab-focus 8')
config.bind('<Alt-p>', 'tab-focus 9') 

config.bind('<Alt-h>', 'tab-prev')
config.bind('<Alt-l>', 'tab-next')

# ---- Look & feel (Mocha-style dark palette) ----
import json, os
p = dict(base='#1e1e2e', mantle='#181825', crust='#11111b', surface='#313244',
         overlay='#6c7086', text='#cdd6f4', sub='#a6adc8', blue='#89b4fa',
         lavender='#b4befe', green='#a6e3a1', yellow='#f9e2af', peach='#fab387',
         red='#f38ba8', mauve='#cba6f7', teal='#94e2d5')
dark = True

# palette.json is written by quickshell's ThemeManager on every theme switch (then it runs :config-source)
def mix(a, b, t):
    return '#' + ''.join(f'{round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t):02x}' for i in (1, 3, 5))

def shade(hexcol, amount):
    return mix(hexcol, '#000000', amount)

try:
    with open(os.path.join(config.configdir, 'palette.json')) as f:
        q = json.load(f)
    dark = q['dark']
    # ponytail: tab/status bar depth is bg shaded toward black; tune these if a theme looks flat
    mantle_amt, crust_amt = (0.20, 0.40) if dark else (0.04, 0.16)
    p = dict(base=q['background'], mantle=shade(q['background'], mantle_amt),
             crust=shade(q['background'], crust_amt), surface=q['hover'],
             overlay=q['textDisabled'], text=q['foreground'], sub=q['textDisabled'],
             blue=q['primary'], lavender=q['accent'], green=q['positive'], yellow=q['warning'],
             peach=q['warning'], red=q['negative'], mauve=q['accent'], teal=q['focus'])
except (OSError, ValueError, KeyError):
    pass  # no quickshell palette yet: keep the built-in dark one
# Selected tab: page background in light themes; lifted toward the text colour in dark ones,
# since unselected tabs can't get much darker there
p['tabsel'] = mix(p['base'], p['text'], 0.12) if dark else p['base']

c.fonts.default_family = 'Fira Code'
c.fonts.default_size = '10pt'
c.fonts.tabs.selected = 'bold 10.5pt default_family'
c.fonts.tabs.unselected = '10.5pt default_family'
c.fonts.web.family.standard = 'Inter'
c.fonts.web.family.sans_serif = 'Inter'
c.fonts.web.family.fixed = 'Fira Code'

# Tabs: roomy, rounded-looking via padding, no ugly indicator stripe
c.tabs.padding = {'top': 7, 'bottom': 6, 'left': 10, 'right': 10}
c.tabs.indicator.width = 0
c.tabs.favicons.scale = 1.0
c.tabs.title.format = '{audio}{index}: {current_title}'
c.tabs.last_close = 'default-page'
c.tabs.show = 'multiple'
c.statusbar.padding = {'top': 5, 'bottom': 5, 'left': 8, 'right': 8}
c.statusbar.widgets = ['keypress', 'search_match', 'url', 'scroll', 'tabs', 'progress']
c.completion.height = '35%'
c.completion.scrollbar.width = 0
c.completion.shrink = True
# Hint labels from the Charybdis home row (A R S T G | M H J K L)
c.hints.chars = 'thsjrkalgm'  # strongest fingers first: earlier chars get the single-key labels
# Swap t and f: hint on T/Shift+T (QWERTY's F spot on the Charybdis layout);
# the default t… bindings (th/tl, tsh/tch/tih/tph toggles) and the T tab picker move to f… and F
config.unbind('f')
for key, cmd in list(c.bindings.default['normal'].items()):
    if key.startswith('t') and len(key) > 1:
        config.bind('f' + key[1:], cmd)
config.bind('F', 'cmd-set-text -sr :tab-focus')
config.bind('t', 'hint')
config.bind('T', 'hint all tab')
c.hints.border = f"1px solid {p['mantle']}"
c.hints.padding = {'top': 2, 'bottom': 2, 'left': 5, 'right': 5}
c.hints.radius = 4
c.prompt.radius = 8
c.downloads.position = 'bottom'
c.downloads.remove_finished = 5000
c.scrolling.bar = 'when-searching'
c.window.title_format = '{perc}{current_title}'

# Sites follow dark theme preference (no forced darkmode — it mangles pages)
c.colors.webpage.preferred_color_scheme = 'auto'  # follows the system setting quickshell flips
c.colors.webpage.bg = p['base']

cc = c.colors
# Tabs
for kind in ('odd', 'even'):
    setattr(getattr(cc.tabs, kind), 'bg', p['crust'])
    setattr(getattr(cc.tabs, kind), 'fg', p['text'])
    setattr(getattr(cc.tabs.selected, kind), 'bg', p['tabsel'])
    setattr(getattr(cc.tabs.selected, kind), 'fg', p['lavender'])
    setattr(getattr(cc.tabs.pinned, kind), 'bg', p['crust'])
    setattr(getattr(cc.tabs.pinned, kind), 'fg', p['teal'])
    setattr(getattr(cc.tabs.pinned.selected, kind), 'bg', p['tabsel'])
    setattr(getattr(cc.tabs.pinned.selected, kind), 'fg', p['teal'])
cc.tabs.bar.bg = p['crust']
# Statusbar: background stays calm, mode shown by text colour
sb = cc.statusbar
# Primary-coloured strip with background-coloured text in every mode, so it never blends into the page
for mode in ('normal', 'insert', 'passthrough', 'command', 'caret', 'caret.selection',
             'private', 'command.private'):
    obj = sb
    for part in mode.split('.'):
        obj = getattr(obj, part)
    obj.bg, obj.fg = p['blue'], p['base']
sb.url.fg = sb.url.hover.fg = sb.url.success.http.fg = sb.url.success.https.fg = p['base']
sb.url.warn.fg = sb.url.error.fg = p['base']
sb.progress.bg = p['base']
# Completion
cm = cc.completion
cm.fg = p['text']
cm.odd.bg = cm.even.bg = p['mantle']
cm.category.bg, cm.category.fg = p['base'], p['blue']
cm.category.border.top = cm.category.border.bottom = p['base']
cm.item.selected.bg, cm.item.selected.fg = p['blue'], p['base']
cm.item.selected.border.top = cm.item.selected.border.bottom = p['blue']
cm.item.selected.match.fg = p['base']
cm.match.fg = p['peach']
cm.scrollbar.bg, cm.scrollbar.fg = p['mantle'], p['surface']
# Hints, prompts, messages, downloads
cc.hints.bg, cc.hints.fg, cc.hints.match.fg = p['yellow'], p['base'], p['overlay']
cc.keyhint.bg, cc.keyhint.fg, cc.keyhint.suffix.fg = p['mantle'], p['text'], p['yellow']
cc.prompts.bg, cc.prompts.fg, cc.prompts.border = p['mantle'], p['text'], f"1px solid {p['surface']}"
cc.prompts.selected.bg, cc.prompts.selected.fg = p['blue'], p['base']
for lvl, col in [('info', p['blue']), ('warning', p['yellow']), ('error', p['red'])]:
    m = getattr(cc.messages, lvl)
    m.bg, m.fg, m.border = p['mantle'], col, p['mantle']
cc.downloads.bar.bg = p['crust']
cc.downloads.start.bg, cc.downloads.stop.bg = p['blue'], p['green']
cc.downloads.error.bg = p['red']
cc.contextmenu.menu.bg, cc.contextmenu.menu.fg = p['mantle'], p['text']
cc.contextmenu.selected.bg, cc.contextmenu.selected.fg = p['blue'], p['base']
