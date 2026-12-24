# Notch Notes

Sticky notes that live in your MacBook's notch. Hover over it and they drop down. Move away and they tuck themselves back in.

![Notes drop down from the notch, bananas are added to a grocery list, and the notes close again](docs/demo.gif)

## Install

You need a Mac with Apple silicon and macOS 14 or later.

### With npx

If you have [Node](https://nodejs.org) 18 or later, run this in Terminal:

```sh
npx notch-notes
```

It puts the app in your Applications folder and opens it. To update, run `npx notch-notes@latest`.

### With the disk image

1. Download [Notch-Notes.dmg](https://github.com/meetg0d/notch-notes/releases/latest/download/Notch-Notes.dmg) and open it.
2. Drag Notch Notes onto Applications.
3. Open it from Applications. macOS blocks it the first time, so close the message.
4. Go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**.

macOS blocks it because the app isn't notarized by Apple. If you'd rather not trust a download, [build it yourself](#build-it-yourself).

## Use

| To | Do this |
| :--- | :--- |
| See your notes | Hover over the notch |
| Write | Click a note, then press Esc or click somewhere else when you're done |
| Add a note | Click **+**, or press ⌘N while writing |
| Change a note's color, or delete it | Hover over the note and use the dots or the trash |
| Bring back a deleted note | Click **Undo** within 15 seconds |
| Open at login, or quit | Click **⋯** |

There is no icon in the Dock or the menu bar. On a screen without a notch, look for a small black tab at the top.

## Your notes

Notes are saved as you type, in `~/Library/Application Support/Notch Notes/notes.json`. They stay on your Mac, and the app never goes online.

To remove the app, quit it from the **⋯** menu and move it to the Trash. Delete that folder as well if you don't want to keep your notes.

## Build it yourself

You need Xcode 26 and [uv](https://docs.astral.sh/uv/), which runs the tool that makes the disk image.

```sh
git clone https://github.com/meetg0d/notch-notes.git
cd notch-notes
./build-dmg.sh
```

The disk image ends up in `dist/`, and an app you built yourself opens without the warning. To sign it with your own certificate, set `SIGN_IDENTITY` to the certificate's name.

After that, `./build-npm.sh` packs the npm package with the app from that disk image.

Run the tests with `swift test`. Notes will open and close on your screen for a few seconds.

## License

[MIT](LICENSE)
