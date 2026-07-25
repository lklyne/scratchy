# Scratchy

An ephemeral notes scratchpad that lives on your home screen. One text field. Lines
fade over a week, then drop to an archive. Synced via iCloud.

## Shape

- **One screen, one text field.** No list, no nav, no add button, no settings.
- **A blob to the eye**, `[(text, touched)]` underneath. Editing a line resets its clock;
  leaving it alone lets it fade.
- **7 days**, opacity 1.0 → 0.35, then the line moves to the archive. Nothing is destroyed.
- **Archive** sits above the pad — scroll up past the top.
- **Widget** renders the faded text. Tap it, the app opens with the keyboard up.
- **Sync** is `NSUbiquitousKeyValueStore`, last-writer-wins. The widget reads an App Group.

Deliberately absent: AI, routing, CLI, tags, search, settings. The archive accumulates
real lines; that's the input for any of it later.

## Build

```sh
cp Local.xcconfig.example Local.xcconfig   # add your DEVELOPMENT_TEAM
xcodegen generate
open Scratchy.xcodeproj
```

`Scratchy.xcodeproj` and `Info.plist` are generated — `project.yml` is the source of truth.

Requires an App Group `group.com.lklyne.scratchy` on your team (Xcode's automatic
signing will create it) and iOS 26.
