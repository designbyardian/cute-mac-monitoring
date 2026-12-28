# Cute Mac Monitoring

English | [Bahasa Indonesia](README.id.md)

A small cat at the edge of your screen that keeps an eye on your MacBook. When the Mac runs hot, it gets grumpy. Stroke its head with the cursor and it is happy.

![The open widget in light mode](gambar/light.png)

## What it shows

- CPU and GPU usage and temperature, plus RAM in use
- The three apps using the most CPU. Click a name to quit that app.
- Battery time left, battery health, SSD health, and the fan
- Internet speed (turn it on in the settings)
- Battery level of a connected headset, mouse, or keyboard

Click the gear icon on the widget to choose what it shows and to change the theme. There are 20 illustrated themes and a plain one, each for light and dark mode.

![The open widget in dark mode](gambar/dark.png)

## Change the character

Click the gear icon and pick one of six 3D heads: the MATCH ON cat, a white cat, a shiba, a poodle, a panda, or a fox. They all watch the cursor, like to be petted, and get grumpy when the Mac is hot.

![Characters and themes in the settings window](gambar/characters.png)

## Language

The widget follows the main language of macOS. It is in Indonesian when macOS is, and in English for every other language.

## What you need

- A Mac with an Apple chip (M1 or newer)
- macOS 13 or newer

So far this app has only been tried on one MacBook with macOS 15. On other models, some data may show as "–".

## Install

1. Download `Cute-Mac-Monitoring-1.0.zip` from the Releases page and open it.
2. Move `Cute Mac Monitoring.app` to the Applications folder.
3. Open the app. macOS will block it, because the app is not registered with Apple.
4. Open System Settings > Privacy & Security, scroll down, and click **Open Anyway**.

The widget appears at the right edge of the screen. Move the cursor over it to open it, or right-click it for the menu.

The first time it opens, the app asks for permission to send heat alerts and sets itself to open at login. You can turn both off in the right-click menu.

## Build it yourself

Install Apple's developer tools with `xcode-select --install`, then run:

```sh
./build.sh
```

The result is in `~/Applications/Cute Mac Monitoring.app`.

## Privacy

All data is read and shown on your own Mac. The app sends nothing to the internet.

## Limits

Temperatures and headset battery levels come from internal macOS functions, because Apple offers no official way to read them. They may stop working after a macOS update.

## Uninstall

1. Right-click the widget, turn off **Open at login**, then choose **Quit Cute Mac Monitoring**.
2. Delete `Cute Mac Monitoring.app`.
3. To delete its settings too, run `defaults delete local.monitor-mac`.

## License

The code uses the MIT license, see `LICENSE`. The animal pictures and the logo have their own terms, see `LICENSE-GAMBAR.md`.
