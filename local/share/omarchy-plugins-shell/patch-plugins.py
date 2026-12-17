#!/usr/bin/env python3
"""Idempotent fixes applied to the installed Omarchy plugins for this host.

1. Qt 6.12's QtQuick exports its own `Color` singleton, which shadows the
   qs.Commons `Color` for unqualified uses. Qualify them as `Commons.Color`.
2. Batou look (the batou-shell Quickshell bar, ~/.config/quickshell/Theme.qml): the
   few values the plugins hard-code instead of taking them from Commons or
   their settings (badge/chip/thumbnail radii, Switch Magic's gradient wash,
   hint text size). Each entry replaces an exact snippet; one that already
   carries the new text is skipped, one whose old text is gone is reported
   (upstream changed it: look at the file and adapt the entry).

Re-run after copying a plugin update into ~/.config/omarchy/plugins, then
restart the plugin host (see README.md).
"""
import os, re, sys
from pathlib import Path

root = Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config')) / 'omarchy/plugins'

# ---------------------------------------------------------------- 1. Color
pattern = re.compile(r'(?<![.\w])Color\.')
for plugin in ('expose.window-overview', 'renanmt.switch-magic'):
    for path in (root / plugin).rglob('*.qml'):
        if '/tests/' in str(path):
            continue
        text = path.read_text()
        if 'import qs.Commons' not in text or not pattern.search(text):
            continue
        new = pattern.sub('Commons.Color.', text)
        if not re.search(r'^import qs\.Commons as Commons\s*$', new, re.M):
            new = re.sub(r'^(import qs\.Commons\s*)$', r'\1\nimport qs.Commons as Commons', new, count=1, flags=re.M)
        path.write_text(new)
        print('patched', path)

