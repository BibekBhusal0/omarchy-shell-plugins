# Better Lock

A custom lock screen service for Omarchy, cloned from the built-in `omarchy.lock`.

![Better Lock preview](preview.png)

## Features

From the built-in `omarchy.lock`:

- Password and fingerprint PAM authentication with session lock handling

New in this clone:

- Big customizable date and time display above the password input field
- Power action controls at the bottom for Shutdown, Restart, and Sleep
- Integrated MPRIS media widget showing currently playing track title, artist, and playback controls (previous, play/pause, next)
- Security prompt for "Forgot password" that alerts and blanks the screen
- Separate password and fingerprint PAM authentication flows
- Full keyboard navigation across every control
- Optional keyboard layout and Caps Lock indicators below the password field (off by default)
- Configurable wallpaper dim and blur
- Optional English and Russian interface language

## Requirements

- Omarchy quattro

## Install

This is a personal clone of the built-in `omarchy.lock`; on this machine it lives in the shell plugin monorepo and is installed under the id `bibek.lock`. To install from the standalone repo on a fresh system:

```bash
omarchy plugin add https://github.com/BibekBhusal0/omarchy-better-lock.git --enable
```

## Configuration

Options live in `~/.config/omarchy/lock.json` (re-read every 10 seconds, so edits apply without a shell restart):

```json
{
  "language": "auto",
  "timeFormat": "hh:mm AP",
  "dateFormat": "dddd, MMMM d",
  "showKeyboardLayout": false,
  "showCapsLock": false,
  "showMedia": true,
  "showForgotPassword": true,
  "allowFingerprint": true,
  "screenOffSeconds": 5,
  "suspendSeconds": 0,
  "forgotPasswordScreenOffSeconds": 3.5,
  "backgroundDim": 0.35,
  "backgroundBlur": 1.0,
  "backgroundBlurMax": 128,
  "backgroundBlurMultiplier": 1.6
}
```

Set `language` to `"auto"` to follow Omarchy, or `"en"` / `"ru"` to override the lock screen language. Numeric values are clamped: dim and blur 0 to 1, blur max 0 to 128, blur multiplier 0 to 2. Set any timer to `0` to disable it. `screenOffSeconds` blanks the display after locked inactivity, `suspendSeconds` suspends after locked inactivity, and `forgotPasswordScreenOffSeconds` controls the delay after pressing Forgot password.

## Uninstall

```bash
omarchy plugin remove bibek.lock
```

## Credits

Lock screen service and layout adapted from the built-in `omarchy.lock` by the Omarchy team.

Keyboard layout indicator, Caps Lock warning, wallpaper effects, customizable timers, and the English/Russian catalogs are based on [jmihbay/omarchy-better-than-better-lock](https://github.com/jmihbay/omarchy-better-than-better-lock) (MIT).

This plugin is licensed under the [MIT License](../LICENSE).

## Others

Here are my other Omarchy plugins:

- [Focusd](https://github.com/BibekBhusal0/omarchy-focusd) - pomodoro timer with streak, history and daily goal
- [Better Media](https://github.com/BibekBhusal0/omarchy-better-media) - MPRIS now-playing with playback controls
- [Better Menu](https://github.com/BibekBhusal0/omarchy-better-menu) - fuzzy menu with app grid, calculator and web search
- [Obsidian Search](https://github.com/BibekBhusal0/omarchy-obsidian-search) - fuzzy-search your Obsidian vault
- [Readest](https://github.com/BibekBhusal0/omarchy-readest) - fuzzy-search your Readest library
- [Youtube Video Downloader](https://github.com/BibekBhusal0/omarchy-ytdl) - video downloads with progress and history

Please give a star if you find them useful!
