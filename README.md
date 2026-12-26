# Passmin

Passmin generates passphrases, passwords and PINs on your Mac. It also converts service names to phone keypad digits. Both tools work offline on macOS 14 or later.

## Passmin Pro

The free trial starts when you first download Passmin from the Mac App Store. You can copy as often as you like for 30 days. The trial ends automatically without starting a subscription or charging you.

After the trial, you get one free copy per day across all three generator modes. Only successful copies count. A second copy that day requires Pro, even for the same result. The limit resets at local midnight. You can always generate and reveal results for free. Converter copies are unlimited.

Passmin Pro removes the daily copy limit. Choose a yearly subscription that renews automatically or a one-time lifetime purchase. You can restore purchases with the same Apple Account.

## Generate a password

Passmin uses your Mac’s system random number generator. The default passphrase is six words separated by spaces.

* Passphrases use 4 to 16 words chosen independently from [EFF’s Long Wordlist](https://www.eff.org/dice). A word can appear more than once. You can change or remove the separator, capitalize each word and add a random digit at the end.
* Passwords use 8 to 32 characters, with 20 by default. Each password includes at least one character from each set you choose. Symbols must be ASCII punctuation. Passmin skips look-alikes by default. Exclusions are case-sensitive and must leave at least one character in each selected set and at least two different characters overall.
* PINs use 4 to 16 digits, with 6 by default. A PIN can start with zero.

Passmin estimates randomness to the nearest bit. For passphrases, only the words count. Six words give an estimate of 78 bits, even if you add a digit. For passwords, the estimate counts all combinations that meet your rules. Each has the same chance of being chosen. PINs show bits without a strength rating. Six digits give about 20 bits.

Changing the generator mode or its settings replaces the current result. Revealing or hiding it keeps the same value. Passmin remembers your last tool, mode and settings, including whether to show results in each mode. If you leave a PIN visible, the next PIN will also be visible after a restart.

Passmin keeps no result history. It clears copied results and Converter values after 30 seconds or when you quit, whichever comes first. You can paste the same copy several times. Passmin leaves newer clipboard contents alone. The timer doesn’t apply to text you select and copy from an input field. See [Privacy](PRIVACY.md).

## Converter

Inspired by [Keypadify](https://ross.gdn/keypadify/), Converter maps letters A–Z to phone keypad digits. It reads up to 128 characters and ignores spaces, numbers and punctuation. Results appear as soon as the name contains a letter from A to Z and disappear when you clear it.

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
| ⇧⌘K | Clear the service name, result and Passmin’s clipboard copy without resetting settings or the daily limit |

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
