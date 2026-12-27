<p align="center">
  <a href="https://min.tools/passmin/"><img src="docs/images/icon.png" width="128" alt="Passmin icon"></a>
</p>

<h1 align="center">Passmin</h1>

<p align="center"><strong>Passwords made on your Mac.</strong></p>

<p align="center">
  Generate passphrases, passwords and PINs offline. Match a site’s password rules or turn a service name into a memory cue. Passmin remembers your settings and keeps no password history.
</p>

<p align="center">
  <a href="https://min.tools/passmin/">Website</a>&nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="https://min.tools/passmin/support/">Support</a>&nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="https://github.com/min-tools/passmin-macos/issues">Issues</a>&nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="PRIVACY.md">Privacy</a>&nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="#build-and-test">Build</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&amp;logoColor=white" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Mac-Universal-000000?logo=apple&amp;logoColor=white" alt="Universal build for Apple silicon and Intel Macs">
  <img src="https://img.shields.io/badge/Swift-AppKit%20%2B%20SwiftUI-F05138?logo=swift&amp;logoColor=white" alt="Swift, AppKit and SwiftUI">
  <a href="https://www.eff.org/dice"><img src="https://img.shields.io/badge/EFF-7%2C776%20words-2ea44f" alt="EFF’s 7,776-word list"></a>
  <a href="PRIVACY.md"><img src="https://img.shields.io/badge/privacy-no%20history-6f42c1" alt="No password history"></a>
  <img src="https://img.shields.io/badge/Mac%20App%20Store-coming%20soon-0d84ff?logo=apple&amp;logoColor=white" alt="Coming soon to the Mac App Store">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-PolyForm%20Strict%20%2B%20added%20permissions-blue" alt="PolyForm Strict License 1.0.0 with added permissions for personal modification and contributions"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/hero-dark.png">
    <img src="docs/images/hero-light.png" width="900" alt="Passmin showing a six-word example passphrase separated by spaces and an estimate of 78 bits.">
  </picture>
</p>

- **Passphrases you can read**<br>
  Start with six random words separated by spaces. Choose 4 to 16 words, change or remove the separator, capitalize each word or add a random digit at the end.
- **Passwords that fit a site’s rules**<br>
  Choose 8 to 32 characters, specify which symbols are allowed and exclude individual characters. Passmin skips look-alikes such as O and 0 by default.
- **PINs with leading zeros**<br>
  Generate 4 to 16 digits. Passmin preserves every digit when you copy a PIN, even if it starts with zero.
- **Copy without revealing**<br>
  Press **⌘C** to copy a hidden result. If you need to type it by hand, press **⌘Y** to reveal it. Colors help you tell digits and symbols apart in passwords.
- **Temporary clipboard copies**<br>
  Passmin clears its own copy after 30 seconds or when you quit, whichever comes first. Anything you copy afterward stays on the clipboard.
- **Memory cues from service names**<br>
  Convert letters to phone keypad digits and see their sum. Anyone who knows the name gets the same digits.

## Generate a password

1. Press **⌥⌘1** for a passphrase, **⌥⌘2** for a password or **⌥⌘3** for a PIN.
2. Adjust the settings or press **⌘R** for a fresh result. Press **⌘Y** to show or hide it without changing it.
3. Press **⌘C** to copy the result, then **⌘V** to paste it. You can paste the same copy several times before it clears.

If you select text in an input field, **⌘C** copies that selection instead. The 30-second timer only applies to generated results and Converter values.

