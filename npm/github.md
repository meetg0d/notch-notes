# Notch Notes

Sticky notes that live in your MacBook's notch. Hover over it and they drop down. Move away and they tuck themselves back in.

![Notes drop down from the notch, bananas are added to a grocery list, and the notes close again](https://raw.githubusercontent.com/meetg0d/notch-notes/main/docs/demo.gif)

The easiest way to install it is the disk image from the [latest release](https://github.com/meetg0d/notch-notes/releases/latest).

To install it from GitHub Packages instead, you need Node 18 or later and a GitHub [personal access token (classic)](https://github.com/settings/tokens) with the `read:packages` scope. GitHub asks for one even though this package is public. Sign in with your GitHub username, and the token as the password:

```sh
npm login --scope=@meetg0d --auth-type=legacy --registry=https://npm.pkg.github.com
npx @meetg0d/notch-notes
```

This puts the app in your Applications folder and opens it. You need a Mac with Apple silicon and macOS 14 or later.
