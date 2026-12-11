# Platforms

Bitanon runs on Android, iOS, macOS, Windows, Linux and the web. This page covers what differs between them, the layouts, the keyboard, the theme and accessibility.

## What each platform supports

| Feature | Android | iOS | macOS | Windows | Linux | Web |
| --- | --- | --- | --- | --- | --- | --- |
| Scan a QR code with the camera | Yes | Yes | Yes | No | No | Yes |
| Scan a QR code from an image | Yes | Yes | Yes | No | No | No |
| Biometric unlock | 9 and later | Yes | Signed builds | No | No | No |
| Screen capture blocked | Yes | No | Yes | Yes | No | No |
| Cover in the app switcher | Yes | Yes | No | No | No | No |
| Network time with no request to another site | 13 and later | No | No | No | No | Yes |
| Paste a setup link, import from a file, back up and restore | Yes | Yes | Yes | Yes | Yes | Yes |

The app needs Android 7, iOS 14 or macOS 10.15 at least. [Security](security.md) explains biometric unlock, screen capture and network time on each platform.

## Installing

Download the packages from [Releases](https://github.com/bitanon/authenticator/releases/latest). Each release lists their checksums in `SHA256SUMS`.

- **Android:** the ARM64 APK suits most phones, ARMv7 older ones, and x86-64 emulators and Chromebooks.
- **macOS:** the download isn't signed by Apple yet, so macOS stops its first launch. Open **System Settings**, then **Privacy & Security**, and choose **Open Anyway**. Biometric unlock needs a signed build, so this one unlocks with the passphrase.
- **Windows:** the download isn't signed yet, so SmartScreen may warn about an unknown publisher. Choose **More info**, then **Run anyway**.
- **Linux:** the packages need glibc 2.38 or later, as in Ubuntu 24.04, Debian 13 and later.
- **iOS** comes later, through the App Store.

## Layouts

The app picks a layout from the window's width:

- **Compact** (under 700 px, such as phones): one page at a time. The vault list comes first, then a vault's accounts, then an account.
- **Medium** (700 to 1099 px): the accounts and an account's details side by side, with a vault switcher in the header. With no vault chosen, the vault list fills the window.
- **Expanded** (1100 px and wider): the vault rail, the accounts and the details. Pages open beside the rail.

Prompts open as bottom sheets in the compact layout and as dialogs in the wider ones.

Desktop windows open at 1200 by 800 px, centered, and can't shrink below 380 by 600 px.

## Keyboard shortcuts

On Apple devices, use Cmd where the table says Ctrl.

| Keys | Action |
| --- | --- |
| Ctrl+K | **Find anything**: run a command, open a vault, copy a code or change a setting |
| Ctrl+F | **Search accounts** |
| Ctrl+L, or Ctrl+Shift+L on the web | **Lock now** |
| Ctrl+, | **Settings** |
| Enter in the search | Copy the matching code ([Search](accounts.md#search) has the rule) |
| Down in the search | Move to the accounts |
| Up and Down in Find anything | Move through the results |
| Esc | Clear the search, then leave it, or close a prompt |

Why Lock adds Shift on the web: browsers keep Ctrl+L for the address bar.

In Find anything, type "theme", "auto-lock", "lock when leaving" or "backup reminder" to change that setting. On desktop and the web, **Keyboard shortcuts** in Settings lists the shortcuts.

### Forms

Every form submits with Enter and closes with Esc. Where you choose a new passphrase (first run and **Change passphrase**), Enter only closes the keyboard, and only the form's button submits. Why: a half-typed passphrase is never used.

## Appearance

**Appearance** in Settings chooses the theme from small previews: **System** follows the device, or choose **Light** or **Dark**.

The theme applies while the app is locked and survives a restart, since settings are stored unencrypted ([Security](security.md#what-is-stored-unencrypted)). While the app is locked, Settings opens from the button at the top right and holds only Appearance and About, plus Keyboard on desktop and the web.

Text uses the Geist typeface, except in the Windows app, which uses the system's Segoe UI so text looks as sharp as in other Windows apps. Codes use Geist Mono everywhere.

## Accessibility

- Every control has a label, and screen readers read codes digit by digit.
- Text stays usable at 200% size.
- Keyboard focus is always visible.
- Colors meet WCAG AA contrast in both themes.
- Animations stop when the system asks for reduced motion.
