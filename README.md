# VencordPlugin

> Vibe-coded with AI assistance. Use at your own risk. Review the source code before running the installer or using the plugins.

A collection of plugins for [Vencord](https://vencord.dev/), installed together with one BAT file: join and follow your friends' calls, see who you spend the most call time with, track your play time, and send your own stickers without Nitro.

## Plugins

- **CallBuddies:** counts how long you have been in calls with each person. Right-click someone to see **In calls together**, or open the plugin's settings for your top 25. It counts while Discord is open on this PC, starting from when you install it; time while your PC sleeps is not counted.
- **FriendCalls:** right-click a friend and choose **Join Their Call** to go straight to the voice channel they are in, or **Notify When They Join a Call** to get an alert. You only see calls in channels you have access to, and alerts stay quiet while you are on Do Not Disturb. **Join Sound** sets an MP3 for that friend, which plays when they join a call or enter yours. In your call it replaces Discord's own join sound. Each friend's sound has its own volume slider in the same menu. Sounds stop after 10 seconds.
- **GameTime:** counts how long you play each game that Discord detects (the ones it shows as "Playing"). Open the plugin's settings for your top 25. Game launchers like Steam are not counted, and it only counts while Discord is open.
- **StickerBox:** a button next to the chat bar that holds your own pictures and GIFs. Click one to send it as a normal image, without Nitro. Add pictures from your PC, or right-click one in a chat and choose **Save to Sticker Box**. They are stored on your PC, up to 10 MB each.

Each plugin can be turned off on its own in Vencord's plugin settings.

## Your data

Everything the plugins save (call times, play times, join sounds, stickers) stays inside Discord on your PC. Nothing is uploaded except a sticker you choose to send, and it is not shared between PCs. Turning a plugin off keeps its data; turning it back on continues where it left off.

## Install on Windows

1. Open [Install VencordPlugin.bat](./Install%20VencordPlugin.bat) and click **Download raw file**.
2. Fully quit Discord using its icon next to the Windows clock, then double-click the BAT.
3. Open Discord. The plugins are enabled by default and listed in Vencord's plugin settings.

The BAT downloads the prebuilt Windows package and uses the official Vencord installer. It installs under `%LOCALAPPDATA%\VencordPlugin`. Saved settings carry over between updates.

Discord can only run one Vencord build at a time. Installing this replaces any other Vencord build, such as AutoWatchStreams, and the other way around.

You can download and run the BAT without signing into GitHub.

## Update

Quit Discord and run the same BAT again. It downloads the current build from `main` and reapplies it to Discord. This build uses the BAT for updates and ships with Vencord's built-in updater disabled.

## Add a plugin

1. Put the plugin in its own folder under `src`, for example `src/myPlugin/index.tsx`.
2. Run `powershell -ExecutionPolicy Bypass -File build.ps1` (needs Git and Node.js). It builds Vencord with every plugin in `src` and writes a new `VencordPlugin-Windows.zip`.
3. Add the plugin to the list above, then commit and push. The next run of the BAT installs it.

## Source

The plugin source in [src](./src) is available under GPL-3.0-or-later. The [Windows package](./VencordPlugin-Windows.zip) includes the matching Vencord source and license in `Vencord-Source.zip`. This custom build is based on Vencord 1.15.22 (`d2ca11f`), modified to include the plugins in `src` and use the BAT for updates.