> [!NOTE]
> Passmin runs on Apple silicon and Intel Macs with macOS 14 or later. You can [build it from source](#build-and-test).

## How generation works

Passmin uses your Mac’s system random number generator. It picks each passphrase word independently from [EFF’s Long Wordlist](https://www.eff.org/dice), so a word can appear more than once.

Passwords default to 20 characters and PINs to 6 digits. Each password includes at least one character from each set you choose. Symbols must be ASCII punctuation. Exclusions are case-sensitive and must leave at least one character in each selected set and at least two different characters overall.

Passmin estimates randomness to the nearest bit. For passphrases, only the words count. Six words give an estimate of 78 bits, even if you add a digit. For passwords, the estimate counts all combinations that meet your rules. Each has the same chance of being chosen. PINs show bits without a strength rating. Six digits give about 20 bits.

Passmin remembers your last tool, mode and settings, including whether to show results in each mode. If you leave a PIN visible, the next PIN will also be visible after a restart.

## Converter

Converter maps letters A–Z to phone keypad digits. It reads up to 128 characters and ignores spaces, numbers and punctuation. Results appear as soon as the name contains a letter from A to Z and disappear when you clear it.

For example, “Velora” gives `835672`. The first two digits are `83` and the digits add up to `31`. Click any value to copy it in full.

Anyone who knows the name gets the same digits. Different names can also produce the same digits. Use these values as memory cues and generate a separate random passphrase for each account.

## In-app shortcuts

| Shortcut | Action |
| --- | --- |
| ⌘1 | Generator |
| ⌘2 | Converter |
| ⌥⌘1 | Switch to Passphrase |
| ⌥⌘2 | Switch to Password |
| ⌥⌘3 | Switch to PIN |
| ⌘R | Generate again |
| ⌘Y | Reveal or hide the current result |
| ⌘C | Copy selected text or, in Generator, the current result if nothing is selected |
| ⌘K | Clear the service name, result and Passmin’s clipboard copy without resetting settings or the daily limit |

## Passmin Pro

The free trial starts when you first download Passmin from the Mac App Store. You can copy as often as you like for 30 days. The trial ends automatically without starting a subscription or charging you.

After the trial, you get one free copy per day across all three generator modes. Only successful copies count. A second copy that day requires Pro, even for the same result. The limit resets at local midnight. You can always generate and reveal results for free. Converter copies are unlimited.

Passmin Pro removes the daily copy limit. Choose a yearly subscription that renews automatically or a one-time lifetime purchase. You can restore purchases with the same Apple Account.

## Build and test

Use full Xcode 16 or later with Swift 6 and Python 3. Passmin includes its word list and has no external package dependencies.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
swift test -Xswiftc -DPASSMIN_APP_STORE
./scripts/build.sh --app-store
./scripts/build.sh
```

The tests use an in-memory clipboard and preferences. All local builds use ad hoc signatures and the bundle ID `tools.min.passmin`. The builder checks the signature, icon, privacy policy and word list before replacing the previous app. It then updates the bundle timestamp.

* With `--app-store`, the script builds `build/App Store/Passmin.app` from the public AppStore configuration. Without a verified app transaction, this local build cannot start a production trial.
* With no arguments, the script builds `build/Source/Passmin.app` in a public checkout. Its local trial starts when you accept the welcome notice.
* If the private builder is present, the default output is `build/Unlocked/Passmin.app`. It skips the trial and StoreKit.

The builder keeps Xcode’s compiler files and debug symbols under `.build/`.

## Mac App Store

The shared scheme archives the `AppStore` configuration with `PASSMIN_APP_STORE`. In production, StoreKit verifies the date of the original download. In verified StoreKit test environments, the trial starts when you accept the welcome notice. Neither purchase starts the trial. Leave introductory offers off.

Configure these products in App Store Connect. The app displays the localized prices returned by StoreKit.

| Product | Product ID | Type | US base price |
| --- | --- | --- | --- |
| Passmin Pro Yearly | `tools.min.passmin.pro.yearly` | Auto-renewable subscription, one year | $9.99 |
| Passmin Pro Lifetime | `tools.min.passmin.pro.lifetime` | Non-consumable | $39.99 |

`Passmin.storekit` provides these products for optional local Xcode testing. It stays outside the app bundle. Test purchases, cancellation, renewal, expiry, Family Sharing, revocation and restore in the sandbox before release.

## Resources

To rebuild the icon, run `swift scripts/icon.swift`, then `iconutil -c icns .build/Passmin.iconset -o Sources/PassminApp/Resources/PassminIcon.icns`.

The unmodified EFF word list is distributed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See [credits](Sources/PassminApp/Resources/Credits.txt).

## License

Copyright © 2026 [Ilia Ross](https://github.com/iliaross). Passmin’s original source uses the [PolyForm Strict License 1.0.0](LICENSE) with added permissions for personal modification and [contributions](CONTRIBUTING.md). The Mac App Store edition uses [Apple’s standard EULA](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/).
