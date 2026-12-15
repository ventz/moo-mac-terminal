# macOS Permissions and Moo

The only permission Moo asks for up front is **notifications**, and it
explains why before macOS asks. A few other prompts can name Moo: some come
from programs you run inside Moo, and two can come from Moo opening something
you asked for. This page explains each one, and what macOS's wording means.

## Table of Contents

- [At a Glance](#at-a-glance)
- [Notifications: the one permission Moo asks for up front](#notifications-the-one-permission-moo-asks-for-up-front)
- [Why macOS says Moo wants to "control your entire Mac"](#why-macos-says-moo-wants-to-control-your-entire-mac)
- [Should I allow it?](#should-i-allow-it)
- [Checking and removing permissions](#checking-and-removing-permissions)

## At a Glance

| Permission | Does Moo itself need it? | What triggers the prompt |
|---|---|---|
| **Notifications** | Only for banners. Moo's list, sound and Dock badge work without it. | Moo, after explaining first |
| **Accessibility** ("control your entire Mac and all apps") | No | A program running inside Moo |
| **Screen Recording** | No | A program running inside Moo |
| **Full Disk Access** | No | A program running inside Moo |
| **Automation** (controlling another app) | No | A program running inside Moo |
| **Files and Folders** (Desktop, Documents, Downloads, removable drives) | Only to open files there | A program inside Moo reading those folders, or Moo opening a file there, such as a Markdown preview of `~/Documents/notes.md` |
| **Local Network** | Only for browser tabs on your network | A program inside Moo, or a browser tab opening a device on your local network |

## Notifications: the one permission Moo asks for up front

When a program in one of your tabs, such as Claude Code, says it is waiting
for you, Moo can show a macOS banner, even while you are in another app.

Moo never lets macOS ask out of the blue. Until you choose
**Turn On Banners…**, Moo simply posts no banners. You find that button in:

- **Settings → Notifications**, under *Show system banners*
- the **menu bar bell**
- **Send Test Notification** at the bottom of Settings → Notifications

Each one first shows a note from Moo saying what banners are for and what
comes next. Choose **Continue**, and macOS asks whether Moo may send
notifications. Choose **Allow** there to get banners.

Without banners, Moo still lists every notification in the menu bar and in
**Window → Notifications** (⇧⌘U), plays its sound, badges and bounces the
Dock icon, and marks the waiting tab. See [Notifications](SETTINGS.md#notifications)
in the settings reference.

macOS asks only once. If you chose **Don't Allow**, the same places offer
**Open System Settings** instead, where you can turn notifications on for Moo
under **Notifications → Moo**.

## Why macOS says Moo wants to "control your entire Mac"

macOS 27 shows the Accessibility permission under a new name. In
**System Settings**, apps holding it are listed under
**System & App Protection Override**, each one labeled "Control your entire Mac and all apps", and the details sheet says
"This app can control your Mac and all of your apps as if it were you". Older
macOS versions list the same permission under **Privacy & Security →
Accessibility**. The permission is the same; only the wording is stronger.

Moo never asks for it. Moo does not read other apps' windows, send
keystrokes to them or record the screen, and it works the same without
these permissions.

So why does Moo show up in that list? macOS credits a permission request to
the app that **launched** the program asking. A script that drives another
app through `osascript`, a tool that sends keystrokes, a screenshot or
screen-recording utility, a UI test harness or an AI agent that operates your
Mac: run any of these in a Moo tab and the prompt names **Moo**, because Moo
started it. Terminal.app, iTerm2 and every other terminal show up in that
list for the same reason.

Moo is not told that a program inside it triggered the prompt, so it cannot
explain it in advance the way it does for notifications. This page is that
explanation.

## Should I allow it?

Allow it only if you run something in Moo that needs it, and you trust it.

Whatever Moo holds, **every program you run in Moo** gets too, including
ones you start later. That is true of Accessibility, Screen Recording, Full
Disk Access, Files and Folders and Automation alike, and of every terminal,
not only Moo. "Trust it" therefore covers more than the tool you typed: a
package's install script, a build step, or an AI agent acting on text it
read from a web page or a file all run with the same access. Full Disk
Access is the one to be most careful with: it opens Mail, Messages and
browser data to all of them.

If you no longer run anything that needs it, remove it. Moo keeps working.

## Checking and removing permissions

1. Open **System Settings**.
2. Find the permission:
   - Accessibility: **System & App Protection Override** on macOS 27, or
     **Privacy & Security → Accessibility** on earlier versions.
   - Screen Recording, Full Disk Access, Files and Folders, Automation:
     **Privacy & Security**.
   - Notifications: **Notifications → Moo**.
3. Select **Moo**, then click **Remove Access**, or select it and click
   **−**.

Prefer removing Moo's entry to turning its switch off. After a removal,
macOS normally asks again the next time a program needs the permission; a
switched-off entry can stay silently denied, with no prompt, and the
program simply fails.

Settings → General → *macOS Permissions* in Moo links back to this page.
