# CZUR Scanner Clean tweak

An optional Objective-C runtime tweak (`czur-tweak/CZURCleanTweak.m`) for a user-supplied copy of CZUR Scanner 5.5.5 for Mac. It hides and disables unwanted UI in the app:

- Video Booth / Visual Presenter UI, buttons, actions, and video settings
- login/account UI and login prompts
- purchase/renew/upgrade and store links (Amazon, eBay, AliExpress, Indiegogo, CZUR store)
- serial number / license / free-use-times / trial counters and settings
- suggestion & feedback buttons and menus
- microphone permission request

On the local edited copy, additional binary patches disable the region-lock check, Device Helper installer prompt, update checks, and CZUR network requests; the About panel displays the edited-version note (`Version 5.5.5 (430 — edited version)`).

The tweak is loaded as `Contents/Frameworks/CZURCleanTweak.dylib` inside the app bundle. No CZUR binaries are included in this repository; you need to supply your own copy of the app and inject the compiled dylib yourself. CZUR's software is subject to its own license terms.

## Build the tweak dylib

```bash
cd czur-tweak
xcrun clang -dynamiclib -fobjc-arc -framework Cocoa -framework Foundation \
  -mmacosx-version-min=14.0 -o CZURCleanTweak.dylib CZURCleanTweak.m
```

## License

No license is implied for CZUR's original software or trademarks. This tweak source is provided as-is for personal use.
