# Rouse

An alarm for very heavy sleepers. Needs an iPhone on **iOS 26.1 or later**.

## What it does
- Uses Apple's AlarmKit, so it rings through Silent mode and Focus, and shows on a paired Apple Watch.
- Plays a 520 Hz square-wave pattern plus a rising melody.
- Books backup rings (default 6, 3 minutes apart). Pressing Stop only silences the current one.
- The backups are cancelled only after you solve 3 math problems in the app.

## What it cannot do
- Set your volume or vibration strength. iOS does not let apps do that.
- Stop you from turning off the phone, or deleting the app.

## Install
Download `Rouse.ipa` from **Releases** (sign in to GitHub first, this repo is private).

**Windows or Mac, with [Sideloadly](https://sideloadly.io)**
1. Plug in your iPhone and trust the computer.
2. Drag `Rouse.ipa` into Sideloadly, enter your Apple ID, press Start.
3. On the iPhone: Settings > Privacy & Security > Developer Mode > on.
4. If asked: Settings > General > VPN & Device Management > trust your Apple ID.

**A free Apple ID signature lasts 7 days.** After that the app will not open and you should not
count on its alarms. Re-install weekly, or use [SideStore](https://sidestore.io), which can
refresh it on the phone. A paid Apple developer account ($99/year) lasts a year.

## Apple Watch
No separate app. Wear the watch paired and charged; AlarmKit alarms show and tap on it.
In the Watch app choose Sounds & Haptics > Prominent.

## Test first
Press **Ring in about 2 minutes**, lock the phone, and check sound, vibration and the watch.
Keep your old alarm on as a backup until Rouse has worked for a few mornings.

## Why this sound
- Bruck & Thomas: a 520 Hz square wave wakes people far better than high-pitched beeps
  (smoke-alarm research): https://vuir.vu.edu.au/2059/
- McFarlane et al. 2020: melodic alarms were linked to less grogginess (self-reported):
  https://doi.org/10.1371/journal.pone.0215788