# ---------------------------------------------------------------- 2. Batou look
# Bar tokens: radius 4, inner radius 2 (rows, chips, thumbnails), thumbnail
# backing #121212 (Commons.Color.background), selected = flat accent wash,
# small text 11px without tracking.
SM = 'renanmt.switch-magic'
EX = 'expose.window-overview'
PATCHES = [
    # Switch Magic: a backing colour for previews, like the dock previews.
    (SM, 'SwitchMagic.qml',
     'surface: Commons.Color.menu.background, text: Commons.Color.menu.text, muted: Commons.Color.muted,',
     'surface: Commons.Color.menu.background, text: Commons.Color.menu.text, muted: Commons.Color.muted, inset: Commons.Color.background, /* batou */'),
    # Page indicator: thin bar-like ticks instead of pills.
    (SM, 'SwitchMagic.qml',
     'width: index === root.selected % 15 ? 22 : 5; height: 5; radius: 3',
     'width: index === root.selected % 15 ? 22 : 6; height: 3; radius: 1 /* batou */'),
    # Hints: the bar's small size, no letter spacing.
    (SM, 'SwitchMagic.qml',
     'color: root.themeColors.muted; font.family: root.fontFamily; font.pixelSize: 10; font.letterSpacing: 0.6',
     'color: root.themeColors.muted; font.family: root.fontFamily; font.pixelSize: 11 /* batou */'),
    # Window card: flat selection wash instead of the accent gradient.
    (SM, 'components/WindowCard.qml',
     '''        Rectangle {
            anchors.fill: parent; anchors.margins: 2; radius: Math.max(0, root.radius - 2)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(root.themeColors.accent, root.selected ? root.style.tintOpacity : root.style.tintOpacity / 4) }
                GradientStop { position: 1; color: "transparent" }
            }
        }''',
     '''        Rectangle { // batou: flat accent wash, like the bar's selected rows
            anchors.fill: parent; anchors.margins: parent.border.width; radius: Math.max(0, root.radius - parent.border.width)
            color: root.selected ? Qt.alpha(root.themeColors.accent, root.style.tintOpacity) : "transparent"
            Behavior on color { ColorAnimation { duration: root.duration } }
        }'''),
    (SM, 'components/WindowCard.qml',
     '''        radius: Math.max(0, root.radius - root.style.padding)
        color: Qt.alpha(root.themeColors.text, 0.035)''',
     '''        radius: 2 // batou: inner radius
        color: root.themeColors.inset || Qt.alpha(root.themeColors.text, 0.035)'''),
    (SM, 'components/WindowCard.qml',
     'height: width; radius: width * 0.26',
     'height: width; radius: 2 /* batou */'),
    (SM, 'components/WindowCard.qml',
     'width: badge.implicitWidth + 16; height: 22; radius: 6',
     'width: badge.implicitWidth + 12; height: 18; radius: 2 /* batou */'),
    # Workspace chip: a 22px slot like the bar's buttons, centred on the labels.
    (SM, 'components/WindowCard.qml',
     '''            visible: root.style.showWorkspace; anchors.right: parent.right; y: 6
            width: 30; height: 30; radius: 9; color: Qt.alpha(root.themeColors.text, 0.06)
            Text { anchors.centerIn: parent; text: root.windowInfo.workspaceName; color: root.themeColors.muted; font.pixelSize: 11; font.family: root.cardFont; elide: Text.ElideRight; width: 25;''',
     '''            visible: root.style.showWorkspace; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter // batou
            width: 22; height: 22; radius: 2; color: Qt.alpha(root.themeColors.text, 0.06)
            Text { anchors.centerIn: parent; text: root.windowInfo.workspaceName; color: root.themeColors.muted; font.pixelSize: 11; font.family: root.cardFont; elide: Text.ElideRight; width: 20;'''),
    # Spaces cards: same selection wash, radii and chip.
    (SM, 'components/SpaceCard.qml',
     '''        Behavior on border.color { ColorAnimation { duration: root.duration } }
    }
    Item {
        id: previewGrid''',
     '''        Behavior on border.color { ColorAnimation { duration: root.duration } }
        Rectangle { // batou: flat accent wash, like the bar's selected rows
            anchors.fill: parent; anchors.margins: parent.border.width; radius: Math.max(0, root.radius - parent.border.width)
            color: root.selected ? Qt.alpha(root.themeColors.accent, root.style.tintOpacity) : "transparent"
            Behavior on color { ColorAnimation { duration: root.duration } }
        }
    }
    Item {
        id: previewGrid'''),
    (SM, 'components/SpaceCard.qml',
     '''                radius: 5
                color: Qt.alpha(root.themeColors.text, 0.05)''',
     '''                radius: 2 // batou: inner radius
                color: root.themeColors.inset || Qt.alpha(root.themeColors.text, 0.05)'''),
    (SM, 'components/SpaceCard.qml',
     '                        radius: width * 0.26',
     '                        radius: 2 // batou'),
    (SM, 'components/SpaceCard.qml',
     '''            height: 22
            radius: 7''',
     '''            height: 18
            radius: 2 // batou'''),
    (SM, 'components/SpaceCard.qml',
     '            width: 30; height: 30; radius: 9',
     '            width: 22; height: 22; radius: 2 // batou'),
    # Exposé search field: the runner's search glyph (Nerd Font, faint) and a
    # height closer to the runner's 30px field inside its card.
    (EX, 'Overview.qml',
     '''                                text: "⌕"
                                textFormat: Text.PlainText
                                color: Commons.Color.menu.text''',
     '''                                text: String.fromCodePoint(0xF002) // batou: runner search glyph
                                textFormat: Text.PlainText
                                color: Commons.Color.muted'''),
    (EX, 'Overview.qml',
     'Layout.preferredHeight: Style.space(48)',
     'Layout.preferredHeight: Style.space(40) /* batou */'),
    # Switch Magic preferences (F2): the bar's popup frame and a plain title
    # instead of the Switch Magic logo wordmark; buttons in the bar's states.
    (SM, 'components/SettingsPanel.qml',
     '''    radius: 26; color: themeColors.surface
    border.width: 1; border.color: Qt.alpha(themeColors.text, .16)''',
     '''    radius: 4; color: themeColors.surface // batou: bar popup frame
    border.width: 2; border.color: Qt.alpha(themeColors.accent, .93)'''),
    (SM, 'components/SettingsPanel.qml',
     'Brand { showCredit: false; x: 30; y: 22; themeColors: root.themeColors; fontFamily: root.fontFamily; textSize: 20; sparkleSize: 30; tracking: 2 }',
     'Text { x: 30; y: 34; text: "Switch Magic"; color: root.themeColors.text; font.family: root.fontFamily; font.pixelSize: 13 } // batou: no wordmark'),
    (SM, 'components/MagicButton.qml',
     '''    color: chosen ? Qt.alpha(accent, 0.18) : mouse.containsMouse ? Qt.alpha(foreground, 0.08) : Qt.alpha(foreground, 0.035)
    border.width: 1
    border.color: (chosen || activeFocus) ? Qt.alpha(accent, 0.65) : Qt.alpha(foreground, 0.10)''',
     '''    color: chosen ? Qt.alpha(accent, 0.32) : mouse.containsMouse ? Qt.alpha(accent, 0.18) : "transparent" // batou: bar states
    border.width: activeFocus ? 1 : 0
    border.color: Qt.alpha(accent, 0.93)'''),
]

failed = 0
for plugin, rel, old, new in PATCHES:
    path = root / plugin / rel
    if not path.exists():
        print('missing', path, file=sys.stderr); failed += 1; continue
    text = path.read_text()
    if new in text:
        continue
    if old not in text:
        print('NOT FOUND in', path, '->', old.strip().splitlines()[0][:70], file=sys.stderr)
        failed += 1
        continue
    path.write_text(text.replace(old, new, 1))
    print('patched', path, '(batou)')

# Rounded-rect radii in Switch Magic's preferences components: everything the
# plugin rounds at 7-18px becomes the bar's inner radius (2). A regex, so a
# re-run changes nothing; slider tracks/handles (radius 2/6) are left alone.
RADIUS_FILES = ['SettingsPanel.qml', 'MagicButton.qml', 'ViewCarousel.qml', 'ViewPreview.qml',
                'PropertyEditor.qml', 'ShortcutPicker.qml', 'KeyboardTextField.qml']
radius_re = re.compile(r'\bradius: (?:7|8|9|10|12|14|15|16|18)\b')
for name in RADIUS_FILES:
    path = root / SM / 'components' / name
    if not path.exists():
        continue
    text = path.read_text()
    new = radius_re.sub('radius: 2', text)
    if new != text:
        path.write_text(new)
        print('patched', path, '(batou radii)')

sys.exit(1 if failed else 0)
