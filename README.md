<h1 align="center">
  <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/hero.svg" alt="Turm. A terminal that keeps every command in its own block." width="900" />
</h1>

<p align="center">
  A terminal for macOS, with an iPhone and iPad app that can drive your Mac's shells.<br />
  Every command and its output in a block, with its exit code, duration, folder and git branch.
</p>

<p align="center">
  <a href="https://github.com/Seggys116/Turm/releases/latest"><img src="https://img.shields.io/github/v/release/Seggys116/Turm?style=flat-square&label=release&color=3f3f46&labelColor=18181b" alt="Latest release" /></a>
  <a href="https://github.com/Seggys116/Turm/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Seggys116/Turm/ci.yml?style=flat-square&label=ci&labelColor=18181b" alt="CI" /></a>
  <img src="https://img.shields.io/badge/macOS-26%2B%20%C2%B7%20Apple%20silicon-52525b?style=flat-square&labelColor=18181b" alt="macOS 26 or later on Apple silicon" />
  <img src="https://img.shields.io/badge/iOS%20%C2%B7%20iPadOS-18%2B-6b9d52?style=flat-square&labelColor=18181b" alt="iOS and iPadOS 18 or later" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-71717a?style=flat-square&labelColor=18181b" alt="MIT licence" /></a>
</p>

<p align="center">
  <a href="https://github.com/Seggys116/Turm/releases/latest"><b>Download for Mac</b></a>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="#on-the-mac">On the Mac</a>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="#on-iphone-and-ipad">On iPhone and iPad</a>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="#building">Building</a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/screenshots/mac-hero.png" alt="Turm on macOS with three tiled panes: finished test and git blocks, a build in progress and a Terraform plan" width="900" />
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/divider.svg" alt="" width="900" />
</p>

## On the Mac

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/screenshots/mac-blocks.png" alt="Two blocks in a Turm pane: swift test with its passing tests, and git log, each headed by its folder, branch, changes and duration." />
      <h3>Every command in a block</h3>
      <p>Each command keeps its output, exit code, duration, folder and git branch together, so a long session is easy to scroll back through.</p>
    </td>
    <td width="50%" valign="top">
      <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/screenshots/mac-project-bar.png" alt="An npm build running in a Turm pane, with folder, branch and changes chips and the project bar offering Install, Build and Test." />
      <h3>A bar for the project you are in</h3>
      <p>Turm looks at the folder and puts its build, run and test commands under the shell. Cargo, SwiftPM, Xcode, Node, Python, Go, CMake, Gradle and several others are recognised, and a <a href="docs/turm-json.md"><code>Turm.json</code></a> file adds your own.</p>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="33%" valign="top">
      <b>Tiling panes</b><br />
      Each pane has its own command history, so up-arrow recalls what you ran there.
    </td>
    <td width="33%" valign="top">
      <b>Shortcuts as you type</b><br />
      <code>@folder</code>, <code>!command</code> and <code>#file</code> expand as you type, with a grey suggestion from your history and Tab completion.
    </td>
    <td width="33%" valign="top">
      <b>SSH that keeps the blocks</b><br />
      Saved hosts and a <code>&gt;host</code> quick connect. Blocks, completion and the project bar keep working on the remote machine.
    </td>
  </tr>
  <tr>
    <td width="33%" valign="top">
      <b>Command palette</b><br />
      A Spotlight-style palette for running commands and jumping between shells.
    </td>
    <td width="33%" valign="top">
      <b>Kitty graphics</b><br />
      Tools that draw images in the terminal show them inline.
    </td>
    <td width="33%" valign="top">
      <b>Open in Turm</b><br />
      "Open in Turm" in Finder. One Mac can also pair with another and drive its shells from the Remote Macs window.
    </td>
  </tr>
</table>

<p align="center">
  <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/divider.svg" alt="" width="900" />
</p>

## On iPhone and iPad

The app connects to Turm on your Mac to list its shells and type into them, over the local network or Tailscale, and opens SSH sessions of its own. It runs on iPhone, iPad and the iPhone Duo, with Liquid Glass chrome on iOS and iPadOS 26.

<p align="center">
  <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/screenshots/ios.png" alt="Turm on three devices: an iPhone Duo half open with the sessions on one side of the fold and a failed build on the other, an iPad with the sidebar beside a Mac shell, and an iPhone in an SSH session." width="900" />
</p>

