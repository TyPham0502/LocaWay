<img src="App/Assets.xcassets/Logo.imageset/logo.png" width="96" alt="">

# LocaWay

An iPhone app that changes the location of the whole device: pick a place on the map, tap **Change Location**, and tap **Restore** when you are done. It can also move along a route. Free, open source, no ads, no data collection.

[Tiếng Việt](README.md)

### 👉 [Step-by-step guide for beginners](docs/GUIDE.en.md)

> **Download LocaWay only from this repository's Releases.** The pairing file is a key that controls your iPhone. Never send it to anyone, including people who claim to be LocaWay support.

## Quick start

For people with a free Apple ID. The first time takes about 15 to 30 minutes.

1. **Download** `LocaWay-Windows.zip` or `LocaWay-Mac.zip` from [Releases](../../releases/latest) and unzip it.
2. **Install the app:** connect the iPhone to the computer and use Sideloadly to install `1-LocaWay-Lite.ipa`.
3. **Let it run:** on the iPhone, **Trust** your Apple ID and turn on **Developer Mode**.
4. **Pair:** on iOS 17.4 to 26, open LocaWay Setup on the computer; on iOS 27 or later, pair on the iPhone itself.
5. **Turn on the VPN:** in the app, tap **Add to WireGuard**, then turn on **LocaWay** in the WireGuard app.
6. **Use it:** pick a place on the map and tap **Change Location**. Tap **Restore** when you are done.

Every step explained: [guide for beginners](docs/GUIDE.en.md).

**Four things to remember**

- The app expires after **7 days**; this is normal. Install it again over the old one with the same Apple ID, and **don't delete the app**.
- **Don't swipe LocaWay away** while the location is changed, or the iPhone returns to its real location.
- Tap **Restore** when you are done, because navigation, Find My and emergency calls may use the wrong location.
- Never send anyone your Apple ID password, pairing file or `LocaWay.conf`.

## Download

You only need **one file**, from the [latest release](../../releases/latest):

| Your computer | Download |
|---|---|
| Windows | **`LocaWay-Windows.zip`** |
| Mac | **`LocaWay-Mac.zip`** |

Unzip it and use the files in number order: read `0-READ-ME-FIRST.txt`, install `1-LocaWay-Lite.ipa`, then open `2-LocaWay-Setup`.

The other files in Releases: `LocaWay-Lite.ipa` is for renewing or updating the app only, and `LocaWay-Full.ipa` is for paid Apple Developer accounts.

## Let an AI help you install it

Send this to ChatGPT, Claude, Gemini or your usual assistant, together with **the link to this GitHub page**:

```text
Read AGENTS.md in this GitHub repository, then help me install LocaWay Lite on my iPhone.
I'm not technical: first ask for my iOS version and computer type, then give me one step at a time
and wait for my result before the next step.
```

If the assistant can't open links, send it the file [AGENTS.md](AGENTS.md). Assistants that can run commands on your Mac (such as Claude Code, Codex or Cursor) can install it with `cai-dat.command`. **Never give an AI your Apple ID password, iPhone passcode or pairing file.**

## Which version

| | LocaWay | LocaWay Lite |
|---|---|---|
| Account | Paid Apple Developer account, USD 99 a year | Any free Apple ID |
| Works for | About 1 year, then reinstall | **7 days, then reinstall** |
| VPN | Built in | Turned on in the free WireGuard app, or another VPN that loops back |
| On 4G/5G only | Works; if it didn't connect earlier on Wi-Fi, turn on Airplane Mode for a few seconds | Needs Wi-Fi when connecting |
| Tested on real devices | iOS 26.1 and 27.3 | iOS 26.1 |

You need an iPhone on iOS 17.4 or later, a computer, and a cable that carries data.

## Differences by iOS version

Installing the app is the same on every version. Only **pairing** differs:

