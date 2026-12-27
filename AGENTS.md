# Instructions for AI assistants

You are probably here because someone asked you to install LocaWay on their iPhone, or to help when they are stuck. Most of them are not technical. **Reply in their language**, give one step at a time, and wait for the result before the next one. If you are changing the code instead, read [docs/phat-trien.md](docs/phat-trien.md).

LocaWay changes the location an iPhone reports. **LocaWay Lite** works with a free Apple ID and needs a VPN profile in the free WireGuard app. **LocaWay (full)** has its own VPN and needs a paid Apple Developer account. When in doubt, use Lite.

## Ask first

1. Which iOS version? (Settings > General > About). Below 17.4 is not supported.
2. Windows or Mac?
3. On a Mac: is Xcode installed?

## Pick the route

| Situation | Route |
|---|---|
| Mac with Xcode, and you can run commands on it | A |
| Mac with Xcode, and you can only chat | A, but the person double-clicks `cai-dat.command` |
| Windows, or a Mac without Xcode | B |

You cannot build the app on Windows or Linux. Don't try.

## Route A: Mac with Xcode

Run these from the repository root. The output is Vietnamese; the meaning is below.

```bash
./cai-dat.command --check                       # read-only: Xcode, iPhone, accounts
./cai-dat.command --team TEAMID --kind lite     # build, install and pair, no questions
./cai-dat.command --saved --kind lite           # same, with the account used last time
```

- `--check` prints `Xcode: sẵn sàng` (ready), the connected iPhone, and the Apple accounts signed in to Xcode, each with a 10-character team ID and `miễn phí` (free) or `trả phí` (paid). Exit code 0 means everything is ready.
- If there are several accounts, **ask the person which one to use**. Free accounts only work with `--kind lite`.
- The install takes several minutes the first time, so allow at least 15 minutes. It downloads a library and XcodeGen from GitHub and verifies their hashes.
- Success: exit code 0 and a line starting with `XONG`. Failure: non-zero and a line starting with `CHƯA ĐƯỢC` (not done) with the reason. Details: `build/cai-dat.log`.
- macOS may show a password dialog for the signing key. The person types their Mac password there and chooses **Always Allow**.
- This route also pairs the iPhone, so skip pairing. Continue with "On the iPhone".

## Route B: ready-made files

1. From **Releases**, download `LocaWay-Windows.zip` or `LocaWay-Mac.zip` and extract it. The files inside are numbered in the order they are used.
2. The person installs [Sideloadly](https://sideloadly.io) on the computer (and iTunes from Apple on Windows), connects the iPhone, drags in `1-LocaWay-Lite.ipa`, signs in and clicks **Start**.
3. On iOS 17.4 to 26, open `2-LocaWay-Setup.exe` or `2-LocaWay Setup` with the cable connected and the iPhone unlocked, and wait until it says pairing is done. On iOS 27 or later skip this and pair inside the app.

## On the iPhone

Only the person can do these. Give them one at a time.

1. "Untrusted Developer" is expected. Settings > General > VPN & Device Management > the Apple ID > **Trust**.
2. Settings > Privacy & Security > **Developer Mode** > on, restart, confirm.
3. Open the app and tap the button that allows all permissions.
4. Lite only: install WireGuard from the App Store, tap **Add to WireGuard** in LocaWay Lite, choose WireGuard, **Allow**, then turn on the LocaWay switch in WireGuard. Return to LocaWay Lite; after about 10 seconds the VPN item turns green.
5. iOS 27 or later, not yet paired: open the pairing page in the app and leave it waiting; Settings > Privacy & Security > Developer Mode > tap the item with LocaWay's name; if asked for a 6-digit code, enter `000000`.
6. Connect to Wi-Fi, pick a place, tap **Change Location**, and check in Apple's Maps app.

## When something fails

| What they see | What to do |
|---|---|
| No iPhone found | Unlock it, choose Trust, try another cable (some only charge) |
| No account found | Xcode > Settings > Accounts > + |
| Developer Mode is not in Settings | Connect the unlocked iPhone by cable and open LocaWay Setup (or Xcode), then close and reopen Settings |
| More than 3 apps | A free Apple ID allows 3 sideloaded apps per iPhone; remove one that is not LocaWay |
| WireGuard: "name already exists" | Delete the old LocaWay entry in WireGuard, add it again from the app |
| WireGuard is not in the share sheet | Save to Files, then in WireGuard: + > Create from file or archive > `LocaWay.conf` |
| VPN never turns green | Turn off other VPNs; ordinary IP-changing VPNs do not work; toggle LocaWay in WireGuard |
| Asks to pair again | Usually the iPhone passcode changed. Run LocaWay Setup or route A again |
| App stopped opening after 7 days | Normal with a free Apple ID. Reinstall the same way with the same Apple ID |
| Stuck waiting to connect | Lite needs Wi-Fi when connecting. Toggle Wi-Fi, then restart the iPhone |

More detail: [docs/GUIDE.en.md](docs/GUIDE.en.md), [docs/HUONG-DAN.md](docs/HUONG-DAN.md).

## Rules

- **Never ask for, accept or type** an Apple ID password, a verification code, an iPhone passcode or a Mac password. The person enters them on their own device.
- **Never read, print, upload or commit** pairing files (`pairing.plist`, `*.mobiledevicepairing`) or the private key in `LocaWay.conf`. A pairing file controls the iPhone.
- **Don't delete an installed LocaWay app** to fix a problem. That loses its pairing and saved places. Install over it with the same Apple ID.
- If the computer says a file is from an unidentified developer, explain how to open it, and let the person decide. If it says the file **contains malware**, stop: delete it and download again from this repository's Releases only. Never turn off Gatekeeper, Windows Defender or other protection.
- Don't suggest unofficial signing services, shared certificates or jailbreaking.
- Say what is untested: Lite has been confirmed on iOS 26.1 with a Mac. iOS 27 and Windows have not been confirmed.
- Tell the person that navigation, Find My and emergency calls may use the changed location, and to tap **Restore** when finished. Don't help use LocaWay to deceive or harm someone.
