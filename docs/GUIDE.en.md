# LocaWay, step by step

Prefer an AI to guide you? See [Let an AI help you install it](../README.en.md#let-an-ai-help-you-install-it).

For people who have never installed an app on an iPhone from a computer. The first time takes about 15 to 30 minutes; after that, everyday use is a few taps.

This page covers **LocaWay Lite**, the version that works with a free Apple ID.

## What you need

- An iPhone on **iOS 17.4 or later**. Check in **Settings > General > About**.
- A Windows PC or a Mac, and a cable. Some cables only charge; if the computer doesn't see the iPhone, try another one.
- A **free Apple ID**. A secondary one is better than your main account.
- Wi-Fi.

## Pick your path

| Your iPhone | Do these parts |
|---|---|
| iOS 27 or later | **1, 2, 3A, 4, 5** |
| iOS 17.4 to 26 | **1, 2, 3B, 4, 5** |
| Any version, if you have a Mac with Xcode | [The Xcode way](#if-you-have-a-mac-with-xcode) instead of parts 1 and 3, then parts 2, 4, 5 |

> So far LocaWay Lite has been tested on iOS 26.1 with a Mac. Nobody has confirmed it on **iOS 27** or with **Windows** yet. Whether it works or you get stuck, please tell us in **Issues**.

---

## Part 1. Install the app from a computer

1. On the **computer**, open the [latest release](../../../releases/latest) and download **one file**: `LocaWay-Windows.zip` for Windows or `LocaWay-Mac.zip` for Mac.
2. Unzip it. The files inside are numbered in the order you use them.
3. Download and install [Sideloadly](https://sideloadly.io) on the **computer**, not on the iPhone. On Windows, also install iTunes from Apple's website.
4. Connect and unlock the iPhone. If it asks **Trust This Computer?**, choose **Trust** and enter your passcode.
5. Open Sideloadly and drag `1-LocaWay-Lite.ipa` into its window.
6. Enter your free Apple ID and click **Start**. Apple may send a verification code to your devices; type it into Sideloadly.

**Done when:** Sideloadly says **Done** and **LocaWay Lite** appears on the iPhone.

Computer won't open Sideloadly or LocaWay Setup? See [Your computer blocks the file](../README.en.md#your-computer-blocks-the-file).

## Part 2. Let the app run on the iPhone

**Trust the account**

1. Tap LocaWay Lite. The Untrusted Developer message is normal. Tap **Cancel**.
2. Open **Settings > General > VPN & Device Management**.
3. Tap the Apple ID you just used, tap **Trust**, then **Trust** again. This needs an internet connection.

**Turn on Developer Mode**

4. Open **Settings > Privacy & Security**, scroll to the bottom and tap **Developer Mode**.
5. Turn it on and choose **Restart**.
6. Unlock the iPhone. When asked, choose **Turn On** and enter your passcode.

**Developer Mode** isn't listed: connect the iPhone to the computer, unlock it, and open file number 2, **LocaWay Setup**. Wait a few seconds, close the Settings app completely and open it again; the item will appear.

**Open the app and give permissions**

7. Open LocaWay Lite, tap **Allow All**, and choose **Allow** for each question, including **Local Network** if it appears.

**Done when:** the app moves on to **Turn On a VPN Back to This iPhone**. You can do part 4 before part 3; the app guides you in the right order.

## Part 3. Pair

Pairing makes the iPhone accept location changes from LocaWay. You do it once, unless you change the iPhone passcode or delete the app.

### 3A. iOS 27 or later: on the iPhone, no cable

1. Connect to Wi-Fi.
2. In LocaWay Lite, go to the page **Pair Right on the iPhone**. The app starts waiting by itself; if not, tap **Start Pairing**.
3. Switch to **Settings > Privacy & Security > Developer Mode**, scroll down and tap the item with **LocaWay**'s name.
4. Enter your passcode if asked. If asked for a 6-digit pairing code, enter `000000`.
5. Return to LocaWay Lite.

**Done when:** the app says **Paired**.

LocaWay isn't listed: open LocaWay Lite's page in **Settings**, turn on **Local Network**, return to the app for a few seconds and look again.

### 3B. iOS 17.4 to 26: over the cable with LocaWay Setup

1. Connect and unlock the iPhone.
2. In the unzipped folder, open file number 2: **`2-LocaWay-Setup.exe`** on Windows or **`2-LocaWay Setup`** on a Mac.
3. Wait. LocaWay Setup pairs and opens the app on the iPhone. If it tells you to open LocaWay, open the app yourself.

**Done when:** LocaWay Setup says pairing is done. You can unplug the cable.

## Part 4. Turn on the VPN with WireGuard

LocaWay Lite needs a VPN so the iPhone can talk to itself. No data leaves the phone. **There is nothing to type.**

<img src="anh/vpn-en.png" width="260" alt="The VPN page in LocaWay Lite">

1. Install **WireGuard** from the [App Store](https://apps.apple.com/app/wireguard/id1441195209).
2. In LocaWay Lite, on the page above (or in **Status**, the section on adding the VPN to WireGuard), tap **Add to WireGuard**.
3. Choose **WireGuard** in the sheet.
4. When asked to add a VPN configuration, tap **Allow** and enter your passcode.
5. Open WireGuard and turn on the switch next to **LocaWay**.
6. Return to LocaWay Lite and wait about 10 seconds.

**Done when:** the app says **The VPN is on and working**, with a green check mark.

| Stuck | Fix |
|---|---|
| WireGuard isn't in the sheet | Choose **Save to Files**. Open WireGuard, tap **+**, choose **Create from file or archive**, pick `LocaWay.conf` |
| **name already exists** | Delete the old LocaWay entry in WireGuard, then add it again |
| No green check mark | Turn off other VPNs. Turn LocaWay off and on in WireGuard |

## Part 5. Change the location

1. Connect to Wi-Fi and turn on **LocaWay** in WireGuard.
2. Open LocaWay Lite and tap a place on the map, or search by name, coordinates or a map link.
3. Tap **Change Location**. The first time can take longer while the app prepares the iPhone.
4. Check in Apple's Maps app.
5. Tap **Restore** when you are done.

**Follow a route:** tap the route button next to the place name, choose a start, a destination and a speed, then start.

You can lock the screen or use other apps while the location is changed, but **don't swipe LocaWay away**: closing it returns the iPhone to its real location.

---

## After 7 days: renew

Apple limits apps installed with a free Apple ID to 7 days. After that the app won't open; this is not a bug.

1. **Don't delete the app.**
2. Connect the iPhone, open Sideloadly, drag in `LocaWay-Lite.ipa`, use **the same Apple ID as before**, and click **Start**.

The app is installed over the old one, and you normally don't have to pair or add WireGuard again. Renewing before the expiry date saves trouble.

**Updating to a new version** works the same way; just download the new `LocaWay-Lite.ipa` from Releases.

## If you have a Mac with Xcode

1. In **Xcode > Settings > Accounts**, click **+** and sign in with your Apple ID.
2. On the repository's main page, choose **Code > Download ZIP** and unzip it.
3. Connect and unlock the iPhone. Turn on **Developer Mode** as in part 2, steps 4 to 6.
4. Double-click **`cai-dat.command`**. If you have several accounts, type the number of the one marked **miễn phí** (free).
5. If your Mac asks for a password to use the signing key, enter your Mac password and choose **Always Allow**.

**Done when:** the window shows **XONG** (done). It also pairs the iPhone on any iOS version, so skip part 3. After 7 days, double-click the file again.

## Uninstall

1. Open LocaWay Lite and tap **Restore**.
2. Delete LocaWay Lite.
3. In WireGuard, delete the **LocaWay** entry, or delete WireGuard if you don't use it.
4. Turn off **Developer Mode** if you don't need it for anything else.

## Still stuck

See the [troubleshooting table](../README.en.md#troubleshooting). To ask for help, open an **Issue** with:

- iPhone model and iOS version
- Windows or Mac
- Which part and step you are stuck on, and what the screen says
- The log, from **Status > Send Log** in the app

**Never send** your pairing file, your Apple ID password, or pictures showing your real location.