<table>
  <tr>
    <td width="50%" valign="top" align="center">
      <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/screenshots/ios-composer.gif" alt="Typing in the iPhone app: Tab after cd Tu fills in Turm and lists the matching folders from the Mac, TurmiOS is picked and the cd runs, then Build on the project bar runs swift build there." width="300" />
      <h3 align="left">The Mac's input aids, on the phone</h3>
      <p align="left">A grey suggestion from the session's history, taken with Tab or a tap, and your <code>@</code>, <code>!</code> and <code>#</code> shortcuts as you start typing one. With nothing to suggest, Tab asks the Mac to complete the word, and the project bar's Build, Test and Run sit above the composer. The key bar above the keyboard has Esc, Tab, Ctrl, Alt and the arrows.</p>
    </td>
    <td width="50%" valign="top" align="center">
      <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/screenshots/ios-duo.gif" alt="An iPhone Duo running a build from the project bar: open flat with the sessions beside the shell and the clock in a tall island, half folded like a book, then stood in tabletop with the output above the fold and the composer, recent commands and shortcuts below." width="440" />
      <h3 align="left">Made for the Duo</h3>
      <p align="left">Sessions on one side of the fold and the shell on the other, with the output running the full width around the clock. Stand it in tabletop and the output takes the top screen like a laptop's, with the composer, recent commands and shortcuts below the fold. Folded shut, the session's buttons sit in the strip under the clock.</p>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="33%" valign="top">
      <b>Your Mac's blocks</b><br />
      The same blocks, chips and branch switching as the Mac, with Run Again, copy and a shortcut from any block.
    </td>
    <td width="33%" valign="top">
      <b>Git changes</b><br />
      Tap a block's changes to read the staged and unstaged diff of a Mac shell.
    </td>
    <td width="33%" valign="top">
      <b>Find in a session</b><br />
      Search every command and its output, and step through the matches.
    </td>
  </tr>
  <tr>
    <td width="33%" valign="top">
      <b>SSH on its own</b><br />
      Connect to servers without the Mac, with Turm blocks where the host allows them and a full terminal where it does not.
    </td>
    <td width="33%" valign="top">
      <b>A sidebar that docks</b><br />
      On iPad and the open Duo the sessions sit beside the shell. On a phone they are one tap back.
    </td>
    <td width="33%" valign="top">
      <b>iCloud sync</b><br />
      Hosts, shortcuts and keys can follow you between devices through your own iCloud.
    </td>
  </tr>
</table>

<p align="center">
  <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/divider.svg" alt="" width="900" />
</p>

## Install

Download the disk image from the [latest release](https://github.com/Seggys116/Turm/releases/latest). It needs macOS 26 on Apple silicon, and updates itself after that.

The iOS app is coming to the App Store, and that release is in progress. This README will be updated with the link once it is released. Until then both apps can be built and installed locally from source, see [Building](#building).

## Building

<table>
  <tr>
    <th align="left">App</th>
    <th align="left">Scheme</th>
    <th align="left">Runs on</th>
  </tr>
  <tr>
    <td>Turm for Mac</td>
    <td><code>Turm</code></td>
    <td>macOS 26 or later, Apple silicon</td>
  </tr>
  <tr>
    <td>Turm for iPhone and iPad</td>
    <td><code>TurmiOS</code></td>
    <td>iOS and iPadOS 18 or later</td>
  </tr>
</table>

Requires macOS, Xcode and Node.js.

```
git clone https://github.com/Seggys116/Turm.git
cd Turm
npm ci --prefix Icons
open Turm.xcodeproj
```

The build fails until `npm ci --prefix Icons` has been run. It installs the pinned [Simple Icons](https://simpleicons.org) and [Lobe Icons](https://github.com/lobehub/lobe-icons) packages that the sidebar and project bar use for program and ecosystem logos, and generates `Icons/inputs.xcfilelist`, which lists the files the build phase may read. `Icons/manifest.json` lists the glyphs that are copied into the app at build time, and the build refuses any icon whose licence does not allow redistribution. Run `npm ci --prefix Icons` again after editing `Icons/manifest.json`.

Then pick a scheme and press Build. Xcode will ask you to trust the SwiftTerm package plugin.

## Documentation

Project actions, the `Turm.json` project file, SSH, Remote Access, iCloud sync and the iOS app are documented in [docs](docs/README.md).

Bug reports and pull requests are welcome, see [CONTRIBUTING.md](CONTRIBUTING.md). Please report security problems privately as described in [SECURITY.md](SECURITY.md).

<p align="center">
  <img src="https://raw.githubusercontent.com/Seggys116/Turm/main/.github/assets/divider.svg" alt="" width="900" />
</p>

<p align="center">
  Released under the <a href="LICENSE">MIT License</a>.
</p>

<p align="center">
  <a href="https://www.buymeacoffee.com/seggy116"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-violet.png" alt="Buy me a coffee" height="50" /></a>
</p>