| | iOS 17.4 to 26 | iOS 27 or later |
|---|---|---|
| Installing | Computer and cable | Computer and cable |
| Pairing | Over the cable: `cai-dat.command` or LocaWay Setup does it | On the iPhone itself, no cable; or over the cable as on the left |
| LocaWay tested on | iOS 26.1 | iOS 27.3 |
| LocaWay Lite tested on | iOS 26.1 | **Not tested** |

**Pairing on the iPhone (iOS 27 or later):** connect to Wi-Fi, open LocaWay at the pairing page and leave it waiting. Open **Settings > Privacy & Security > Developer Mode**, scroll down, tap the item with LocaWay's name, then return to the app. If asked for a 6-digit code, enter `000000`.

## Prepare the iPhone

Do this once, whichever way you install:

1. Connect the iPhone to the computer, unlock it, and choose **Trust** if asked.
2. Open **Settings > Privacy & Security > Developer Mode**, turn it on and restart. If the item is missing, open LocaWay Setup (or Xcode) while the cable is connected and it will appear.

## Option 1: install from a Mac (no typing commands)

Tested with both a free Apple ID and a paid account.

1. Install **Xcode** from the App Store and open it once. In **Xcode > Settings > Accounts**, click **+** and sign in with your Apple ID.
2. On this page choose **Code > Download ZIP** and unzip it.
3. Connect and unlock the iPhone, then double-click **`cai-dat.command`**. If macOS blocks it, see [below](#your-computer-blocks-the-file).
4. If you have several accounts, type the **number** of the one to use. Free Apple IDs are marked "miễn phí" and get Lite automatically; paid ones are marked "trả phí" and let you choose `1` (full) or `2` (Lite).
5. If your Mac asks for a password to use the signing key, enter your **Mac password** and choose **Always Allow**.
6. Wait for **XONG** (done). The first time can take several minutes.
7. Continue with [First launch](#first-launch).

After 7 days, connect the cable, double-click the file again and choose the same account.

## Option 2: install a ready-made file on Windows or Mac

> Tested on a Mac with a free Apple ID. **Not tested on Windows yet**; if it works for you, or you get stuck, please tell us in Issues.

You need [Sideloadly](https://sideloadly.io), third-party software that signs and installs apps with your Apple ID. **Install Sideloadly on the computer, not on the iPhone.** It asks for your Apple ID and password, so use a secondary Apple ID.

1. Download `LocaWay-Windows.zip` or `LocaWay-Mac.zip` from [Releases](../../releases/latest) and unzip it.
2. Install Sideloadly from its own website. On Windows you also need iTunes from Apple's website.
3. Connect the iPhone, drag `1-LocaWay-Lite.ipa` into Sideloadly, enter your Apple ID and click **Start**. With a paid account you can use `LocaWay-Full.ipa` instead, but **installing that file with Sideloadly has not been tested**.
4. With the cable still connected and the iPhone unlocked, open file number 2, **LocaWay Setup**, and wait until it says pairing is done. On iOS 27 or later you can skip this and pair inside the app.
5. Continue with [First launch](#first-launch).

## First launch

1. An **Untrusted Developer** message is normal. Tap **Cancel**, open **Settings > General > VPN & Device Management**, choose the Apple ID you installed with, and tap **Trust** twice. This needs an internet connection.
2. Open the app, tap **Allow All** and accept each permission.
3. For Lite, add the VPN as described in [VPN for Lite](#vpn-for-lite).
4. Pick a place on the map, tap **Change Location**, then check in the Maps app.

## Your computer blocks the file

LocaWay's files are not signed by a registered publisher, so your computer warns you the first time.

| Message | What to do |
|---|---|
| Mac: "cannot be verified" or "unidentified developer" | Click **Done**, **not Move to Trash**. Open **System Settings > Privacy & Security**, scroll down and click **Open Anyway** |
| Windows: "Windows protected your PC" | Click **More info > Run anyway** |
| Any computer: "contains malware" or "will damage your computer" | **Don't open it.** Delete the file and download it again from this page; if it happens again, report it in Issues |

Only do this for files from this repository. Use `SHA256.txt` in Releases to check that your download is intact.

## VPN for Lite

LocaWay Lite needs a VPN that returns packets sent to `10.7.0.1` back to the iPhone itself. **It doesn't have to be WireGuard**, but that is the easiest way because the app creates the configuration for you.

| VPN | Works? |
|---|---|
| WireGuard, added with the button in the app | Yes, recommended |
| Another VPN that loops packets back | Yes, if the app says **"The VPN is on and working"** |
| IP-changing, ad-blocking or company VPN | No. Turn it off, because iPhone uses only one VPN at a time |

**Add it to WireGuard once, with nothing to type:**

1. Install [WireGuard](https://apps.apple.com/app/wireguard/id1441195209) from the App Store.
2. In LocaWay Lite, open **Status**, open the section on adding the VPN to WireGuard, tap **Add to WireGuard**, choose **WireGuard** in the share sheet, then tap **Allow** and enter your passcode.
3. Open WireGuard and turn on the **LocaWay** switch. Go back to LocaWay Lite and wait about 10 seconds until the VPN item turns green.

If WireGuard isn't in the share sheet, choose **Save to Files**. Then open WireGuard, tap **+**, choose **Create from file or archive**, and pick `LocaWay.conf`.

## Everyday use

1. Connect to Wi-Fi. For Lite, turn on **LocaWay** in the WireGuard app, or the VPN that worked for you.
2. Tap a place on the map, or search by name, coordinates, or a Google Maps or Apple Maps link.
3. Tap **Change Location**. Tap **Restore** when you are done.

Don't swipe the app away while the location is changed, or the iPhone returns to its real location.

## Troubleshooting

| Problem | Fix |
|---|---|
| The app won't open after 7 days | Reinstall the same way with the same Apple ID. **Don't delete the app**, so your data and pairing stay |
| "Untrusted Developer" | See [First launch](#first-launch) |
| VPN isn't running (Lite) | Open WireGuard and turn on LocaWay. Turn off other VPNs, because iPhone uses only one at a time |
| Two identical LocaWay Lite apps | They were installed with two accounts or in two ways. Each needs its own WireGuard entry. Keep the newer one and delete the other |
| Using both LocaWay and LocaWay Lite | Don't change the location with both at once, because they compete for the VPN |
| LocaWay is missing in WireGuard | In the app's status screen, open the section on adding the VPN to WireGuard |
| WireGuard says "name already exists" | Usually after reinstalling the app. Delete the old LocaWay entry in WireGuard, then add it again from the app |
| Asked to pair again | Usually after changing the iPhone passcode. Open LocaWay Setup and pair again |
| Stuck waiting to connect | Turn Wi-Fi off and on. If that fails, restart the iPhone |
| The app can't be installed | A free Apple ID allows only 3 sideloaded apps per iPhone |

Still stuck? Share the log from the app's status screen, read it through, and attach it to an **Issue**. The log has no locations or pairing keys.

## Before you use it

- Any new iOS version can break the app. Let others test before you update.
- LocaWay Lite is new and has been tested on one iPhone running iOS 26.1. Other versions may not work; reports either way are welcome in Issues.
- Other apps may detect the changed location, and your IP address stays the same. Many services forbid this and may ban your account.
- While the location is changed, navigation, Find My and emergency calls may use the wrong location. Restore it when you no longer need it.
- If the iPhone lacks Apple's developer service image, the app downloads it from a third-party GitHub repository and checks its hash. That repository is not run by Apple.
- Don't use LocaWay to deceive or harm anyone. LocaWay is not affiliated with Apple.

## License

[GPL-3.0](LICENSE), provided as is, without warranty. Bundled libraries: [THIRD-PARTY.md](THIRD-PARTY.md). Developer notes are in Vietnamese: [docs/phat-trien.md](docs/phat-trien.md).
