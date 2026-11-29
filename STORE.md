# Microsoft Store

The Windows app is also published in the Microsoft Store. The Store signs the package, so people get no "Windows protected your PC" warning, and it installs and updates the app for them. Registering as an individual developer is free.

## How the Store copy differs

It's the same app, built as an MSIX package by `tools\store\package-store.ps1`. When it runs from the Store package (`StorePackage.IsPackaged`):
- **Updates:** no GitHub update prompt or Check for updates button; the Deck Library says "Updates come from the Microsoft Store."
- **Drivers:** Get the driver for me doesn't download installers from the app's driver list (Store apps may not install other programs by themselves). The person downloads the driver on the maker's page, as for any printer not on the list; the app still checks the signature and runs it only when they click Run it.
- **Saved decks** go to the same `%APPDATA%\ProxyPrintGenerator` folder as the GitHub version, not to a private copy Windows would delete on uninstall (the manifest turns that off with `FileSystemWriteVirtualization`, which needs the `unvirtualizedResources` capability). Uninstalling keeps the decks, and both versions share them.
- **Everything else is unchanged**, including Set it up for me (it uses the `allowElevation` capability).

## One-time setup

1. **Register.** Go to [storedeveloper.microsoft.com](https://storedeveloper.microsoft.com), choose **Individual**, and sign in with a Microsoft account. Identity check: a government ID and a selfie. Approval can take a few days.
2. **Reserve the name.** In [Partner Center](https://partner.microsoft.com/dashboard/apps-and-games/overview): **Apps and games → New product → MSIX or PWA app**, name **ProxyPrintGenerator**.
3. **Copy the identity.** In the new app: **Product management → Product identity**. Copy these three values into `tools\store\store.json`, then commit and push:
   - `Package/Identity/Name` → `Name`
   - `Package/Identity/Publisher` → `Publisher` (starts with `CN=`)
   - `Package/Properties/PublisherDisplayName` → `PublisherDisplayName`

## Each release

1. Set the version and build the GitHub zip as usual (CLAUDE.md, Versions and releases).
2. Build the Store package:
   ```
   powershell -ExecutionPolicy Bypass -File tools\store\package-store.ps1
   ```
   It makes `..\release\ProxyPrintGenerator-<version>.msix`. Each Store upload needs a higher version than the last.
3. Partner Center → the app → **Start update** (first time: **Start your submission**) → **Packages**: upload the .msix, then **Submit to the Store**. Certification usually takes 1 to 3 business days.

## The first submission's pages

- **Pricing and availability:** Free. Markets: all.
- **Properties:** category **Productivity** (or **Utilities & tools**). Privacy policy URL: `https://github.com/kommermail/ProxyPrintGenerator/blob/main/PRIVACY.md`. Website: the GitHub page.
- **Age ratings:** fill in the questionnaire honestly (no violence of its own, no user chat, no purchases). Card art is shown as-is from Scryfall.
- **Store listing:**
  - Description: start from the README's first two paragraphs, and say **no account needed: your decks save on your computer**. Say **playtest** proxies for **personal use**, and include the Fan Content line from the README's Legal section. Don't put "Magic: The Gathering" in the app's name or use Wizards' logos.
  - Screenshots: at least one, ideally 4 to 6, PNG, at least 1366×768. Real app windows: the library, a deck, the print sheet, a before/after vibrance print.
  - Logo: the app icon (`Assets\Images\icon-256.png` works; 300×300 or larger is better).
- **Submission options → Notes for certification**, for the restricted capabilities (copy this):
  > runFullTrust: this is a WPF desktop app.
  > allowElevation: the optional "Set it up for me" button re-adds the user's printer with its manufacturer's driver, which Windows only allows as administrator. It runs the app's own exe with the standard administrator prompt (UAC), only after the user clicks and confirms, and only for printers Windows itself discovered. Nothing runs elevated otherwise.
  > unvirtualizedResources: the app saves the user's decks in %APPDATA%\ProxyPrintGenerator. The same app is also distributed outside the Store, and turning off write virtualization keeps one deck library for both, and keeps the user's decks if they uninstall. It writes only to its own ProxyPrintGenerator folders.
  > Internet: card data and images from Scryfall (api.scryfall.com, cards.scryfall.io). No accounts, no personal data.

## Trying the package on this PC first

```
powershell -ExecutionPolicy Bypass -File tools\store\package-store.ps1 -TestSign
```
It signs the package with a test certificate and prints two commands: one to trust that certificate (once, in an administrator PowerShell) and one to install the package. Uninstall it from Settings → Apps before installing the Store version.

Things to check in the test install: decks save and reopen; a build saves to Documents\ProxyPrintGenerator; Print works; the Deck Library shows the Store update line; **Set it up for me** shows the administrator prompt and adds the printer.

## Risks

- **Rejection for intellectual property.** The Store reviews for IP, and an app that prints proxies of real cards may be questioned. The listing should make the playtest-only, fan-content nature clear. If it's rejected, the notes say why; the GitHub download is unaffected.
- **`unvirtualizedResources` may be refused.** If so, remove it and the `FileSystemWriteVirtualization` line from the manifest template. The Store copy then still reads existing decks, but saves into a private copy that Windows deletes on uninstall.
- **`allowElevation` may be refused.** If so, remove that line from `tools\store\AppxManifest.template.xml`. Set it up for me then fails in the Store copy with Windows' "didn't get permission" message, and people can add the printer in Windows Settings instead.
