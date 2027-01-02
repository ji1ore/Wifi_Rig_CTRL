⚠️⚠️ IMPORTANT SAFETY NOTICE (please read before connecting) ⚠️⚠️

■ Prevent accidental transmission — take these steps before connecting
  [Why it happens] When the Raspberry Pi is connected to the transceiver via USB,
    the serial control lines (RTS/DTR) toggle as the USB serial device is detected.
    If PTT is wired to RTS/DTR, this can key the transmitter and cause an
    unintended on-air transmission.
  [Countermeasures, most effective first]
    1. Use CAT-command PTT where possible (do NOT use RTS/DTR for PTT). Set
       Hamlib/rigctld ptt-type to a CAT method so line toggling cannot transmit.
    2. If you must use RTS/DTR, choose an interface whose PTT defaults to RX
       (pulled down / OFF) so a floating line never keys TX.
    3. Disable ModemManager. On Linux, ModemManager probes newly detected USB
       serial devices (your CAT cable) by opening the port, toggling RTS/DTR and
       potentially keying TX. On the Pi run:
         sudo systemctl mask ModemManager
       (or add a udev rule setting ENV{ID_MM_DEVICE_IGNORE}="1" for just the CAT device)
    4. Always enable the radio's TX time-out timer (TOT) as a last-resort safety
       net so transmission stops automatically even if PTT sticks ON.
    5. On first connection, connect a dummy load or antenna and test PTT behavior
       at reduced RF power before normal operation.
  See your radio's manual and the relevant page of this guide (Setup PDF).

■ Use a USB2 port for the radio
  Connect the radio's USB (CAT / audio / PTT) to a USB2 port (black) on the
  Raspberry Pi / PC. USB3 ports (blue) radiate strong 2.4 GHz interference (RFI)
  that can add noise to reception and destabilize 2.4 GHz Wi-Fi. If you must use
  USB3, use a well-shielded cable with a ferrite core and keep it away from the unit.

================================================================

① Introduction
M5CoreHamCAT is a system that uses a Raspberry Pi Zero 2W connected to a transceiver and an M5CoreS3SE.
The Raspberry Pi Zero 2W performs CAT control of the radio, and the M5CoreS3SE retrieves information and performs operations through it.

Technically, Hamlib running on the Raspberry Pi Zero 2W is wrapped with FastAPI, and the M5CoreS3SE accesses FastAPI to operate the radio and obtain radio information.

The system can display radio information and receive audio.

Version 1.10 added support for sending PTT signals.
After sending audio to the rig using a radio microphone, this device can toggle PTT ON/OFF.

Version 1.20 added support for APRS transmission  
(confirmed working only with IC‑705 at 1200 bps).

APRS transmission is mutually exclusive with audio reception, but for radios without APRS capability, you can use DireWolf on the Raspberry Pi to send APRS packets.
In APRS mode, the system switches from the current frequency to a separately configured APRS frequency (e.g., 144.66 MHz) and transmits APRS.

Note: The baud rate seems to depend on the transmitting radio, and APRS transmission did not work from the IC‑705 via USB.

2026/3/1
Since M5CoreHamCAT_Speaker can now output audio via Module Audio, it has been discontinued.

2026/7/22
Version 2.20 publishes source/firmware for M5Core2 / M5Core2 Tough / M5CoreS3SE, each in
its own folder (M5CoreHamCAT_Core2 / M5CoreHamCAT_Core2Tough / M5CoreHamCAT_CoreS3SE).

2026/7/25
This README has been refreshed to cover every device shipped in v2.20
(M5Core2 / M5Core2 Tough / M5CoreS3SE / Android / iOS). Added a short M5Burner-style
description for each M5 firmware, plus a new section (⑦) introducing WifiRigCTRL for iOS.

2027/1/2
v5.06 released — CW auto reply (HUNT) now calls right after a CQ or opening, misses fewer of them, does not call on top of another caller, and also tells stations apart by pitch. Long-press a CW send button to edit its text. SSTV transmissions that broke up and other SSTV issues are fixed. The Pi API is 5.06 (run Admin -> Update Pi after updating); the M5 firmware stays at 4.21. See ⑥ and ⑦ for details.

2027/1/1
v5.05 released (Android and iOS apps only) — CW auto reply (HUNT) no longer calls while the DX station is working someone else, shows whether a reply seems to be for you, and lets you correct it with two buttons. Crashes when leaving some screens are fixed. The Pi API stays at 5.04 and the M5 firmware at 4.21. See ⑥ and ⑦ for details.

2026/12/31
v5.04 released — the app's NR now controls the rig's own noise reduction (ON/OFF and level), also over direct CI-V. The former 1-5 NR processed on the Pi has been removed. CW auto reply: correct the other station's call yourself, closing "TU 73 EE", and an adjustable wait before replying. FT8 via the Pi: fixed transmitting on after the other station's 73. Android: received audio can be amplified up to 2x. iOS: the default CW width is now 500 Hz. The Pi API is updated to 5.04, so run Admin -> Update Pi after updating the app (Update Hamlib is not needed). M5 firmware stays at 4.21. See ⑥ and ⑦ for details.

2026/12/30
v5.03 released (Android and iOS apps only) — fixed a delay of about 5 seconds in the CW auto reply. SSTV uses less memory when you choose a large photo or open the list of received pictures. The Raspberry Pi and M5 parts stay at v5.02 with no changes.

2026/12/30
v5.021 released (Android only) — when you connect the F2A Keyer Link by USB, Wifi_Rig_CTRL is now offered as one of the apps to open. Link firmware Ver1.09 is supported too. The Raspberry Pi, iOS and M5 parts stay at v5.02 with no changes.

2026/12/29
v5.02 released — more ways to key CW. Straight to the rig's USB: via the Pi, key the rig with RTS or DTR on its USB port (confirmed on the FTX-1F). Direct CI-V: use a paddle without a Pi through a Wifi_Rig_CW Server in Wi-Fi mode. F2A Keyer Link: this USB key interface (not on sale yet) is supported. Icom rigs: the MOD Input can be switched automatically (off by default). CW auto reply: during the report exchange the app waits for the other station to hand over with BK or K. Main/Sub rigs (FTX-1, IC-7110 and others): a "DW ON/OFF" button switches dual receive. How to connect a key is explained in the in-app help and in "Wifi_Rig_CTRL_CW_Connection_Manual_EN.pdf" in the v5.02 folder. This version updates the Pi API to 5.02 (run Admin -> Update Pi after updating the app; Update Hamlib is not needed). M5 firmware stays at 4.21. v5.01 was not released. See ⑥⑦ for details.

2026/12/29
v5.00 released — Icom IC-7110 support and FT8 message history. IC-7110: works via the Pi and over direct CI-V. The VFO button selects MAIN / SUB and a long-press swaps them. The rig transmits on MAIN only, so transmitting from the app is blocked while SUB is selected. Via the Pi, run Update Pi and Update Hamlib once each after updating the app. Some functions have not been confirmed on a real rig yet. FT8: messages sent and received are kept on the device for 90 days and can be viewed by period; contacts missing from the log can be found and added, and auto QSOs are logged at RR73. CW: quicker return to receive after text sent via the Pi; long-press BK-IN to choose the recovery speed (Icom rigs); fixed text not being transmitted on the FTX-1. D-STAR: the repeater list can be imported from Icom Japan's page inside the app, and the shift direction (duplex) is now set correctly. Other: NR turns off automatically in FM, D-STAR, FT8 and RTTY, speech is no longer cut off when PTT is released, and sudden loud RX audio is limited. VPN: fixed audio and control stopping about every 2 minutes; if you already use the VPN, clear "Persistent keepalive" in the WireGuard app. This version updates the Pi API to 5.00 (run Admin -> Update Pi after updating the app; mfsk-core stays at 0.18.0). M5 firmware stays at 4.21. See ⑥⑦ for details.

2026/12/21
v4.25 released — CW auto reply and an FT8 fix. CW auto reply: AUTO RUN / AUTO HUNT on the CW transmit screen answer simple QSOs from the received decode. RUN calls CQ, sends a report to the station that answers and, after their confirmation, sends TU and logs the QSO. HUNT calls the station in the DX field (or, if it is empty, the station calling CQ) with "<my call> K" and closes with TU 73 after the report exchange. Uncertain callsigns are asked back with a partial call + ? or QRZ?; QSOs that needed asking back are logged as "check" and are not sent out automatically. Use it only while you are watching — it stops after 10 minutes without your input. CW: a DX button puts the other station's callsign before "UR 599", and long-pressing a cyan callsign in the decode puts it in the DX field. On Android, tapping the S-meter opens a CW skimmer that decodes several signals in the passband at once. Spots: spots whose comment says QRT get a red QRT mark and are dimmed. FT8: via the Pi, a transmission running over the period boundary made the Pi skip the other station's reply period, so the QSO could repeat the same message; it now keeps recording and decodes the reply, and a late-starting transmission is trimmed at the head so it ends within its period. In CI-V direct mode the next message is decided from the fast decoder during a QSO. F2A: fixed CW on FM (F2A) transmission sometimes not ending on Android. This version updates the Pi API to 4.25 (run Admin → Update Pi after updating the app; mfsk-core stays at 0.18.0). M5 firmware stays at 4.21. See ⑥⑦ for details.

2026/12/23
v4.50 released — CW auto reply improvements. CW auto reply: the stations calling after a CQ are also decoded by the band skimmer and listed strongest first so you can pick one (auto answers the strongest). Questions about your rig, power, antenna or weather and closing greetings are answered from your details on the TEXT screen (on the device only, no paid AI). The end of the other station's transmission is judged better so it no longer replies while they are still sending; final messages end with E E and the next CQ follows right after TU. Calls with a cut-off first letter and a caller right after the previous closing are handled. CW: fixed the DeepCW display sometimes showing the caller's callsign as your own call. iOS adds the CW skimmer. Android: fixed no RX audio when CW decode started over CI-V (Wi-Fi / Bluetooth) and occasional crashes when stopping / restarting CW decode. The Pi API stays at 4.25 (no Update Pi needed) and M5 firmware stays at 4.21. See ⑥⑦ for details.

2026/12/14
v4.24 released — Faster DeepCW commits and mfsk-core 0.18.0. CW: DeepCW now re-reads the audio over an 8-second window (was 12) every 0.5 s, so its copy settles about 1–2 s behind the DSP copy — about 1.5 s sooner than before. On 7 test streams (recordings and synthetic signals) the average copy accuracy went from 77.2% to 78.2%. On iOS the Core ML model was rebuilt for 8-second input, and DeepCW's copy starts about 8 s after decoding starts (was about 12 s). FT8: the mfsk-core web component the app uses in CI-V direct mode (by JL1NIE) moves to the 0.18.0 snapshot, and mfsk-core on the Raspberry Pi is updated to 0.18.0 too. The Pi version display (About) now shows the mfsk-core version that was actually built. This release updates the Pi API to 4.24 (Admin → Update Pi required after updating the app; rebuilding the FT8 decoder takes 15–30 minutes). M5 firmware stays at 4.21. See ⑥ and ⑦ for details.

2026/12/11
v4.23 released — Neural-assisted CW decoding. CW: the app now bundles the open DeepCW model (e04/deepcw-engine, MIT) and runs it entirely on the device. The upper line shows the DSP copy at once (underlined) and replaces it with DeepCW's re-read of the same audio over a 12-second window (about 1 s later on Android; from about 12 s after decoding starts on iOS). Low-confidence text is gray; words that match a spot/log candidate and are confirmed by the audio are cyan. DSP decoding is also improved, with fewer misreads of J, 1, R, etc. Main screen: shows the selected station (callsign, POTA/SOTA ref, name) with a clear button. Smart HAMLOG: success check, STATION_CALLSIGN, connection-test reasons, batch pacing and 429 retry wait (Retry-After, or 60 s). URL scheme: wifirigctrl://setfreq is now a public specification (URL_SCHEME.md) and Android accepts it too (from SP2ALERT 1.39 or a browser). The Pi API stays at 4.22 and the M5 firmware stays at 4.21 — no Pi update needed. See ⑥⑦ for details.

2026/12/03
v4.22 released — Fixes the app no longer being able to connect to the Pi. Pi: after repeated RTTY RX disconnects and reconnects, the Pi's audio fan-out thread could deadlock with itself (a generator's cleanup ran on the same thread during garbage collection and tried to take the same lock again), exhausting the 40-thread pool used by synchronous API calls, so later connections (/rigs etc.) timed out after 10 s. The lock is now re-entrant, queue work no longer runs while holding it, subscribe waits are capped at 3 s, RTTY RX has a 1 s timeout, and the thread pool limit is raised to 100. Apps: Android / iOS only update the expected Pi API version and the displayed version. M5 firmware is unchanged (4.21). This release updates the Pi API to 4.22 (Admin → Update Pi required). See ⑥ and ⑦ for details.

2026/12/02
v4.21 released — Better A/B and Main/Sub frequency display. Frequency display: the selected VFO (A/B/Main/Sub) is shown at the top-left of the large frequency, and the other VFO's frequency and mode in small text at the bottom-right (Android / iOS / M5; on Main/Sub rigs such as the FTX-1 only in dual display; CI-V direct on Android / iOS only). Macro pad: shortcuts can be turned on/off and limited to the main screen or used on all screens. Screens: consistent button colors (Android / M5); on Android "MHz" sits right after the digits and ACARS moved into the button grid. Pi messages: messages and logs from the Pi follow the app's display language (English / Japanese). FT8: fixed CQ AUTO not advancing with compound calls such as /1, and updated to mfsk-core 0.17.0. iOS: the CI-V IP address and settings are now saved, and the launch screen shows the version. The Core2 / Core2Tough / CoreS3SE / M5StopWatch firmware is updated to 4.21. M5: fixed CONNECT failing with the 4.21 Pi (the M5 now waits longer for the rig to open), and the CAT Device list shows only short tty names (ttyUSB0 etc.). On the FT-991 the other VFO appears about 1 minute after connecting, and its mode after you switch A/B once. Pi: fixed rigctld sometimes not restarting when two restarts overlapped. This release updates the Pi API to 4.21 (Admin → Update Pi required). See ⑥ and ⑦ for details.

2026/12/01
v4.20 released — A major update: macro-pad (external keypad) support, phone-only APRS over CI-V, an APRS receive decoder on the Pi, ACARS reception and a MEM (POTA/SOTA spots) screen on the M5. [Macro pad] Operate the main control screen with a USB/Bluetooth macro pad or rotary encoder (knob = UP/DOWN of the selected item; other keys can be assigned to modes, SPK, PTT, VFO or item selection; default 1=CW/2=FM/3=STEP/4=SPK/5=PTT/6=FREQ; Android can also program CH57x-type pads, USB 1189:8890). Shortcuts work only from a pad/keyboard connected by USB; Bluetooth keyboard keys are treated as normal text input. Text fields still offer an on-screen keyboard while a pad is connected (Android reads the USB pad itself; iOS shows the app's own on-screen keyboard). [APRS] Send/receive APRS over CI-V with the phone alone (no Pi). A new APRS receive decoder runs on the Pi (no DireWolf, 1200/9600 bps); choose Own / DireWolf / OFF. It decodes both stereo channels (Main and Sub), so an FTX-1 in M/S dual display with Sub on another frequency still receives. [ACARS] Receives and shows VHF ACARS on 131.450 MHz via the Pi. [Main/Sub rigs (FTX-1)] Fixed the display/operating side getting out of sync and MEM frequencies going to Sub; on connect the rig is set to match the M5 display. [M5] MEM screen (POTA/SOTA spots, program filter, knob control), moved MEM button, rig volume (AF) adjustment. Firmware for Core2 / Core2Tough / CoreS3SE / M5StopWatch updated to 4.20. [Stability] Fixed "rig disconnected" right after connecting an FTX-1 via the Pi on iOS, two rigctld instances on the Pi, the CW keyer bridge taking the CAT port, Android CI-V reconnect, and CI-V APRS transmit. This release updates the Pi API to 4.20 (Admin → Update Pi required). See sections 6 and 7 for details.

2026/11/26
v4.11 released — Makes WireGuard (VPN) setup more reliable. [DuckDNS pre-validation] Before starting the (slow) WireGuard install, the app tries a real DuckDNS update with the entered domain/token to confirm they are correct. If it fails (any response other than OK), a prominent warning is shown and setup is aborted (you cannot proceed to Import) — so you catch a misread or wrong token on the spot. [Clipboard paste] Added clipboard-paste buttons for the DuckDNS domain and token (Android / iOS), avoiding UUID misreads from the camera; the token field extracts the UUID automatically and the domain field accepts xxx.duckdns.org but keeps only xxx. [Other] Added domain normalization (strips http(s)://, a trailing /, and a .duckdns.org suffix) to prevent the double-domain bug (xxx.duckdns.org.duckdns.org). iOS gained English translations for ~42 in-app strings and a fix to its Japanese localization registration (ja in knownRegions). This release updates the Pi API to 4.11 (Admin → Update Pi required). See sections 6 and 7 for details.

2026/11/24
v4.10 released — Adds D-STAR text messaging and SSTV image send/receive (prototype). [D-STAR messaging] In addition to setting your TX message, the app now shows the received station's message and callsign on screen, and lists your receive-only message history (your own transmissions are not kept). Tap the D★ display to edit the TX message; the RX display auto-clears after a period of no signal (reduces flicker). [SSTV (prototype)] Transmit a photo over FM/SSB (Robot36 / Martin M1·M2 / Scottie S1·S2) and view received images in a gallery. Encoding/decoding runs on the Pi (pysstv = MIT / colaclanth-sstv = GPL-3.0, both run on the Pi as separate processes and are not bundled in the app). This is a prototype feature; reception is sensitive to signal conditions (audio level) and will be improved. Rigs without D-STAR (e.g. FT-991) can open the SSTV menu from a long-press on the FM button. [Other] D-STAR mode switching (DR / Simplex) is more reliable, with an option to return the rig to FM at startup when it is in DV. The FT8/FT4 decoder (Pi-side mfsk-core) is updated to v0.16.2. The Open Source Licenses in the About screen now list the SSTV libraries. This release updates the Pi API to 4.10 (Admin → Update Pi required). See sections 6 and 7 for details.

2026/11/21
v4.03 released — Improves the SETUP (SSH) screen. (1) Added a "Find Pi on network" button that scans the local Wi-Fi over SSH (port 22) and lists the hosts it finds; tap one to auto-fill its IP address. Unlike the Connect-screen discovery (which needs api.py running on the Pi), the SETUP screen targets a Pi you are about to set up, so it uses a method that finds the Pi as long as SSH is enabled — it works even on a fresh, not-yet-set-up Pi. (2) The VNC-desktop choice in SETUP now defaults to "None", so by default no VNC is installed and setup is faster and lighter (you can still choose XFCE / PIXEL). This is an app-only release; no Pi update is required (the Pi API stays at 4.00). See sections 6 and 7 for details.

2026/11/17
v4.02 released — Completes the English UI started in v4.01. Fixed leftover Japanese text that still appeared in some button captions, settings rows and dialogs when running in English (or other non-Japanese locales): SSH/VNC & WireGuard setup, Rig-select (external integration / SOTA spots / backup), the Connect screen, some Band-scope / RTTY / FT8 labels, the CW-TX dialog, the operating-location label, the token-scan dialog, and a Dropbox-integration error message were moved to string resources. English devices show English; Japanese devices show Japanese. Place-name data, internal strings matched against the Pi's output, and symbols (→ / D★) are left unchanged. This is an app-only release; no Pi update is required (the Pi API stays at 4.00). See sections 6 and 7 for details.

2026/11/16
v4.01 released — English UI support (localization) and a settings-backup restore fix. [English UI] The app UI is now available in English; it follows the device language (English on English/other-locale devices, Japanese on Japanese devices). Android uses string resources (values = English / values-ja = Japanese); iOS uses the String Catalog. Place-name data (JCC/JGC) and strings matched against the Pi's output are intentionally left unchanged. [Backup restore fix] Fixed a case where restoring from a backup could fail to restore the eQSL / Smart HAMLOG settings (integration on/off, URL, Station ID, etc.); restore is now applied authoritatively so settings return to the exact state captured in the backup, including options left at their default. Credentials (passwords / API keys) stay in the encrypted store and are not included in the plaintext backup (re-enter after restoring). This is an app-only release; no Pi update is required (the Pi API stays at 4.00). See sections 6 and 7 for details.

2026/11/15
v4.00 released — D-STAR (DV) repeater operation and an updated FT8/FT4 decoder. [D-STAR DR] Added DR-mode operation for IC-705 / IC-9700: destination UR / access (area) repeater R1 / gateway (link) repeater R2 routing (CI-V 1F 01), simplex (UR=CQCQCQ), MyCall (1F 00) and TX message (1F 02), plus importing a repeater list (CS-705 / RepeaterBook CSV) and picking the nearest repeater by location. Works over direct CI-V and the Pi CI-V bridge. Fixed a transient "rig disconnected" message shown while configuring D-STAR routing. [FT8/FT4] The Pi-side mfsk-core decoder is updated to v0.16.0 for better decode accuracy. This version updates the Pi API to v4.00 (requires Admin -> Update Pi). See sections 6 and 7 for details.

2026/11/09
v3.35 released - CW (Morse) transmit and receive improvements. [CW transmit / keying speed (WPM)] Fixed the WPM slider not changing the keying speed on Pi (Hamlib) CW transmit (the Pi-side api.py now sets the rig keyer speed — L KEYSPD — before sending; update api.py to v3.35 via Admin -> Update Pi). NOTE: in CI-V direct mode, CW is sent with the radio's built-in keyer. Moving the app WPM slider also sets the radio's keyer speed immediately (over CI-V), so the app and radio speeds always match and the transmitted character length/spacing stays correct (the app paces the character spacing from its own WPM, so the two must agree). If a particular rig does not accept the CI-V keyer-speed command, set the radio's WPM to the same value as the app. [CW receive decoding] Improved copy of opening characters, short letters (TU / GA / UR, etc.), and slower 15-20 WPM signals (reworked the speed-estimate seed so the first element no longer over-inflates the lock and garbles the start of a transmission). [CW decode over CI-V] CW receive decoding now works on a CI-V (RS-BA1) connection too (previously only the Pi audio path fed the decoder, so CI-V produced no copy). [CW filter width] The default CW filter width (Wid) is now 200 Hz. This version updates the Pi API to v3.35 (requires Admin -> Update Pi). See sections 6 and 7 for details.

2026/11/03
v3.34 released - added noise reduction (NR) for RX CW (Morse) decoding. While decoding CW you can enable an in-app narrow bandpass centred on the received tone (CW pitch; a 3-stage biquad, ~55 Hz effective) plus a gentle playback AGC (signal emphasis). Tap the RX frequency to toggle it (on iOS, tap the "NR" chip); it suppresses nearby QRM and band noise, improving both listenability and decode accuracy. The centre is fixed to the pitch when NR is turned on (in a crowded band a hopping centre would garble both audio and copy). The Pi-side afftdn denoiser is not used during CW decode, so there are no CPU-induced audio dropouts (NR is off by default). The GA / GE greeting buttons on the CW / RTTY screens were swapped left-right to reduce mis-taps. This version updates the Pi API to v3.34 (apply it via Admin -> Update Pi; the "Update" badge then disappears). See sections 6 and 7 for details.

v3.33 released — greatly improved RX CW (Morse) decoding accuracy. The RX CW decoder's FFT analysis window was changed from 128 ms to 64 ms (FFT 1024 -> 512 points). Previously the window was about twice the length of a single element at 20 WPM (~60 ms), so elements and the gaps between them were smeared in time: a single key-down could split into several elements and the speed estimate could latch at about half the true value, producing scattered, garbled copy. Matching the window to the element length lets the decoder copy practical 20-25 WPM signals reliably. Frequency-tracking tolerances are unchanged in Hz. Trade-off: for extremely weak (barely audible) signals the coarser frequency resolution can pick up more noise, but signals of practical strength are unaffected. This release also stops a misdecode where long dahs (T) printed endlessly after a station finished (e.g. right after "K") — a "collapse guard" keeps an established speed lock from over-dropping on an irregular burst of noise. The run-together "UR" (..-.-.) now decodes. Fixed a case where the RTTY screen's waterfall could fail to appear when SPK was on (the receive spectrum now auto-recovers). The band-scope screen gains a filter-width readout (long-press to change width) and a real-time audio spectrum histogram (the WF button; filled histogram with peak-hold, tap a signal to QSY it onto the reference pitch, and it auto-zooms to the RX filter width). This is an app-only change; the Pi API is unchanged (api_version stays 3.32) and no Pi update is required. See sections 6 and 7 for details.
--
2026/11/03
v3.32 released — the on-device FT8/FT4 decoder/encoder now uses ft8_lib (MIT) + kissfft (BSD-3-Clause), and the GPL-3.0 mfsk-core has been removed from the app itself (Android/iOS). The shipped APK/IPA contains no GPL/copyleft code, so it is compliant with Google Play / App Store (and no executable code is downloaded at runtime). On-device CI-V FT8 still transmits and receives. mfsk-core keeps running server-side on the Raspberry Pi (a separate process, not bundled in the app). Also fixed an issue where CQ could keep transmitting by itself when opening the FT8 screen (the Pi's /ft8/start now clears any leftover TX/CQ/QSO state). Added open-source license notices (ft8_lib = MIT, kissfft = BSD-3-Clause, plus the dependency list) to the About screen. The Pi API is now v3.32 — a Pi update (Admin -> Update Pi) is required for this version (the CQ fix is server-side and takes effect after the Pi is updated). See sections 6 and 7 for details.
--
2026/11/02
v3.31 released — stronger weak-signal CW (Morse) receive decoding. Fixed words running together when noise fills the inter-word silence on weak signals (opening filter), and stabilised the speed (dit) estimate so a lone dah or noise burst no longer swings it and flips dahs to dits (robust seed); both are timing/estimate-level fixes with no dictionary over-correction. Reduced false "rig disconnected" (⚠) warnings when receive audio is actually fine (Pi-side no-response tolerance relaxed 6->9 s plus a client-side debounce). The DX callsign now shows a live dit/dah (· −) preview below the field with font auto-scaling to the callsign length, and you can double-tap a callsign in the live RX decode to load it into the DX field. The Pi API is now v3.31 — a Pi update (Admin -> Update Pi) is required for this version. See sections 6 and 7 for details.
--
2026/11/01
v3.30 released — major overhaul of CW (Morse) receive decoding. Rebuilt the receive decoder (Otsu adaptive thresholding, QSB fade-following, sub-frame edge timing and a larger FFT) for much better weak-signal copy. Garbled received words are auto-corrected to common Q-codes/abbreviations/RST using Morse-element similarity and a CW-specific language model (N-gram) plus QSO-template context (callsigns are never altered); the N-gram was tuned slightly stronger. A dit/dah (· −) code line is shown beneath the decoded text, color-coded by confidence, and the run-together prosigns BK/SK now decode. Removed the TX (sent) row from the main-screen CW decode panel (iOS/Android) for a cleaner receive display, and enlarged CW/RTTY text. Received-audio latency is now capped (~330 ms); on Android, CW decoding runs on its own thread (no dropouts). The Pi API stays at v3.27 — no Pi update is required for this version. See sections 6 and 7 for details.
--
2026/10/30
v3.28 released — API alignment pass across Android and iOS. iOS: fixed the FT8 PSKReporter ON/OFF toggle, which was not reaching the Pi; it now posts to the correct endpoint /ft8/pskreporter with your own call/grid (matching Android and the server). Removed an unused API call /radio/set_cw_base_freq that was sent on CW TX shift (Android/iOS); the server derives the base from the current VFO frequency at key-on, so behavior is unchanged. Reconciled the api.py endpoints across the Android-embedded, iOS-embedded, and FastAPI-distributed copies so every path the clients call matches a server route. The Pi API stays at v3.27 — no Pi update is required for this version. See sections 6 and 7 for details.
--

2026/10/28
v3.27 released — iOS, Android, and Pi-side API updated. Added a Day/Night display theme — long-press the theme-color button to switch between a light (day) and dark (night) appearance (Android/iOS). The four palettes (OCEAN / AMBER / MONO / AQUA) are now generated from a single shared palette with day and night variants, so colors are consistent across every screen (shared with the M5Stack v2.20 and iOS palettes). CI-V direct: you can now read a memory channel from the rig and write a memory back to it, and the VFO A/B toggle works over CI-V direct too (Android). Fixed the FREQ button so it no longer switches to "STEP". Added SOTA spot caching (checks the epoch per the SOTA API guidelines to avoid unnecessary re-fetches). RX audio: the Pi-side api.py lowpass was tuned to 3400 Hz to prevent full-duplex howling at 8 kHz (RTTY/CW/SSB/FT8 are all below 3400 Hz). Pi API unified at v3.27 (requires Admin -> Update Pi). See sections 6 and 7 for details.
--
2026/10/27
v3.26 released — iOS, Android, and Pi-side API updated. A "MEM SET" button was added to the Band Scope screen (Android/iOS): tap it to open the memory panel (Preset / User / POTA / SOTA), and on Android a long-press opens the User tab directly. Fixed a bug where the Display-Off (DispOff) setting was ignored and the screen turned off while the Band Scope was shown (Android only; iOS was never affected). FT8: added support for QSOs with non-standard and compound callsigns (e.g. JF1AWC/1), correctly matching Type 4 messages whose remote or own call arrives in hashed form (angle brackets, e.g. <JI1ORE>), and since Type 4 cannot carry SNR, replying with RR73 on receiving RRR to complete the QSO reliably (iOS). Fixed a bug where RTTY transmit ended almost immediately: during RTTY TX the SPK (receive audio) playback no longer keeps holding the playback device, aplay failures are detected, and leftover minimodem/sox processes are reliably terminated at session end (Pi-side api.py). Pi API unified at v3.26 (requires Admin -> Update Pi). See sections 6 and 7 for details.
--

2026/10/25
v3.25 released — iOS, Android, and Pi-side API updated. New "Band Scope" screen: a one-shot CAT sweep (any rig, via the Pi) plus a native ICOM CI-V scope (27 00), with POTA/SOTA spots overlaid and a per-band span that is remembered (the Pi adds /radio/scope/sweep). The SOTA tab is restored in MEM SET, and the SOTA spot valid-time (hours) is now adjustable on the RIG CONNECT screen. CW TX: a GL (grid) toggle appends "/grid" to the RST report (long-press to edit your own grid), an S-meter with ticks and a SPK button were added, selecting a CW memory in MEM SET fills the DX callsign, and button text is larger (Android). Receive audio (SPK) is about twice as loud with lower latency and recovers more reliably after keying, MEM SET, and brief Wi-Fi stalls (the watchdog no longer tears down a healthy live stream on a brief gap). Fixed a mode-change frequency shift on FT-991A-class rigs, and the displayed frequency is now preserved across RTTY enter/exit and memory recall (the Pi re-asserts the VFO after mode and verifies by read-back). Logging/SOTA: the operating-location 6-digit grid auto-fills the FT8 grid and the log's My GL (ADIF MY_GRIDSQUARE, 6-digit for SOTA), the log "Location" auto-fills from the active operating session, the SOTA chaser CSV supports S2S, and POTA/SOTA/callsign now auto-fill the LOG from MEM SET spots on all screens (Android). Pi API unified at v3.25 (requires Admin -> Update Pi). See sections 6 and 7 for details.
--
2026/10/18
v3.24 released — iOS, Android, and Pi-side API updated. Fixed the FTX-1 built-in APRS modem bug (switching AP96->AP12 after starting APRS turned BEACON TYPE OFF and stopped transmission); Yaesu CAT set-commands (Main/Sub, ATU, BK-IN) now use a no-reply form that avoids ~2 s rigctld stalls and command reordering. FT8: CQ auto-QSO replies to the earliest caller and TX audio frequency is remembered per rig and per band. RTTY: wider manual tuning range, user-adjustable AUTO follow offset, and a tuning hint toward 2125 Hz. Fixed the ⚠ (rig link lost) indicator briefly appearing right after connecting. Pi API updated to v3.24. See sections 6 and 7 for details.
--
2026/10/17
v3.23 released — iOS, Android, and Pi-side API updated. iOS: RTTY can now be sent/received over the Raspberry Pi
(minimodem); RTTY QSOs are logged with mode RTTY even when the rig is in USB/LSB; faster TX->RX switchover.
Android: fixed a brief RX-audio dropout right after CW keying. Pi API updated to v3.23. See sections 6 and 7 for details.
--
2026/10/08
v3.17 released — Android and iOS updated; Pi API updated to v3.17. See sections ⑥ and ⑦ for details.
--
2026/10/09
v3.18 released — Android, iOS, and Pi-side API updated (security hardening: ufw firewall integrated into
WireGuard setup, rigctld bound to loopback, device-path validation; FT-991 BK-IN fix; default WireGuard
config filename changed to WG_Raspi.conf). See sections ⑥ and ⑦ for details.
--
2026/10/14
v3.23 released — Android, iOS, and Pi-side API updated. iOS: new RTTY over Raspberry Pi (minimodem) — for Pi
connections, RTTY TX/RX now runs through the Pi's minimodem (text AFSK/Baudot-modulated on the Pi with automatic
PTT; RX audio streamed back), complementing the existing on-device software RTTY modem, with faster TX->RX
switchover after transmit. Android: fixed a brief RX-audio dropout after CW keying (the receive-audio stream is no
longer restarted while its connection is still alive, so audio resumes without a gap). Pi API v3.23 adds RTTY
endpoints (/radio/rtty/tx, /radio/rtty/rx) using minimodem (GPL-3.0), auto-installed via apt on startup and after
Update Pi (requires Admin -> Update Pi; a version-mismatch warning shows until updated). See sections 6 and 7.
v3.22 released — Android and iOS updated; Pi API updated to v3.22. CI-V local FT8/FT4 decoding is unified on mfsk-core (the Pi's high-accuracy engine) and is much faster (reliably finishes within the slot; better weak-signal decoding; iOS is now native too). Also fixed the own-TX FT8 row auto-scroll, the frequency reverting on FT8-screen entry when set from MEMSET/spots, and stabilized frequency/mode/callsign/park hand-off from SP2ALART and spots (mode-set retry; requires Admin -> Update Pi). See sections ⑥ and ⑦.
v3.21 released — Android and iOS updated. The QSO log gains a QRA (name) field (ADIF NAME); the entry screen now
preserves input when closed and restores it on reopen (draft), with a Clear button. FT8: tapping a decoded row
reliably opens QSO start (including CQ POTA); frequency tap shows the band list and long-press opens memory (conflicts
fixed). FT8/FT4 now logs the worked station's POTA/SOTA and your operating location; eQSL and Smart Ham Log are sent
automatically for FT8 auto-QSOs; Smart Ham Log POTA/SOTA is written to the proper fields. Added iCloud backup (iOS),
a POTA-hunted mark in MEMSET (Android), and a fix for the RTTY "UR 599 BK" x2 preview. App bundle locales are limited
to en/ja (fixes Google Play auto-translation failures). See sections 6 and 7 for details.
--
2026/10/14
v3.20 released — Android, iOS, and Pi-side API updated. RTTY receive was rebuilt as a continuous quadrature
matched-filter demodulator with sub-sample timing recovery (more robust under noise, off-nominal baud, and
fractional sample rates); the RTTY spectrum now zooms to the mark/space band to fill the screen width. Added
operating-location (JCC/JGC + Maidenhead grid) management with POTA/SOTA operating sessions, an operating-location
selector on the FT8/RTTY/CW transmit screens, and per-park/summit bulk ADIF export. The QSO log gains a QSL-method
field, worked-station GL/QTH, My GL, operating place, and a UTC/local time toggle. Added automatic eQSL upload per
My-Call account, Smart Ham Log (Cloudlog-compatible) QSO upload, and a PSKReporter reception-report sending toggle.
Added settings/QSO-log backup and restore to a chosen folder (Android). Fixed the FTX-1 built-in APRS beacon not
starting. Note: PSKReporter sending requires updating the Pi (Admin -> Update Pi). See sections 6 and 7 for details.
--
2026/10/10
v3.19 released — Android, iOS, and Pi-side API updated. Fixed transmitted CW breaking up at the start and
intermittently when the CW keyer is used together with Wifi_RIG RX audio: CW key events are now sent
redundantly over UDP, eliminating dropped keying elements from packet loss on a busy Wi-Fi (Android/iOS).
Also fixed network search (Pi auto-discovery) failing when the firewall (ufw) is enabled, by adding UDP 5001
to the ufw allow rules. Pi API unified to v3.19. See sections ⑥ and ⑦ for details.
--
2026/10/07
v3.16 released — Android and iOS updated (Pi API unchanged). See sections ⑥ and ⑦ for details.
--
2026/10/06
v3.15 released — Android, iOS, and Pi-side API updated. See sections ⑥ and ⑦ for details.
--
2026/8/12
v2.34 released — Android and iOS updated. See sections ⑥ and ⑦ for details.

2026/8/10
v2.33 released — Android and iOS updated. See sections ⑥ and ⑦ for details.

2026/7/31
v2.32 released — Android and iOS updated. See sections ⑥ and ⑦ for details.

2026/7/27
v2.31 released — Android and iOS updated. See sections ⑥ and ⑦ for details.

2026/7/26
v2.30 released — Android, iOS, and Pi-side API updated. See sections ⑥ and ⑦ for details.

Currently, operation has only been confirmed with the Yaesu FT‑991A.
Operation with other radios, M5CoreS3, M5CoreS3Lite, or other M5Core series devices has not been tested.

② Required Items
To run this system, you will need the following:

M5CoreS3SE / M5Core2 ver1.1  
(M5CoreS3SE performs more smoothly)

Module Audio (M5 genuine, SKU: M144) — connect to Port A

Raspberry Pi Zero 2W

Wi‑Fi router (both devices must be on the same network)

Unit Encoder (M5 genuine, SKU: U135)
Optional, but improves usability
(Note: M5Core2 Tough does not use the Unit Encoder — it wires a mechanical 2-phase
rotary encoder directly to Port A instead, so no Unit Encoder is needed for that board.)

Battery Bottom for M5Stack CoreS3  
Optional, but increases convenience

MicroSD card (16 GB or more, high reliability recommended)

USB cables for powering devices and obtaining CAT data

For APRS operation:
Smartphone (must support the Tasker app)

Tasker app (paid)

For transmitting audio signals:
Mechanical Key (M5 genuine, SK6812)
Connect to Port C (M5Core2) or Port B (M5CoreS3SE)

Microphone capable of sending audio to the radio (e.g., wireless mic)

③ Setup Procedure (Raspberry Pi Zero 2W)
Follow the instructions in:
https://github.com/ji1ore/Wifi_Rig_CTRL/blob/main/v5.06/RaspberryPiSetup/readme.txt

Main steps:

Install Raspberry Pi Imager

Create the Raspberry Pi image
(configure Wi‑Fi SSID and user password here)

SSH login (or run from the Pi GUI desktop terminal — see below)

Run required commands
(shell scripts are provided; simple but time‑consuming)

[Setting up from the Raspberry Pi GUI desktop]
If you have a monitor and keyboard connected to your Pi, you can run the setup
from the desktop without SSH:
- Use Raspberry Pi OS (full version) — Raspberry Pi OS Lite has no GUI
- Right-click the desktop → "Open Terminal", or open LXTerminal
- Paste the same commands from step ③ above and run them in the terminal

④ Setup Procedure (M5CoreS3SE / M5Core2 / M5Core2 Tough / M5 StopWatch)
Use M5Burner to write the firmware.

Source code is available here, one folder per board:
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.02/M5CoreHamCAT_Core2Tough
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.02/M5CoreHamCAT_Core2
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.02/M5CoreHamCAT_CoreS3SE
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.02/M5CoreHamCAT_M5StopWatch

The source is intended to be compiled using PlatformIO on Visual Studio Code.

● Board descriptions (as listed in M5Burner)
Searching for “M5CoreHamCAT” in M5Burner shows one entry per board, with a short
description along these lines:

[M5CoreHamCAT_Core2]
Firmware that turns an M5Stack Core2 into a remote controller for your radio (rig).
Controls the rig via a Raspberry Pi (Wifi_Rig_CTRL FastAPI backend) or directly via
ICOM WLAN Remote (CI-V over WiFi), with real-time frequency/mode/S-meter display,
RX audio playback, PTT transmit, and APRS beacon TX/RX. Connect an M5 genuine Unit
Encoder (I2C) to Port A, and a PTT switch + status LED to Port C. In addition to the
built-in mic/speaker, an external Module Audio can be selected instead.

[M5CoreHamCAT_Core2Tough]
Firmware that turns an M5Stack Core2 Tough into a remote controller for your radio.
Functionally identical to the Core2 build (rig control via Raspberry Pi/CI-V, RX
audio, PTT transmit, APRS TX/RX), but tuned for the rugged Core2 Tough body: Port A
wires directly to a mechanical 2-phase rotary encoder (no Unit Encoder required),
and the display is rotated 180° at startup. Port C is used for the PTT switch and
status LED.

[M5CoreHamCAT_CoreS3SE]
Firmware that turns an M5Stack CoreS3 SE into a remote controller for your radio.
Controls the rig via Raspberry Pi or direct CI-V, with real-time frequency/mode/
S-meter display, RX audio, PTT transmit, and APRS beacon TX/RX. The smoothest-running
of the three supported boards. Connect a Unit Encoder (I2C) to Port A, and a PTT
switch + status LED to Port B. The built-in mic/speaker and an external Module Audio
can be switched independently.

[M5CoreHamCAT_M5StopWatch]
Firmware that turns an M5Stack Stopwatch Dev Kit (466×466 round AMOLED) into a remote
controller for your radio (rig). Controls the rig via a Raspberry Pi (Wifi_Rig_CTRL
FastAPI backend) or directly via ICOM WLAN Remote (CI-V over WiFi), with real-time
frequency/mode/S-meter display, RX audio playback, PTT transmit, and APRS beacon TX/RX.
No external rotary encoder or Module Audio port — uses built-in mic/speaker only.
Features a UI optimized for the round display.

Firmware installation steps:

Download and install M5Burner

Launch M5Burner and register an account

Download M5CoreHamCAT

Connect M5CoreS3SE/M5Core2 via USB and Burn
(Search for “M5CoreHamCAT” in M5Burner)

For APRS:
Long‑press the grayed‑out APRS button on the main screen to modify settings.
You can also send GPS data from your smartphone to the Raspberry Pi’s FastAPI using Tasker.
See the “RaspberryPiSetup” folder for configuration instructions.

⑤ Notes / Cautions
The system is still somewhat unstable.
If it doesn’t work properly, try rebooting a few times.

If radio information stops updating, SSH into the Raspberry Pi Zero 2W and reboot it:

sudo reboot now

Be careful not to select the wrong CAT device, or it will fail to connect.

Rapid tapping may cause the system to reboot.

To prevent audio delay, the system reconnects every 10 minutes.
During this time, audio may drop for a few seconds.

On M5Core2, you may need to press and hold slightly longer on the main screen.

⑥ Android Version (Wifi_RIG_CTRL_ForAndroid v5.06)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Starting from v1.30, an Android smartphone app is available as an alternative to the M5CoreS3SE for remote rig control. (Latest: v5.06)
No M5Core / Module Audio / Unit Encoder hardware is required.
The Raspberry Pi setup is the same as for the M5Core version.

● What's New in v5.06 (compared to v5.05)
- CW auto reply (HUNT): calls about 0.5 s after "CQ ... K", "TU DE <call> K" or "PSE K". With stations that work callers back to back, it used to wait for silence and miss its turn
- CW auto reply (HUNT): finds the CQ or opening and the DX call even when words run together ("CQPOTADEJA1ABC") or a call is split up ("JA1A BC /2")
- CW auto reply (HUNT): if another station has already started calling after the CQ, it waits for the next opening instead of transmitting on top
- CW auto reply (HUNT): also tells stations apart by pitch. It remembers the pitch of the DX station when they send their own call, and treats signals 8 Hz or more away as other stations. Stations calling on exactly the same pitch are still judged by the text
- CW auto reply: uses both the DSP and DeepCW copy to judge replies and reports. In RUN, contacts between other stations are less often mistaken for a reply to you
- CW TX screen: long-press a send button (CQ, UR, TU and so on) to edit its text. When POTA or JCC is ON but the number is empty, the screen tells you
- SSTV: CW decode (DEC) is turned OFF automatically. Leaving it ON could interrupt transmission
- SSTV (via the Pi): fixed transmissions that could break up, reception that seemed stuck at 99%, and the processing of received Robot36 and Martin images
- Android: received audio is no longer recorded automatically on the phone while CW decode is on. Up to about 2 hours had been kept for troubleshooting; it was never sent off the phone. Saving the last 60 seconds yourself still works as before
- Receive audio via the Pi could drop for about 7 seconds. The Pi's Wi-Fi watchdog reconnected a working link after a single missed reply from the router (fixed by Update Pi)
- The Pi API is now 5.06. After updating the app, run Admin -> Update Pi (needed for the receive audio and SSTV fixes; Update Hamlib is not needed). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21

● What's New in v5.05 (compared to v5.04)
- CW auto reply (HUNT): no longer calls while the DX station is working someone else. It used to cut in after hearing a closing such as "73". It calls on "DE <call> K", "QRZ?" or "CQ", or when the frequency stays quiet after a closing
- CW auto reply (HUNT): shows who the reply seems to be for (you, another station, or unsure), with FOR ME / NOT ME buttons to correct it. NOT ME also stops a transmission in progress and goes back to waiting
- CW auto reply (HUNT): a callsign run together with DE (such as "TU DEJA1ABC K") is recognised as an opening
- CW auto reply (HUNT): a reply with your call slightly garbled and the report run together is accepted without asking again. Replies to other stations whose call and report run together are less often mistaken for yours
- CW auto reply (HUNT): a clear opening or a clear report to you is answered without waiting for DeepCW
- Fixed a rare crash when leaving the main screen while receiving CW
- The Pi API stays at 5.04. If you already ran Update Pi for v5.04, you do not need to run it again. Otherwise run Admin -> Update Pi after updating the app

● What's New in v5.04 (compared to v5.03)
- NR (noise reduction) now controls the rig's own NR: ON/OFF and level (0-15 on Icom and the FT-991, 1-10 on the FTX-1). Changes made on the rig are shown too, and it also works over direct CI-V. The former 1-5 NR processed on the Pi has been removed
- NR turns off automatically on the FT8/FT4 and RTTY screens and is restored when you close them. It is no longer turned off in FM and D-STAR
- NR on the FTX-1 and FT-991 has not been tested on a real rig yet
- Volume: the right half of Vol on the main screen amplifies the received audio up to 2x (sudden loud sounds are limited; decoding is not affected)
- CW auto reply: added FIX CALL, so you can correct the other station's call yourself (correct and resend / correct only / correct the last log entry). Type it or pick one of the calls on screen
- CW auto reply (HUNT): when the other station closes with "73 TU EE" or similar, it now answers "TU 73 E E". It stays silent if they have already moved on
- CW auto reply: the wait before replying can be set under TEXT (Auto, or 0.5 to 5.0 seconds)
- CW auto reply: better handling of calls that are read incompletely or split up, and of shortened reports such as 5AN
- CW decode: removed the decode-time NR (narrow filter). It muffled the received audio when left on
- FT8/FT4 (via the Pi): moves on to the next message as soon as the other station's reply is decoded, without waiting for the rest
- FT8/FT4 (via the Pi): if the other station's 73 is decoded after your transmission has started, it stops or goes on to the next CQ. After three RR73s with no answer, the contact is closed as complete
- Pi API updated to 5.04. Run Admin -> Update Pi after updating the app (needed for the NR and FT8 changes; Update Hamlib is not needed). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21

● What's New in v5.03 (compared to v5.021)
- CW auto reply: fixed a delay of about 5 seconds that could occur when the other station's report and BK/K were read as one word (such as "UR599K")
- SSTV: the picture to send is now scaled down while it is read, so choosing a large photo uses much less memory
- SSTV: the list of received pictures now loads only the ones on screen (previously up to 100 at once)
- Removed unused data from the app
- Pi API stays at 5.02 and the M5 firmware at 4.21. If you already ran Update Pi for v5.02, you do not need to run it again

● What's New in v5.021 (compared to v5.02)
- F2A Keyer Link: when you connect it by USB, Wifi_Rig_CTRL is now offered as one of the apps to open. Choosing it opens the app and connects to the Link
- F2A Keyer Link: it is now recognised by its product name instead of its USB ID, so Link firmware Ver1.09 no longer shows "unsupported". Earlier firmware still works
- The "End" button on the RIG CONNECT screen is now at the top right and stays visible while you scroll
- Pi API stays at 5.02 and the M5 firmware at 4.21. If you already ran Update Pi for v5.02, you do not need to run it again

● What's New in v5.02 (compared to v5.00)
[CW keying]
- New keying method "Direct to the rig's USB": key CW with RTS or DTR on a USB port other than the CAT port (via the Pi, PC keying). You can use a paddle without a Wifi_Rig_CW Server. Confirmed on the FTX-1F (RTS)
- Paddle keying in CW now works over direct CI-V too. Only the keying is sent straight to a Wifi_Rig_CW Server in Wi-Fi mode (no Pi; set its address in the keyer area)
- Added support for the F2A Keyer Link (a USB key interface, not on sale yet). Use it for CW via the Pi, and for F2A in FM and D-STAR. In FM over direct CI-V, the Link and the app are all you need. The keyer type (Auto / Straight key / Iambic A / Iambic B) can be chosen on the main screen
- Connects over USB to the Wifi_Rig_CW client Ver1.44 (ATOM S3 Lite / Chain DualKey). iPhone and iPad work over a USB cable too (the firmware will be released on GitHub, ji1ore/Wifi_Rig_CW, and M5Burner)
- The Pi port used for keying can be chosen from the keyer area of the main screen. Ports in use by the rig are marked, and the app shows whether the chosen port works. The keying method, port and buffer (BLE Delay) are saved for each profile
- Added "Connecting a key for CW" to the in-app manual (choosing a method, steps for each device, evening out delays away from home, troubleshooting). PDF versions are on GitHub
[MOD Input (Icom rigs)]
- The MOD Input of Icom rigs can be switched automatically (a switch on the settings screen, off by default), so you no longer need to change it in the rig's menu
- Via the Pi: voice = MIC+USB and data = USB while connected. If there is no contact for 30 seconds, the Pi restores the MOD Input to what it was before connecting
- Direct CI-V over Wi-Fi / LAN: voice is set to Wi-Fi only while the app sends voice or F2A. If it cannot be switched, the app does not transmit, to avoid an unmodulated signal
- Supported: IC-705 / IC-905 / IC-9700 / IC-7610 / IC-7300MK2 / IC-7110 (IC-7300 via the Pi only). Nothing is changed over Bluetooth CI-V or on other brands
[CW auto reply and decode]
- During the report exchange, the app now waits for the other station to hand over with BK or K before replying
- Added a "Noise level" for CW decode (off by default). Set it from NL in the decode area; weaker audio is not decoded, so fewer meaningless characters appear when there is no signal. Saved for each profile
[Main/Sub rigs (FTX-1, IC-7110, IC-9700, IC-7610)]
- A "DW ON/OFF" button turns the rig's dual receive (Dualwatch) on or off. The VFO button switches Main and Sub
[Fixes]
- CI-V (Wi-Fi): fixed reconnecting sometimes failing, for example after the app was force-closed
- Via the Pi: fixed the CW relay restarting every time a dialog was closed, which stopped keying for a while
[Pi and M5]
- Pi API updated to 5.02 (run Admin -> Update Pi after updating the app). Update Hamlib is not needed (unless you use the IC-7110 and did not run it for v5.00). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21
- Update Pi now also updates the program that relays CW keying (cw_bridge.py)

● What's New in v5.00 (compared to v4.50)
[IC-7110]
- Added support for the Icom IC-7110 (via the Pi and over direct CI-V). Hamlib does not support the IC-7110 yet, so its own definition is added on the Pi. To use it via the Pi, run Update Pi and Update Hamlib once each after updating the app, then choose IC-7110 in the rig list (CI-V address: default BA)
- The VFO button selects MAIN / SUB (tap) and swaps their contents (long-press). The other band's frequency is shown too, and the display follows when you switch on the rig. Dualwatch must be ON on the rig to use SUB
- The IC-7110 transmits on MAIN only (except in split), so the app blocks PTT, CW text and auto-reply transmissions while SUB is selected, to avoid transmitting on a frequency other than the one shown
- D-STAR (DV): callsign settings and received callsigns are supported; the CI-V bridge is not needed, even via the Pi
- IC-7110 support is new and some functions have not been confirmed on a real rig yet. Please report anything you notice
[FT8 / FT4]
- Message history: the Hist button on the FT8 screen shows the messages sent and received for a period you choose (kept on the device for 90 days)
- Missing log entries: contacts that reached RR73 but are not in the log can be found in the history and added
- Auto QSOs are now logged when RR73 is sent or received. Previously a contact could be missing if the other station's final 73 was not received
[CW]
- Faster return to receive: for text sent via the Pi, the sending time is now calculated from the actual code length. Short messages no longer stay in "sending" for an extra 1 to 2.5 seconds, and messages with many 0s and 9s are no longer at risk of being cut off
- Long-press BK-IN to choose how quickly the rig returns to receive (full, or semi with a number of dits; Icom rigs via the Pi)
- FTX-1: fixed CW text not being transmitted via the Pi (it is written to the rig's TEXT memory 5 and played; turn BK-IN on)
[D-STAR / noise reduction]
- New "Get the latest list" button in the D-STAR settings: opens Icom Japan's page inside the app, and once you accept the terms and download the file, the repeater list is imported directly. The version of the imported list is shown
- Fixed the shift direction (duplex) not being set correctly when choosing a repeater, which left the rig in simplex, for example. The setting is now read back from the rig and shown (IC-7110)
- On the IC-7110, choosing a repeater from the list sets the frequency, duplex and R1/R2 in one step. The duplex direction read from the rig is shown at the upper right of the frequency on the main screen
- IC-7110 D-STAR: fixed the repeater line disappearing after releasing PTT, which could also hide received callsigns and messages
- Better repeater list import: entries other than D-STAR are skipped, and R2 no longer gets a wrong value for repeaters without a gateway
- NR (noise reduction) turns off automatically in FM and D-STAR and on the FT8/FT4 and RTTY screens, and returns to your setting in other modes. Opening the FT8/FT4 or RTTY screen also turns CW decoding off
[RX audio / other]
- RX audio via the Pi: fewer gaps when a mobile network or VPN is unsteady (about 0.6 s is buffered, automatically raised to at most about 1.5 s after a gap)
- When the received audio suddenly gets very loud, only the playback is held to a safe level (normal levels and decoding are not affected)
- Fixed the end of speech sometimes being cut off when PTT is released (transmission now stops after the Pi has played everything, about 0.5 to 1 second after release)
- If the antenna tuner cannot be used (for example, none is connected), TUNER goes back to OFF and the app tells you
- Direct CI-V (Icom): fixed the FM repeater shift direction and the CW TX offset not being set correctly
- Fixed an occasional crash in the selection lists on the RIG CONNECT screen
[VPN (WireGuard)]
- Audio and control could stop for 10 to 15 seconds about every 2 minutes over the VPN: new VPN configurations no longer include PersistentKeepalive
- If you already use the VPN: edit the tunnel in the WireGuard app, clear the 25 in "Persistent keepalive", then force-stop WireGuard and turn the tunnel on again (no need to set up the VPN again)
[Pi / M5]
- Pi API updated to 5.00 (run Admin -> Update Pi after updating the app). mfsk-core stays 0.18.0, M5 firmware stays 4.21
- Fixed D-STAR and C4FM sometimes missing from the mode list after reconnecting to the same rig (for example, from a second device)

● What's New in v4.50 (compared to v4.25)
[CW auto reply]
- Caller list after CQ: in AUTO RUN, while it listens after each CQ, the band skimmer also decodes the callers one by one and lists them under the status line, strongest first. Tap one to send the report to it; if you do nothing, the strongest is answered (can be turned off on the RIG CONNECT screen)
- Non-standard replies: questions about your rig, power, antenna or weather and closing greetings are recognised and answered from your details on the TEXT screen (blank items are never sent). Choose on the RIG CONNECT screen whether to confirm before sending. Runs on the device only; no paid AI; takes no part in decoding
- It no longer starts replying while the other station is still sending (the end is judged from the last received element as well as the last word; weak noise elements do not count)
- Final messages end with "E E"; after TU it waits only a few seconds before the next CQ (a station that starts sending in that time is still answered)
- A station calling right after the previous station's closing (TU 73 E E) is answered
- Callsigns with a cut-off first letter (common on FM) use the DeepCW copy; a partial call of yours with ? (e.g. I1OR?) gets your call again; noise-like calls decoded only by DeepCW are not used until heard twice
- Fixed the report being repeated when a callsign correction and an acknowledgement (R / TU) came together
- Fixed CQ being sent twice when AUTO RUN / AUTO HUNT was pressed twice
[CW]
- Fixed the DeepCW display sometimes showing the caller's callsign as your own call that was in the same transmission
- F2A (CW on FM): 0.4 s of silence before each transmission, and the reply waits for the other station's VOX to drop
- CI-V (Wi-Fi / Bluetooth): fixed no RX audio from the phone when CW decode started, although SPK showed ON
- Pi connection: RX audio no longer drops out for a few seconds as easily during CW decode (more playback headroom; the decoder hand-off no longer runs on the playback thread; RX audio is about 0.15 s later)
- Fixed occasional crashes when stopping / restarting CW decode or changing mode (the DeepCW / skimmer model was closed during inference)
- Long-press a CW skimmer line to put its callsign in the DX field or start AUTO HUNT on it
- CW skimmer: when the tuned station stops sending, its last not-yet-final characters are shown early in light purple (DistillCW 0.4 peek; display only, not used by the auto reply)
[Pi / M5]
- Pi API stays 4.25 (no Update Pi needed). mfsk-core stays 0.18.0, M5 firmware stays 4.21

● What's New in v4.25 (compared to v4.24)
[CW auto reply (new)]
- AUTO RUN / AUTO HUNT / AUTO STOP / TEXT on the CW transmit screen answer simple QSOs automatically from the received decode
- RUN: calls CQ, sends a report ("<call> UR 599 ... BK") to the station that answers, and after their "R TU / 599" sends "TU <my call>" and logs the QSO. A closing "TU TU 73 EE" from the other side starts the next CQ right away
- HUNT: when the station in the DX field (or, if it is empty, the station calling CQ) is ready, calls it with "<my call> K" and closes with "TU 73" after the report exchange
- Uncertain callsigns are asked back with a partial call + "?" or "QRZ?". DeepCW's copy is used in the decision too
- QSOs that needed asking back are logged as "check" and are not sent to eQSL / Smart HAMLOG automatically
- Use it only while you are watching: it stops after 10 minutes without your input and pauses for confirmation after 10 automatic QSOs. Long-press the status line to see its decision log
[CW]
- DX button: puts the other station's callsign before "UR 599" (CQ and ANS; also used by the auto reply)
- Long-press a cyan callsign in the decode to put it in the DX field
- CW skimmer: tap the S-meter to decode several CW signals in the passband at once; tap a line to move the rig onto that signal and return
- The CW post-correction no longer rewrites a different, valid callsign into your own call
[Spots]
- Spots whose comment says QRT (off the air) get a red QRT mark and are dimmed (POTA / SOTA lists, band scope, FT8 spot info)
[FT8]
- Via the Pi: when your transmission ran over the period boundary, the Pi skipped the other station's reply period, so the QSO could repeat the same message. It now keeps recording and decodes the reply, and a late-starting transmission is trimmed at the head so it ends within its period
- CI-V direct: during a QSO the next message is decided from the fast decoder (ft8_lib)
[F2A (CW on FM)]
- Fixed transmission sometimes not ending (PTT staying on): PTT OFF ordering and retry, and PTT OFF when a text send is stopped
[Pi / M5]
- Pi API updated to 4.25 (run Admin -> Update Pi after updating the app). mfsk-core stays at 0.18.0. M5 firmware stays at 4.21

● What's New in v4.24 (compared to v4.23)
CW neural assist (DeepCW):
- DeepCW now re-reads over an 8-second window (was 12 s) every 0.5 s (was 1 s), settling about 1–2 s behind the DSP (about 1.5 s sooner). Average accuracy on 7 test streams (recordings and synthetic): 77.2% → 78.2%
FT8:
- The mfsk-core web component used in CI-V direct mode moves to the 0.18.0 snapshot (v1-69736292f67c3fad); the SHA-256 check before loading uses the new values
- mfsk-core on the Pi is updated to 0.18.0 too. About shows the mfsk-core version actually built on the Pi ("not built" if none)
Pi / M5:
- Pi API updated to 4.24 (Admin → Update Pi required after updating the app; rebuilding the FT8 decoder takes 15–30 minutes). M5 firmware stays at 4.21

● What's New in v4.23 (compared to v4.22)
CW neural assist (DeepCW):
- Bundles the open DeepCW model (e04/deepcw-engine, MIT) and runs it on the device (about 1 s later; runs on ONNX Runtime). The upper line shows the DSP copy at once (underlined) and replaces it with DeepCW's copy. Gray = low confidence, cyan = candidate confirmed by the audio, amber = word replaced by a candidate. The lower (green) line is the DSP copy
DSP decoding:
- Fewer dropped leading dits (J→O, 1→MM, R→N) and fewer misreads when the first element is stretched after silence. Stopped replacing weak words with dictionary words (orange)
Main screen:
- Shows the selected station (callsign, POTA/SOTA ref, name). The clear button clears the station on the main, CW TX and RTTY screens and the log pre-fill
Smart HAMLOG:
- Success = 2xx and status: created; STATION_CALLSIGN added to the ADIF; connection test tells the reason; batch sends paced at 0.6 s; on 429, waits for Retry-After (or 60 s) and retries up to 3 times
Linking:
- Supports the wifirigctrl://setfreq URL scheme (also from a browser), with the same behaviour as iOS: callsign/POTA/SOTA are filled even without a frequency, an empty mode means USB/LSB, the rig is tuned when it connects, FT8/FT4 opens the FT8 screen. The SP2ALERT broadcast now behaves the same way
- Fixed the upper mode buttons becoming narrow after MEMSET or a mode change
Pi / M5:
- Pi API stays at 4.22 (no Pi update needed). M5 firmware stays at 4.21

● What's New in v4.22 (compared to v4.21)

Pi connection fix (Pi side):
- Fixed the app no longer connecting to the Pi (/rigs and other calls timing out after 10 s). Repeated RTTY RX disconnects/reconnects made the Pi's audio fan-out thread deadlock with itself and exhaust the 40-thread pool used by synchronous API calls
- Re-entrant subscriber lock, queue work moved outside the lock, 3 s cap on subscribe waits, 1 s timeout in RTTY RX, thread pool limit 40 → 100

Pi API update (v4.22):
- api.py unified at v4.22 across the Android-embedded, iOS-embedded and FastAPI distributions. The only app-side change is the expected API version. Update the Pi (Admin → Update Pi) to use it

● What's New in v4.21 (compared to v4.20)

Frequency display:
- The selected VFO (A / B / Main / Sub) is shown at the top-left of the large frequency
- The other VFO's frequency and mode are shown small at the bottom-right (e.g. "B 7.04100 CW"). Via the Pi: on Main/Sub rigs such as the FTX-1 only in dual display (M/S, S/M); on A/B rigs on the FT-991 and on rigs whose other VFO Hamlib can read. In CI-V direct mode the other VFO is read with Icom CI-V commands

Screens:
- "MHz" sits right after the frequency digits. Consistent button colors (dark blue = mode, light blue = item the knob adjusts, purple = transmit-related, teal = opens a screen, dark green / light green = OFF / ON, gray = not available)
- ACARS moved into the button grid and MEM SET to the top row. The ACARS screen follows the screen-off setting

Macro pad:
- Choose whether to use shortcut keys (when off, the pad works as a normal keyboard) and where they work (main screen only / all screens). With "All screens", the knob changes the frequency UP/DOWN and the mode, SPK and VFO keys work on other screens too (PTT and item selection stay on the main screen)

Messages from the Pi:
- The app tells the Pi its display language, so messages and logs from the Pi (setup, update, errors) appear in the same language as the app (English / Japanese)

FT8:
- Fixed CQ AUTO via the Pi not advancing with compound calls such as /1, and sometimes ending a QSO without sending 73 after RR73
- Updated to mfsk-core 0.17.0 (via the Pi and CI-V direct)

Pi API update (v4.21):
- api.py unified at v4.21 across the Android-embedded, iOS-embedded and FastAPI distributions (other-VFO readout, display-language switching, FT8 CQ AUTO fixes). Update the Pi (Admin → Update Pi) to use them

● What's New in v4.20 (compared to v4.11)

Macro pad / external keyboard:
- Operate the main control screen with a USB/Bluetooth macro pad, keyboard or rotary encoder (Rig Select screen → "Macro Pad Keys…").
- Knob left/right = UP/DOWN of the selected item (direction can be reversed). Other keys can be assigned to item selection, modes, SPK, PTT or VFO. The pressed key is shown on the spot (with an Input Test). The MEM list can also be scrolled with the knob.
- Default layout 1=CW / 2=FM / 3=STEP / 4=SPK / 5=PTT / 6=FREQ. The app can program CH57x-type pads (USB 1189:8890).
- Shortcuts work only from a pad/keyboard connected by USB. Keys from a Bluetooth keyboard are treated as normal text input.
- Text fields still show the on-screen keyboard while a USB pad is connected (the app reads the USB pad itself while in the foreground; allow USB access the first time).
- When programming the pad you can also choose "knob press = Eject" (toggles the on-screen keyboard on iPhone/iPad; works as "next item" on Android).

APRS:
- Phone-only APRS send/receive over CI-V without a Pi (Wi-Fi CI-V uses RS-BA1 audio; Bluetooth CI-V uses the RS-BA1 hybrid link or a cable).
- New APRS receive decoder on the Pi (no DireWolf, 1200/9600 bps). Choose Own / DireWolf / OFF. Both stereo channels (Main and Sub) are decoded.
- Bearing/distance to received stations uses the phone's location. Fixed CI-V APRS sometimes not keying and no modulation over Bluetooth.

ACARS:
- Receives and shows VHF ACARS on 131.450 MHz via the Pi.

Main/Sub rigs (FTX-1 etc.):
- Fixed the display/operating side getting out of sync; MEM (POTA) frequencies now go to the displayed side; starting APRS switches the APRS side to an FM-type mode.

Stability:
- Fixed not being able to reconnect after disconnecting CI-V. English UI cleaned up for the macro pad, SSTV and static-IP screens.

Pi API update (v4.20):
- api.py unified at v4.20 across the Android-embedded, iOS-embedded and FastAPI distributions (stereo RX decoding, serialized /radio/open, CW keyer bridge no longer takes the CAT port). A Pi update (Admin → Update Pi) is required.

● What's New in v3.31 (compared to v3.30)

Weak-signal CW receive decoding:
- Fixed words running together when noise fills the inter-word silence on weak signals (opening filter), restoring correct word spacing.
- Stabilised the speed (dit) estimate so a lone dah or a noise burst no longer swings it and flips dahs to dits (robust seed).
- Both are timing/estimate-level fixes with no dictionary over-correction; clean copy is left as-is and the changes only take effect on weak signals.

Fewer false rig-disconnect warnings:
- Reduced the false "rig disconnected" (⚠) indicator that appeared briefly even when receive audio was fine (Pi-side no-response tolerance relaxed 6->9 s plus a client-side debounce). This fix requires a Pi update.

DX callsign dit/dah preview:
- The DX field now shows a live dit/dah (· −) preview below it, with font auto-scaling and a wider display to fit the callsign length.
- Double-tap a callsign in the live RX decode to load it into the DX field.

Pi API update (v3.31):
- api.py is unified at v3.31 across the Android-embedded, iOS-embedded, and FastAPI distributions, and the app-side Pi API version-mismatch check is updated to v3.31. Requires Admin -> Update Pi.

● What's New in v3.30 (compared to v3.28)

CW receive decoding overhaul:
- Rebuilt the receive decoder (Otsu adaptive thresholding, QSB fade-following, sub-frame edge timing, larger FFT) for much better weak-signal copy.
- Added automatic correction of garbled words to common Q-codes/abbreviations/RST using Morse-element similarity and a CW-specific language model (N-gram) plus QSO-template context (callsigns are never altered).
- Tuned the N-gram language model slightly stronger (codes matching the Morse table exactly are still trusted as-is; only garbled codes get context assistance).
- Added a dit/dah (· −) code line beneath the decoded text, color-coded by confidence; the run-together prosigns BK and SK now decode.

Display / UX:
- Removed the TX (sent) row from the main-screen CW decode panel (iOS/Android); the CW TX panel still echoes the sent text.
- Enlarged text on the CW / RTTY screens for readability.

Audio / stability:
- Capped received-audio latency at ~330 ms so it no longer accumulates during long sessions.
- Android: moved CW decoding onto a dedicated thread, eliminating audio dropouts during RX and fixing a bug where decoding stopped after returning from other screens.
- The Pi API stays at v3.27 — no Pi update is required for this version.

● What's New in v3.28 (compared to v3.27)

API alignment & fixes:
- iOS: fixed the FT8 PSKReporter ON/OFF toggle, which was not reaching the Pi. It now posts to the correct endpoint /ft8/pskreporter with your own call/grid (matching Android and the server).
- Removed an unused API call /radio/set_cw_base_freq sent on CW TX shift (Android/iOS). The server derives the base from the current VFO frequency at key-on, so behavior is unchanged.
- Reconciled the api.py endpoints across the Android-embedded, iOS-embedded, and FastAPI-distributed copies so every client path matches a server route.

Other:
- Updated the in-app manual and version strings to v3.28.
- The Pi API stays at v3.27 — no Pi update is required for this version.

● What's New in v3.27 (compared to v3.26)

Display theme:
- Added a Day/Night mode; long-press the theme-color button to switch between a light (day) and dark (night) appearance
- Unified the four palettes (OCEAN / AMBER / MONO / AQUA) from a single shared palette with day/night variants, so colors
  are consistent on every screen (shared with the M5Stack v2.20 and iOS palette definitions)

Memory (CI-V direct):
- Read a memory channel from the rig ("Read Rig Channel"): enter a channel number to import the rig's frequency and mode
  into a user memory
- Write a memory to the rig: write the selected memory's frequency and mode to the rig's current memory channel
- The VFO A/B toggle now works over CI-V direct

Improvements / fixes:
- The FREQ button now always shows "FREQ" (it no longer switches to "STEP" when the Step menu is selected)
- Added SOTA spot caching (checks the epoch per the SOTA API guidelines to avoid unnecessary re-fetches)
- Revised the default RX/TX sampling rate (higher quality)

Pi API update (v3.27):
- Tuned the Pi-side api.py RX-audio lowpass to 3400 Hz to prevent full-duplex howling at 8 kHz sampling
- Pi API unified at v3.27 across the Android-embedded, iOS-embedded, and FastAPI distributions (the create_api.sh embedded
  api.py is synced too). Requires Admin -> Update Pi

● What's New in v3.26 (compared to v3.25)

Band Scope / MEM SET:
- Added a "MEM SET" button to the Band Scope screen; tap it to open the memory panel (Preset / User / POTA / SOTA),
  and long-press to open the User tab directly

Bug fixes:
- Fixed a bug where the Display-Off (DispOff) setting was ignored and the screen turned off while the Band Scope was shown
- Fixed a bug where RTTY transmit ended almost immediately (Pi-side): during RTTY TX the SPK (receive audio) playback no
  longer keeps holding the playback device, aplay failures are detected, and leftover minimodem/sox processes are reliably
  terminated at session end

Pi API update (v3.26):
- Pi API unified at v3.26 across the Android-embedded, iOS-embedded, and FastAPI distributions. Requires Admin -> Update Pi

● What's New in v3.25 (compared to v3.24)

New feature — Band Scope:
- New "Band Scope" screen: a one-shot CAT sweep (any rig, via the Pi) plus a native ICOM CI-V scope (27 00)
- POTA/SOTA spots are overlaid on the scope; the per-band span is remembered
- The Pi adds a /radio/scope/sweep endpoint

SOTA / MEM SET:
- The SOTA tab is restored in MEM SET
- The SOTA spot valid-time (hours) is now adjustable on the RIG CONNECT screen

CW TX:
- A GL (grid) toggle appends "/grid" to the RST report (long-press to edit your own grid)
- Added an S-meter with ticks and a SPK button
- Selecting a CW memory in MEM SET fills the DX callsign
- Larger button text (Android)

Receive audio (SPK):
- About twice as loud with lower latency
- Recovers more reliably after keying, MEM SET, and brief Wi-Fi stalls (the watchdog no longer tears down a
  healthy live stream on a brief gap)

Bug fixes:
- Fixed a mode-change frequency shift on FT-991A-class rigs
- The displayed frequency is now preserved across RTTY enter/exit and memory recall (the Pi re-asserts the VFO
  after mode and verifies by read-back)

Logging / SOTA:
- The operating-location 6-digit grid auto-fills the FT8 grid and the log's My GL (ADIF MY_GRIDSQUARE, 6-digit for SOTA)
- The log "Location" auto-fills from the active operating session
- The SOTA chaser CSV supports S2S
- POTA/SOTA/callsign now auto-fill the LOG from MEM SET spots on all screens (Android)

Pi API update (v3.25):
- api.py is unified at v3.25 across the Android-embedded, iOS-embedded, and FastAPI distributions; the embedded
  api.py inside create_api.sh is synced too
- Updated the app-side Pi API version-mismatch check to v3.25
- Requires Admin -> Update Pi (a version-mismatch warning shows until the Pi is updated)

● What's New in v3.24 (compared to v3.23)

SOTA tab hidden in MEM SET (Android / iOS):
- Only the SOTA tab in MEM SET (the memory/spot panel) is temporarily hidden. SOTA logging (LOG QSO fields, upload, ADIF), FT8 SOTA, the SOTA location type and SP2ALART SOTA import all still work. POTA is unaffected; the tab will return in a future version

Bug fix — transient ⚠ right after connecting:
- Fixed the ⚠ (rig link lost) indicator briefly appearing above the frequency right after connecting (fixed in the
  Pi api.py). The Pi restarts rigctld on every connect, so rig_ok was false for a few seconds; the link is now
  treated as OK until the first valid reply from the rig (up to 20 s). A genuine loss of communication is still shown

Bug fix — FTX-1 built-in APRS modem:
- Fixed an issue where, after starting APRS, switching AP96->AP12 turned the rig's BEACON TYPE from AUTO to OFF, so
  APRS stopped transmitting (fixed in the Pi api.py)
- EX/FA set commands are now sent in order over rigctld's single persistent connection, using a no-reply form
  (W <cmd> 0), so rigctld no longer blocks ~2 s and auto-restarts (which lost the settings)
- BEACON TYPE is re-read on start and on the AP12 switch, and re-applied if it is not AUTO
- FTX-1 Main/Sub (FR/VS) and ATU (AC), and FT-991 BK-IN (BI) and ATU (AC), now use the same W <cmd> 0 method,
  eliminating CAT command reordering and the ~2 s stalls

FT8:
- CQ auto-QSO now replies to the earliest caller (smallest dt) when several stations answer in the same period
  (both the on-device and Pi-side decoders)
- FT8/FT4 transmit audio frequency is remembered per rig and per band (changing band restores the TX frequency last
  used on that band)

RTTY:
- Wider manual tuning range (+/-950 Hz). The AUTO follow maximum offset is now user-adjustable on the RIG CONNECT
  screen (50-950 Hz, default 500 Hz)
- The peak readout shows a tuning hint toward 2125 Hz (aligned / out of range / adjust +/-N Hz)
- During AUTO follow, peaks reset when no mark/space pair is detected, so it no longer chases a stale peak

Log improvements (Android):
- Fixed RTTY QSOs being logged as LSB; they are now logged as RTTY even when the rig is operated in USB/LSB (iOS already did this)
- You can now change the mode of a logged QSO from the log-list edit screen, reflected in the ADIF MODE field

Pi API update (v3.24):
- api.py is unified at v3.24 across the Android-embedded, iOS-embedded, and FastAPI distributions; the embedded
  api.py inside create_api.sh is synced too
- Requires Admin -> Update Pi (a version-mismatch warning shows until the Pi is updated)

● What's New in v3.23 (compared to v3.22)

iOS — RTTY over Raspberry Pi (minimodem):
- For Pi connections, RTTY TX/RX now runs through the Pi's minimodem (text AFSK/Baudot-modulated on the Pi with
  automatic PTT; RX audio streamed back), complementing the existing on-device software RTTY modem
- Faster TX->RX switchover after transmit

Android:
- Fixed a brief RX-audio dropout after CW keying — the receive-audio stream is no longer restarted while its
  connection is still alive (restarts only if the connection actually dropped), so audio resumes without a gap

Pi API update (v3.23):
- Added RTTY endpoints (/radio/rtty/tx, /radio/rtty/rx) using minimodem (GPL-3.0), auto-installed via apt on
  startup and after Update Pi
- Requires Admin -> Update Pi (a version-mismatch warning shows until updated)

● What's New in v3.21 (compared to v3.20)

QSO log:
- New QRA (name) field (ADIF NAME)
- The entry screen now preserves input when closed and restores it on reopen (draft), with a Clear button

FT8:
- Tapping a decoded row reliably opens QSO start (including CQ POTA)
- Frequency tap shows the band list; long-press opens memory (tap/long-press conflicts fixed)

FT8 / FT4 logging and integration:
- Logs the worked station's POTA/SOTA and your operating location
- eQSL and Smart Ham Log are sent automatically for FT8 auto-QSOs
- Smart Ham Log POTA/SOTA is written to the proper fields

Other:
- iCloud backup (iOS)
- POTA-hunted mark in MEMSET (Android)
- Fixed the RTTY "UR 599 BK" x2 preview

Improvement:
- App bundle locales limited to en/ja (fixes Google Play auto-translation failures)

● What's New in v3.20 (compared to v3.19)

RTTY receive rebuilt:
- Reworked into a continuous quadrature matched-filter demodulator with sub-sample timing recovery
  - More robust decoding under noise, off-nominal baud rates, and fractional sample rates
  - The RTTY spectrum display now zooms to the mark/space band to fill the screen width

Operating-location (POTA/SOTA) features:
- Register and manage an operating location (JCC/JGC + Maidenhead grid) via GPS or map
- Current-location map shows POTA (green) / SOTA (red) pins (inactive POTA parks are hidden)
- Operating sessions with UTC/local start and end times
- Operating-location selector on the FT8 / RTTY / CW transmit screens
- Per-park/summit bulk ADIF export

QSO log additions:
- QSL method field (JARL / hQSL / No / Card / 1-Way)
- Worked-station GL/QTH, My GL, and operating-place fields
- UTC / local time display toggle
- Cancel / Save buttons moved to the dialog header

External integration:
- Automatic eQSL upload per My-Call account (comment -> eQSL Remarks)
- Smart Ham Log (Cloudlog-compatible bridge) QSO upload with a connection test
- PSKReporter reception-report sending toggle
- QSO LIST shows eQSL / SHL sent status with bulk send

Other:
- My Call history dropdown added to the connect screen
- Settings and QSO-log backup/restore to a chosen folder (reinstall-resilient; secrets excluded)

Bug fix:
- Fixed the FTX-1 built-in APRS beacon not starting (BEACON TYPE was not switching to AUTO)

Note:
- PSKReporter sending requires updating the Pi (Admin -> Update Pi)

● What's New in v3.19 (compared to v3.18)

Fixed CW keying dropouts on transmit (Android / iOS):
- Fixed transmitted CW breaking up at the start and intermittently when the CW keyer is used together
  with Wifi_RIG (RX audio streaming). Each CW key event (ON/OFF) is now sent redundantly over UDP
  (5 times, ~4 ms apart); the server deduplicates by timestamp, so at least one copy is guaranteed to
  arrive while duplicates collapse harmlessly (same reliability design already used for the PTT OFF packet).

Rig-communication-lost warning (rig_ok):
- /radio/status now reports a rig_ok flag so the app can warn when the Pi answers but cannot reach the rig
  (via rigctld). Older api.py does not return this field, so update the Pi via "Update Pi".

Fixed network search (Pi auto-discovery) when the firewall is enabled:
- Added UDP 5001 (device discovery) to the ufw allow rules (LAN + WireGuard subnet). If your firewall is
  already configured, re-run WireGuard setup after updating the Pi to the latest api.py to apply the rule.

Pi API update (v3.19):
- Unified api.py across the Android bundle, the iOS bundle, and the FastAPI distribution at v3.19
- Updated the app-side Pi API version-mismatch check to v3.19

● What's New in v3.18 (compared to v3.17)

CW sidetone & connection stability (build 133):
- Fixed the first (occasionally second) element after an idle period sometimes not sounding (Android / iOS).
  An inaudible dither is emitted during silence so the audio amp stays awake; keying timing is unchanged.
- Hold a high-performance Wi-Fi lock while the CW keyer is connected (Android), preventing Wi-Fi power-save
  from dropping the link or losing the key-off (stuck transmit).
- Raspberry Pi setup now boots to console and starts a TigerVNC virtual desktop only on demand
  (auto-terminates after disconnect); desktop selectable (XFCE / PIXEL) on the Setup screen.
  Lower idle CPU - fixes audio dropouts / SYNC drops caused by a resident desktop.
- Improved Setup/Update reliability on slow devices (Pi Zero 2W): SSH keep-alive plus background
  desktop install to prevent timeouts.

Security hardening:
- Integrated ufw firewall setup into WireGuard configuration
  Auto-installs and enables ufw even on an unconfigured Pi. SSH (22) and WireGuard (51820/udp) are always
  allowed (to prevent lockout). Default deny incoming; app ports (8000/50000/8443/8889) are allowed only
  from the LAN subnet and the WireGuard subnet (10.0.0.0/24).
- Bound rigctld to loopback (127.0.0.1) to block unauthorized direct control from the LAN
- Added device-path validation (path traversal protection)

Bug fixes:
- Fixed FT-991 / FT-991A BK-IN (break-in) not turning OFF
  (The command "BK" does not exist on the FT-991; switched to the official "BI": BI0;=OFF / BI1;=ON)

Improvements:
- Changed the default WireGuard config filename to WG_Raspi.conf

Pi API update (v3.18):
- API version updated to 3.18
- start_rigctld adds -T 127.0.0.1; _validate_dev_name validates device names
- FT-991 (model 1035) sets/reads BK-IN via raw CAT "BI"
- WireGuard Setup (app GUI / setup_wireguard.sh) installs and enables ufw

● What's New in v3.17 (compared to v3.16)

New features:
- WireGuard setup now automatically configures the API Key on the Pi (mandatory, improved security)
  The key is stored securely on the device (EncryptedSharedPreferences)
- FT8 screen now shows an alert when mfsk-decode is not yet built, with step-by-step instructions
- Setup Pi now instructs users to run "Update Pi" afterward for mfsk-decode build (10–20 min)

Bug fixes:
- Fixed mfsk-decode build failure after Update Pi / Setup Pi
  ("rustup could not choose a version" error resolved by running rustup toolchain install)
- Fixed Setup Pi (SSH) using outdated files from GitHub; now transfers files from app bundle via SFTP
- Fixed FT8 decode stopping after api.py restart (SSE reconnect now calls ft8Start automatically)
- WireGuard Setup: added mandatory API Key field; removed unnecessary ufw toggle

Pi API update (v3.17):
- API version updated to 3.17
- Added /admin/set_api_key endpoint
- mfsk-decode build worker: improved rustup toolchain handling

● What's New in v3.16 (compared to v3.15)

Raspberry Pi one-tap setup (SETUP screen):
- Added "SETUP Pi" button on the connection settings screen
- Enter the Pi's IP address, SSH username, and password — one tap installs FastAPI, Hamlib, Direwolf,
  and mfsk-decode on a freshly installed Raspberry Pi OS (~5–10 minutes)
- Works with any SSH username (not limited to "pi")
- After setup, mfsk-decode background build is triggered automatically (monitor progress in the Admin screen)

Pi API:
- No changes from v3.15

● What's New in v3.15 (compared to v3.14)

FT8 improvements:
- Auto-reset QSO state when qso_done event is missed during SSE stream disconnect (60-second watchdog)
- SSE reconnect delay reduced from 3 s to 1.5 s
- All decoded messages are automatically saved to ~/ALL.TXT (WSJT-X compatible format)
- Long-press the LOG button → dialog shows last 500 lines with Share and Clear options

RTTY improvements:
- Added PO (TX power output) and ALC meter display
- Added TX power +5% / -5% buttons (with live reading)
- TX gain slider range expanded from 10–100% to 1–100%
- Extended RST buttons (519 / 529 / 539 / 549)
- Added "73 DE [CALLSIGN] K" CQ button
- All TX text is now automatically prefixed with "RTRT " (RTTY identification)
- Added ×1/×2/×3 call-repeat selector to CQ and ANS panels
- Removed non-functional POTA/JCC toggle buttons from CQ and ANS panels

CW TX dialog:
- Wrapped in ScrollView for small-screen compatibility

About screen:
- Added mfsk-core version display (v0.13.1)

Pi API update (v3.15):
- api.py updated to v3.15 (tap "Update" → "Update Pi" to update)
  - mfsk-core updated to v0.13.1 (from v0.13.0)
  - /admin/version now returns mfsk_version field
  - Added /ft8/all_txt endpoint (GET to retrieve, DELETE to clear)

● What's New in v3.14 (compared to v3.13)

RTTY usability improvements:
- Command button color scheme unified with CW TX screen (TX macros: dark purple, CQ REPEAT/TX: dark green, STOP: red)
- Long-press any command button to fill the TX text field for editing before sending with TX or TX×2
- TX gain adjustment button added (10–100%, seekbar)
- FT-991A per-band carrier frequency calibration added (HF / 50 / 144 / 430 MHz independently adjustable)

Pi API:
- No Pi API changes from v3.13. "Update Pi" is not required.

● What's New in v3.13 (compared to v3.12)

New feature — QSO Log:
- Log contacts directly in the app: callsign, RST sent/received, band, mode, frequency, date/time
- POTA / SOTA reference fields for both your station and the other station
- ADIF export — share selected QSOs or the full log as an .adi file
- Edit previously logged QSOs

Bug fixes:
- Fixed Pi API version mismatch display: the "Pi API version mismatch" warning in the About
  screen was incorrectly showing "3.12 is required" — now correctly shows "3.13"

Pi API update (v3.13):
- api.py updated to v3.13 (tap "Update" → "Update Pi" to update; takes a few minutes)
  - FT8 decode depth default changed 3 (deep) → 1 (fast) for better speed/accuracy balance
  - mfsk-decode updated to mfsk-core v0.13.0 (improved FT8/FT4 decode accuracy)
  - PTT audio transmission now gracefully handles BrokenPipeError (prevents crash)
  - setup_fastapi_radio.sh improvements: libncurses-dev, rpath, venv repair, Direwolf auto-detection

● What's New in v3.12 (compared to v3.11)

RTTY receive tuning overhaul:
- The scrolling waterfall is replaced by a bar graph of the current frame's signal
  strength, so the Mark/Space positions are visible at a glance
- Auto-tune now tracks the Mark/Space tones with hysteresis and falls back to the
  standard tones (2125/2295 Hz) when the signal disappears
- FIX mode: long-press the Tune button to stop auto-tune; tap the spectrum to move the
  decode position
- RX level indicator added

RTTY transmit:
- TX path is now chosen automatically (AFSK audio through the Pi). The serial FSK
  options were removed from the UI because they competed with the CAT port and took
  rig control down
- TX dial offset (Mark tone, plus the FT-991A's 1000 Hz DATA SHIFT) is applied
  automatically so the signal lands on the displayed frequency
- Transmission is refused while the dial frequency is unknown (e.g. after a link loss)
- RTTY is disabled in direct CI-V mode (both RX and TX depend on the Pi's audio path)

Connection stability:
- Detects the "frequency stuck at 0" state left behind by a FastAPI restart on the Pi
  and re-opens the rig automatically
- Leaving the RTTY screen no longer stops the Pi RX audio stream (it was cutting audio
  for other clients connected to the same Pi)

Other:
- FT8 screen applies/clears the FT8-specific ALSA device setting on enter/leave
- Fixed "Update Hamlib" completion detection (it waited the full 60 minutes and
  reported a timeout even after a successful build)

Pi API update:
- api.py updated to v3.12 (tap "Update" → "Update Pi" to update your Pi; takes a few minutes)
  - Rig and audio device selections are persisted so the Pi recovers automatically
    after a FastAPI restart
  - RX audio chain gain reduced from +20 dB to +6 dB (removes clipping, improves RTTY decoding)
  - FT8 capture is no longer torn down on reconnect when already streaming at the
    requested rate (fixes audio dropouts)
  - New diagnostics endpoint /admin/amixer (/radio/rtty_fsk_tx is experimental and
    not used by the app)
  - mfsk-decode updated to mfsk-core v0.12.0

● What's New in v3.11 (compared to v3.10)
- Version alignment with the iOS release
- Further improved CW TX frequency shift accuracy

● What's New in v3.10 (compared to v2.60)

MEM SET / SP2ALERT → FT8 screen navigation improvements:
- Fixed: when selecting an FT8/FT4 entry from MEM SET or an SP2ALERT spot, the app
  now navigates to the FT8 screen and correctly sets FT8 or FT4 mode
  (previously, the FT8/FT4 toggle was not applied on navigation)
- Fixed: switching bands from MEM SET while already on the FT8 screen now
  immediately updates the FT8/FT4 mode within the screen

UI fix:
- MEM SET button text size unified to match other buttons

Requirement update:
- minSdkVersion updated 21 → 24 (Android 7.0 Nougat or later)

Pi API update:
- api.py updated to v3.10 (tap "Update Pi" to update your Pi)
  - Improved FT4 TX period detection
  - pkill direwolf on crash for better Direwolf stability
  - Added aplay crash detection and auto-restart

● What's New in v2.60 (compared to v2.51)

BT CI-V Bluetooth audio (Android):
- RX audio from IC-705/IC-9700 connected over Bluetooth now plays through the phone
  speaker (via Bluetooth SCO) — fully wireless RX audio without a Raspberry Pi

CW BLE key:
- BLE connection stability improvements

Pi API update:
- API_VERSION updated to "2.60" (Pi-side update required — tap "Update Pi")

● What's New in v2.51 (compared to v2.50)

SP2ALART integration (Android):
- Tapping a POTA/SOTA spot notification banner in SP2ALART opens Wifi RIG CTRL with
  the spot's frequency and mode automatically pre-set (via Sp2alertReceiver broadcast)

Pi-side script update (create_api.sh):
- DireWolf ADEVICE now read from ALSA_CAPTURE in .env instead of hardcoded plughw:0,0
  (Fixes DireWolf audio device setup on systems with non-standard device names)
- mawk compatibility fix: Pi setup now completes correctly on systems using mawk
- API_VERSION updated to "2.51" (Pi-side update required — tap "Update Pi")

● What's New in v2.50 (compared to v2.34)

Pi-side script changes (api.py / create_api.sh):
- Added PTT-OFF watchdog for rigs that ignore PTT-OFF during output ramp-up (e.g. FTX-1F)
  - Background thread retries T 0 every second for up to 20 seconds until the rig confirms OFF
  - If rigctld restarts during this period, two consecutive "0" responses are required before
    declaring OFF (prevents false positives from a freshly restarted rigctld)
  - Immediately aborted if CW / APRS / FT8 transmission takes over (no interference)
- Added exclusive lock for rigctld restart to prevent race conditions when PTT is toggled rapidly
- WebFT8 version now included in /radio/status response
- webft8 server restart now supports systemd with direct-launch fallback
- Hamlib per-model stop bits configuration (FTX-1 works with default radio settings for CAT PTT)
- USB audio device auto-detection for ALSA_CAPTURE / ALSA_PLAYBACK
  - Initial setup: interactive selection when multiple devices found, auto when only one
  - Update Pi: fully automatic (headless-friendly)
- API_VERSION updated to "2.50"

App changes:
- Pi API version check updated to "2.50" (run "Update Pi" to update your Pi)

● What's New in v2.34 (compared to v2.33)

Bug fixes:
- Fixed WebFT8 version retrieval failure in the About screen (Android & iOS)
  - After running "Update Pi" from the iOS app, both Android and iOS could no longer
    retrieve the WebFT8 version; this has been fixed
  - Android: removed certificate pinning for HTTPS connection; now uses cached IP directly
  - create_api.sh: added /server_version endpoint to the embedded server.py
    (version now retrievable immediately after Update Pi)

Pi-side script changes:
- create_api.sh: embedded server.py now includes /server_version endpoint (_VERSION = "2.34")
- create_api.sh: embedded api.py API_VERSION updated to "2.34"

● What's New in v2.33 (compared to v2.32)

Bug fixes:
- Fixed "stuck at Loading WASM" in the WebFT8 screen after a webft8 update
  - Added missing wav-save.js to the create_api.sh download list
  - server_webft8.py now auto-downloads the latest JS files from GitHub on every webft8 startup

- Fixed USB CW keyer sidetone delay (Android)
  - The USB read thread was blocked by Pi UDP SYNC round-trips (up to 300 ms), causing
    key-state processing to be delayed and sidetone to lag behind the actual key press
  - Added a dedicated SYNC forwarder thread (CwUsb-SyncFwd) to decouple USB read
    from Pi communication (CwUsbService.kt)

New features:
- Added "Update WebFT8" button (orange) to the Update screen
  - Deploys server_webft8.py instantly without rebooting the Pi
- "Update Pi" now automatically triggers "Update WebFT8" afterward

Pi-side script changes:
- create_api.sh: added wav-save.js to webft8 file download list
- server_webft8.py: auto-refresh JS files from GitHub on startup; SW.ready timeout patch; sw.js skipWaiting patch

● What's New in v2.32 (compared to v2.31)

New features (CI-V direct connection):
- Repeater settings support added
  - Set CTCSS tone mode (None / Tone / TSQL) and tone frequency
  - Set offset direction (+/-) and offset frequency
    Presets: 100 kHz / 600 kHz / 1 MHz / 1.6 MHz / 5 MHz / 7.6 MHz
    Custom input also supported
  - While transmitting (PTT ON), the frequency display shows the actual
    TX frequency (RX frequency ± repeater offset)
  - Settings are saved across app restarts

Note:
- No Pi-side script changes (same as v2.30)

● What's New in v2.31 (compared to v2.30)

New features:
- P/W/S button: POW, WIDTH, and SQL merged into one button
  - Tap to cycle Power → Width → SQL → deselect
  - Selected item shown on second line of button
- MEM band memory panel added
  - Preset memories (common frequencies 160m–70cm, read-only)
    · Added 70cm CW (430.050 MHz) and 70cm SSB (430.100 MHz) presets
    · Presets displayed in per-band sections (160m / 80m / … / 70cm)
  - User memories (store/edit/delete frequency + mode + step freely)
    · User memories shown at the top of the list
    · Mode selection changed from text input to dropdown
      (LSB / USB / CW / CWR / AM / FM / C4FM / DV / RTTY / PSK)
    · Memory name is now required (cannot save with blank name)
  - Shared across all profiles regardless of connected rig
  - Short-press MEM → recall, Long-press → manage (add / edit / delete)

Changed:
- PTT type default changed to CAT (RIG)

Note:
- No Pi-side script changes (same as v2.30)

● What's New in v2.30 (compared to v2.20)

Pi-side API update:
- Mode list is now detected dynamically per connected rig (api.py)
  - Previously, /radio/modes and /radio/caps returned a fixed generic list
    (LSB/USB/CW etc.), making it impossible to select rig-specific digital
    modes such as C4FM (FT-991) or D-STAR (IC-705)
  - v2.30 runs dump_caps at connect time to auto-detect the supported mode
    list and reflects it in the Mode selector
  - Pi-side update required (use "Update" → "Update Pi" in the app)

New features:
- Color theme selector added to main control screen
  - A button next to the TX indicator cycles through OCEAN / AMBER / MONO /
    AQUA themes; selected theme is saved across restarts
- FM button now dynamically includes digital modes (C4FM, FMN, FM-D, D-STAR)
  when they appear in the dump_caps mode list for the connected rig

Improvements:
- Profile auto-save on connect
  - Active profile is now automatically saved when the connect button is tapped
    or when a rig is opened, eliminating the need to manually save the profile
    after changing connection settings
- APRS stability improvements (rig modem AP96/AP12 reliability)
  - APRS settings are now re-sent to the server every 30 seconds to prevent
    server/app settings from drifting out of sync
  - Added heartbeat transmission while AP96/AP12 is running; prevents the Pi
    watchdog from stopping the beacon (v2.20 would stop beacon after ~15 s)
  - APRS Settings OK button now automatically stops a running beacon when
    APRS Enabled is turned OFF or TX Method is changed

Bug fixes:
- Fixed CI-V direct mode sending USB instead of D-STAR when D-STAR is selected
  (CivTcpService.kt setMode() was missing the D-STAR → 0x17 mapping)

● What's New in v2.20 (compared to v2.18)

New features:
- Added APRS rig modem mode (CAT control of the built-in APRS modem on rigs such as FTX-1)
  - New "TX Method" toggle in APRS settings screen (DireWolf / Rig Modem)
  - In Rig Modem mode: APRS button cycles OFF → AP96 (9600 baud) → AP12 (1200 baud) → OFF
  - Configurable modem select (AUTO / MAIN / SUB) and frequency/baud for each preset

Bug fixes:
- Fixed East longitude displayed as West in APRS Mic-E received packets
  (Workaround for FTX-1 firmware bug: D6 encoded as plain digit instead of P-Y range)
- Fixed symbol corruption in APRS Mic-E received packets (corrected byte offsets)

● What's New in v2.18 (compared to v2.17)
- versionCode increment for Google Play release alignment
  - No changes to Pi-side scripts (same as v2.17)

● What's New in v2.17 (compared to v2.16)

Bug fixes & improvements:
- Improved IC-705 Wi-Fi CI-V connection reliability
  - Uses ephemeral ports (0) to generate a fresh ctrlMyId on each connection
  - Resolves issue where IC-705 reused stale sessions (matches iOS behavior)
  - Connection continues if civRemoteId was learned from pings even when IAH was not received

- Fixed panel buttons showing only the top row (4 buttons) when returning from PiP (minimize) mode
  - Moved requestLayout() inside post{} in onPictureInPictureModeChanged so the GridLayout
    remeasures only after the window has fully restored to its normal size
  - No changes to Pi-side scripts (same as v2.16)

● What's New in v2.16 (compared to v2.15)

Bug fixes:
- Removed [TEST] label from "USE CI-V (IC-705 etc.)" in RIG CONNECT screen
  (CI-V feature is now treated as a released feature)
  - No changes to Pi-side scripts (same as v2.15)

● What's New in v2.15 (compared to v2.14)

Bug fixes:
- Removed "(FT8)" label from My Callsign field in CI-V connect screen
  (FT8 is not available in CI-V mode — label changed to "My Callsign")
  - No changes to Pi-side scripts (same as v2.14)

● What's New in v2.14 (compared to v2.13)

New features:
- Direct Wifi CI-V connection support for IC-705 / IC-9700 (no Raspberry Pi required)
  - Toggle between Pi mode and direct CI-V mode with the "USE CI-V" switch in RIG CONNECT
  - Configure CI-V port (default 50001) and CI-V address (IC-705: 0xA4)
  - Supported: frequency, mode, S-meter, PTT, RF power, squelch, BK-IN
  - Pi-mode only: audio streaming, CW text TX, FT8, APRS
  - No changes to Pi-side scripts (same as v2.13)

● What's New in v2.13 (compared to v2.12)

Improvements:
- CW sidetone cut-off timing improved (matches iOS response)
  - AudioTrack buffer reduced from ~2 seconds → ~200ms

New features:
- Picture-in-Picture (PiP) support
  - Auto-enter PiP when transmitting or keying CW and pressing the home button
  - On Android 12+: automatic via setAutoEnterEnabled

Bug fixes & improvements:
- Full edge-to-edge display support (Google Play policy compliance)
  - enableEdgeToEdge() + WindowInsetsCompat handles system bar insets
  - Deprecated APIs setStatusBarColor / setNavigationBarColor removed
- Fixed layout issue (1-row display) when connecting USB CW keyer
  - suppressPip flag prevents PiP entry during USB permission dialog
- App icon added to splash screen
- Fixed "+ New" button being partially hidden
- No changes to Pi-side scripts (same as v2.12)

● What's New in v2.12 (compared to v2.11)

New features:
- Hamlib 4.7.2 support added
  - Hamlib 4.7.x is not available via apt; source build is now supported
  - Installed to ~/.local/bin/rigctld (no sudo required; built with RPATH)
  - Install via the app's "Update" → "Update Hamlib" button (30–60 min on Pi Zero)
  - rigctld uses ~/.local/bin/rigctld (4.7.2) preferentially; falls back to system version if not present

- New "Update" screen (UI reorganization)
  - Update Pi, Update Hamlib, Pi Log, and Hamlib Log consolidated into one screen
  - Log area (green monospace) shows build progress in real time
  - Reload button for manual refresh
  - RIG CONNECT screen simplified to 6 buttons (2 rows × 3 columns)

- About screen now displays Pi API version and Hamlib version
  - Shows FastAPI version and rigctld version of the connected Pi

Bug fixes:
- Fixed webFT8 frequency change bug when editing Rig→TX / RX fields
  - Occurred in landscape orientation only
  - Cause: DOM change event listener was misinterpreting audio offset values as radio frequencies
  - localStorage.setItem-based frequency sync continues to work correctly

- WID (filter width), POW (TX power), and SQL (squelch) are now adjustable with ◀▶ buttons
  - WID ±100 Hz, POW ±1%, SQL ±1% per button press
  - Tap WID / POW / SQL button to select it, then use ◀▶ to adjust

- Fixed "Pi API version mismatch" shown after Update Pi
  - The app's expected-version constant was still set to v2.11, causing a false mismatch after update

● What's New in v2.11 (compared to v2.10)

New features:
- BLE CW keyer support added (DualKey-BLE / RemoteKeyer-BLE)
  - Connect DualKey-BLE (M5AtomS3) or RemoteKeyer-BLE to Android wirelessly via BLE (Bluetooth LE)
  - Uses Nordic UART Service (NUS) protocol
  - After pairing in Android Bluetooth settings, tap the BT button to auto-detect and connect
  - DualKey-BLE USB CDC / BLE auto-switching
    · Power-on window (10 sec): left paddle (DAH) → USB CDC mode,
                                 right paddle (DIT) → BLE mode (default)
    · While in BLE mode: USB app data received → auto-restart into USB CDC mode
    · While in USB CDC mode: USB disconnected → auto-restart into BLE mode

Improvements:
- CW connection status display improved
  - BLE connected: shows "BLE" in green
  - Disconnected: shows "BLE" in grey

● What's New in v2.10 (compared to v2.09)

Bug fixes & improvements:
- Enhanced Noise Reduction (NR) with 5 levels (unified to afftdn-based)
  - Level 1 (Light)   : afftdn=nf=-30:nr=15
  - Level 2 (Medium)  : afftdn=nf=-25:nr=20
  - Level 3 (Strong)  : afftdn=nf=-20:nr=25:tn=1
  - Level 4 (Stronger): afftdn=nf=-20:nr=33:tn=1
  - Level 5 (Max)     : afftdn=nf=-20:nr=40:tn=1
  - Long-press SQL button to cycle 0→1→2→3→4→5→0
  - NR settings now synced to dual-server (apiPort / audioPort)

- Improved Update Pi button reliability
  - sudoers now generated with actual runtime username (fixed whoami bug during sudo)
  - Fallback restart wait extended 3s → 15s (Pi Zero support)
  - Fallback now also restarts fastapi-audio (port 50000)

● What's New in v2.09 (compared to v2.08)

Bug fixes & improvements:
- CW decoder accuracy improvements (RX main screen & TX CW panel)
  - dit/dah boundary threshold improved (×2 → ×1.8): reduced dah misdetection
  - Inter-character gap threshold relaxed (×2 → ×2.5): reduced false character splits
  - ditWins convergence slowed for better tolerance of rapid speed changes
  - Energy calculation expanded from 3-bin to 5-bin total (improved SNR for weak signals)
  - Noise floor estimation changed from 30th → 20th percentile (improved interference tolerance)
  - TX side: ditMs lower limit changed 15ms → 20ms (prevents false counts)

● What's New in v2.08 (compared to v2.07)

Bug fixes & improvements:
- Fixed CW TX start lag (USB serial connection)
  - open_radio now saves effective PTT type (RIG) to current_ptt_type
  - Eliminated rigctld restart on every CW TX for ttyACM/ttyUSB (was causing 0–7s lag)

- CW TX panel UI improvements
  - Enlarged buttons, layout now fits in one screen
  - Landscape mode: 2-column layout

● What's New in v2.07 (compared to v2.06)

Bug fixes & improvements:
- USB serial PTT auto-optimization (IC-705 USB enhancement)
  - Auto-switch PTT from RTS → CAT (CI-V) for ttyACM/ttyUSB devices
  - Avoids IC-705 USB audio reset issue

- PTT forced release after rigctld start
  - Prevents accidental TX during rigctld restart

- Banned rigctld restart during TX
  - Fixed: DTR would be cut during CW/voice transmission causing transmission drop

- PTT type display changed "RIG" → "CAT" (UI unification)

- CW CQ repeat UI improved

● What's New in v2.06 (compared to v2.05)

Bug fixes & improvements:
- Fixed CW USB (DualKey) sync behavior when Pi is not connected
  - Keying timing is now calculated correctly even without Pi present

● What's New in v2.05 (compared to v2.04)

Bug fixes & improvements:
- Fixed CW TX being cut off mid-transmission
  - Removed set_morse_code_speed (K command) which was blocking rigctld for 2+ seconds
  - IC-7300 / IC-705 internal keyer manages PTT automatically; CAT PTT not needed

- Added CW TX end mode selection
  - Time-prediction mode (default): for IC-7300 / IC-705 internal keyer
  - PTT polling mode: for rigs with CAT PTT support (FT-991, etc.)
  - Toggle with "TX end: PTT poll" switch in CW TX panel

- Reduced CW TX start delay (600ms → 100ms)

- Fixed S-meter always showing S9 with IC-705

- Improved Update Pi button
  - One-tap update if Pi is already running v2.03 or later
  - No longer depends on Pi username (pi / pizero / etc.)

FastAPI update (via Update Pi button):
- CW TX end mode selection (ptt_poll parameter)
- BK-IN status auto-polling every 15 seconds
- Path handling generalized (username-independent)

● What's New in v2.04 (compared to v2.03)

Bug fixes & improvements:
- Fixed BK-IN status always showing OFF in CW mode
  - Added SBKIN / FBKIN polling in FastAPI poll_signal() (15-second interval)
  - Polling skipped during TX (IC-7300 PA relay protection)
  - Auto-detects semi break-in (SBKIN) then full break-in (FBKIN)

- Improved Update Pi button reliability
  - Added retry logic for api.py resend after create_api.sh (up to 5 x 5s)
  - Resend failure now reported to user (was silently ignored before)
  - Fixed misleading success message

FastAPI update (Update Pi button or re-run create_api.sh):
- Added CW-mode BK-IN auto-polling to poll_signal()

● What's New in v2.03 (compared to v2.02)

New features:
- FT8/FT4 decode (webft8-based), multi-profile support

Improvements:
- Sync Time button, SSL cert pinning, ALSA device separation

FastAPI (re-run create_api.sh):
- webft8 HTTPS server, improved time sync, home directory generalized
- API version 2.03

● What's New in v2.02 (compared to v2.01)

New features:
- CW TX panel added
  - Preset buttons: CQ / CALL K / AGN / UR 5NN BK
  - WPM slider (5–60 WPM, SeekBar)
  - Free text input (automatically shows English keyboard)
  - CW mode: sends morse via Hamlib keyer
  - FM-CW mode: streams PCM tone to Raspberry Pi
    Note: FM-CW has ~0.5–1 second latency due to audio buffering

Improvements & fixes:
- CW/CWR mode now automatically sets filter width to 500 Hz
- POW UP/DOWN now uses 1% steps (was 5%)
- Removed "%" from step labels in PWR/SQL dialogs
- All in-app messages translated to English

FastAPI update (re-run create_api.sh required):
- Added CW morse TX API (/cw/send_morse / /cw/stop_morse / /cw/morse_status)
- Added Break-in API (/radio/setbkin / /radio/getbkin)
- Added time sync API (/time)
- Added FT8 audio device API (/radio/audio_device_ft8)
- Added cw_bridge.py remote update (/admin/update_cw_bridge)
- APRS beacon now uses symbol/comment/destination from config
- Fixed APRS PTT control to use rigctld via PTT RIG 2 (resolves "cannot transmit" issue)
- Extended APRS KISS port wait timeout to handle Pi Zero startup time
- Suppressed PTT watchdog during APRS TX (resolves TX being cut off mid-packet)
- Made /aprs_config and /aprs_start non-blocking (fixes Android HTTP timeout)

● What's New in v2.01 (for reference)
- FT8/FT4 feature redesigned with WebView-based UI (requires port 8443 on Raspberry Pi)
- Please re-run create_api.sh on the Raspberry Pi side

● v2.00 Features (added from v1.50)
- FT8/FT4 receive decode and transmit (experimental feature)
- Selectable audio stream sampling rate (8k–48kHz)
- Filter width control

● v1.50 Features (no changes)
- Multi-channel CW decoder (long-press SPK button to show/hide decode panel)
  - Up to 5 simultaneous stations (TX row + RX rows ×5)
  - Strongest signal always shown in yellow (RX0), auto-promoted
  - Frequency drift tracking ±125 Hz (prevents duplicate channels)
  - Automatic merging of duplicate channels for the same frequency
  - Accurate decoding above 20 WPM
  - VPN latency support: audio bursts exceeding 2 seconds are skipped

● v1.40 Features (no changes)
- USB CW relay mode (M5ATOM Lite / M5ATOM S3 Lite connected directly to Android via USB)
  - CW mode: relays key state to Raspberry Pi /cw/key
  - Non-CW mode (FM, etc.): streams CW audio tone to /radio/audio_tx
  - Android sidetone playback (low latency, ON/OFF setting remembered)
  - CW VPN buffer setting (key signal delay compensation)
  - FM-CW PTT delay setting (prevents beginning cutoff on VPN; separate from CW delay)

● Features
- Real-time display of receive frequency, mode, and signal strength
- Change frequency, mode, power, squelch, and filter width
- Play received audio through the smartphone speaker (SPK)
- PTT ON/OFF and audio transmission (send microphone audio to the radio)
- WiFi PTT (PTT control via external devices such as M5Atom)
- USB CW relay (connect M5ATOM / DualKey directly to Android to relay CW key signals)
- BLE CW relay (connect DualKey-BLE or RemoteKeyer-BLE to Android via BLE to relay CW key signals)
- FT8/FT4 receive decode and transmit (WebView-based)
- APRS beacon transmission (via DireWolf or rig built-in modem AP96/AP12, with smartphone GPS support)
- APRS received station list with distance and bearing (Mic-E format supported)
- Multiple profile support (switch between connection targets)
- API Key authentication support
- Remote access via WireGuard VPN
- QSO log (QSL method, worked-station/My GL, operating place, ADIF export)
- Operating-location (POTA/SOTA) management, operating sessions, per-park/summit bulk ADIF export
- Automatic eQSL upload, Smart Ham Log (Cloudlog-compatible) QSO upload, PSKReporter reception-report sending
- Settings and QSO-log backup/restore to a chosen folder

● Requirements
- Android smartphone (Android 7.0 / API 24 or later)
- Raspberry Pi Zero 2W (already set up)
- Wi-Fi environment

For USB CW relay:
- M5ATOM Lite or M5ATOM S3 Lite (with Wifi_Rig_CW Ver1.40 firmware)
- OTG-compatible USB cable

For BLE CW relay (DualKey-BLE / RemoteKeyer-BLE):
- DualKey-BLE: M5AtomS3 (AtomS3) with Wifi_Rig_CW_DUALKEY Ver1.43 firmware
- RemoteKeyer-BLE: M5Stack Core etc. with Remotekeyer_M5Stack_Server Ver1.43 firmware
- Pair in Android Bluetooth settings (no OTG cable required)

● Installation
Install it from Google Play:
https://play.google.com/store/apps/details?id=com.ji1ore.wifi_rig_ctrl

To install from the APK instead, download Wifi_RIG_CTRL_v5.06.apk from the folder below,
enable "Install unknown apps" in Android settings, and tap the APK to install.
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.06/M5CoreHamCAT_Android
(Since v4.23 the app bundles DeepCW, so the APK is about 60 MB.)

Source code is published as Wifi_RIG_CTRL_Android_v5.06_src.zip in the following folder:
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.06/M5CoreHamCAT_Android
(unzip and open in Android Studio to build).
The zip also bundles the core sources of ft8_lib (kgoba/ft8_lib, MIT license) and kissfft (BSD-3-Clause) used by the JNI module. As of v3.32, the GPL-3.0 mfsk-core has been removed from the app itself and on-device FT8/FT4 is unified on ft8_lib (mfsk-core is used only server-side on the Raspberry Pi).

● Raspberry Pi Setup
Follow the same setup procedure as for the M5Core version.
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.06/RaspberryPiSetup

Upgrading from v2.03 or later: use the "Update" → "Update Pi" button in the app
Hamlib 4.7.2 (added in v2.12): use the "Update" → "Update Hamlib" button in the app
Upgrading from v2.02 or earlier: first-time manual scp required
  scp api.py <username>@raspizero:~/fastapi/api.py
  ssh <username>@raspizero "sudo systemctl restart fastapi"

● Remote Access from Outside Home (WireGuard VPN)
If connecting from outside your home network (e.g., via mobile data), WireGuard setup is required.
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.02/WireGuard
(v3.19 adds a ufw allow rule for UDP 5001, used for device discovery. If ufw is already configured,
 re-run WireGuard setup after updating the Pi to the latest api.py.)

⑦ iOS Version (WifiRigCTRL for iOS v5.06)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
An iPhone/iPad app that offers the same kind of remote rig control as the M5CoreS3SE,
with source published on GitHub since v2.17 (latest: v5.06).
As with the Android app, no M5Core / Module Audio / Unit Encoder hardware is required.
Raspberry Pi setup is identical to the M5Core and Android versions.

● App Store status
Available on the App Store: https://apps.apple.com/jp/app/wifi-rig-ctrl/id6788414941
You can also build it from source with Xcode (see "Build" below).

● What's New in v5.06 (compared to v5.05)
- CW auto reply (HUNT): calls about 0.5 s after "CQ ... K", "TU DE <call> K" or "PSE K". With stations that work callers back to back, it used to wait for silence and miss its turn
- CW auto reply (HUNT): finds the CQ or opening and the DX call even when words run together ("CQPOTADEJA1ABC") or a call is split up ("JA1A BC /2")
- CW auto reply (HUNT): if another station has already started calling after the CQ, it waits for the next opening instead of transmitting on top
- CW auto reply (HUNT): also tells stations apart by pitch. It remembers the pitch of the DX station when they send their own call, and treats signals 8 Hz or more away as other stations. Stations calling on exactly the same pitch are still judged by the text
- CW auto reply: uses both the DSP and DeepCW copy to judge replies and reports. In RUN, contacts between other stations are less often mistaken for a reply to you
- CW TX screen: long-press a send button (CQ, UR, TU and so on) to edit its text. When POTA or JCC is ON but the number is empty, the screen tells you
- SSTV: CW decode (DEC) is turned OFF automatically. Leaving it ON could interrupt transmission
- SSTV (via the Pi): fixed transmissions that could break up, reception that seemed stuck at 99%, and the processing of received Robot36 and Martin images
- Receive audio via the Pi could drop for about 7 seconds. The Pi's Wi-Fi watchdog reconnected a working link after a single missed reply from the router (fixed by Update Pi)
- The Pi API is now 5.06. After updating the app, run Admin -> Update Pi (needed for the receive audio and SSTV fixes; Update Hamlib is not needed). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21

● What's New in v5.05 (compared to v5.04)
- CW auto reply (HUNT): no longer calls while the DX station is working someone else. It used to cut in after hearing a closing such as "73". It calls on "DE <call> K", "QRZ?" or "CQ", or when the frequency stays quiet after a closing
- CW auto reply (HUNT): shows who the reply seems to be for (you, another station, or unsure), with FOR ME / NOT ME buttons to correct it. NOT ME also stops a transmission in progress and goes back to waiting
- CW auto reply (HUNT): a callsign run together with DE (such as "TU DEJA1ABC K") is recognised as an opening
- CW auto reply (HUNT): a reply with your call slightly garbled and the report run together is accepted without asking again. Replies to other stations whose call and report run together are less often mistaken for yours
- CW auto reply (HUNT): a clear opening or a clear report to you is answered without waiting for DeepCW
- Fixed crashes that could occur when going back while APRS settings were being sent, or when tapping repeatedly on the FT8 or profile screen
- The Pi API stays at 5.04. If you already ran Update Pi for v5.04, you do not need to run it again. Otherwise run Admin -> Update Pi after updating the app

● What's New in v5.04 (compared to v5.03)
- NR (noise reduction) now controls the rig's own NR: ON/OFF and level (0-15 on Icom and the FT-991, 1-10 on the FTX-1). Changes made on the rig are shown too, and it also works over direct CI-V. The former 1-5 NR processed on the Pi has been removed
- NR turns off automatically on the FT8/FT4 and RTTY screens and is restored when you close them. It is no longer turned off in FM and D-STAR
- NR on the FTX-1 and FT-991 has not been tested on a real rig yet
- CW auto reply: added FIX CALL, so you can correct the other station's call yourself (correct and resend / correct only / correct the last log entry). Type it or pick one of the calls on screen
- CW auto reply (HUNT): when the other station closes with "73 TU EE" or similar, it now answers "TU 73 E E". It stays silent if they have already moved on
- CW auto reply: the wait before replying can be set under TEXT (Auto, or 0.5 to 5.0 seconds)
- CW auto reply: better handling of calls that are read incompletely or split up, and of shortened reports such as 5AN
- CW decode: removed the decode-time NR (narrow filter). It muffled the received audio when left on
- The default CW width is now 500 Hz instead of 200 Hz. If yours is still 200 Hz, it is changed to 500 Hz once
- FT8/FT4 (via the Pi): moves on to the next message as soon as the other station's reply is decoded, without waiting for the rest
- FT8/FT4 (via the Pi): if the other station's 73 is decoded after your transmission has started, it stops or goes on to the next CQ. After three RR73s with no answer, the contact is closed as complete
- Pi API updated to 5.04. Run Admin -> Update Pi after updating the app (needed for the NR and FT8 changes; Update Hamlib is not needed). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21

● What's New in v5.03 (compared to v5.02)
- CW auto reply: fixed a delay of about 5 seconds that could occur when the other station's report and BK/K were read as one word (such as "UR599K")
- SSTV: the photo to send is now scaled down when you choose it, so large photos use much less memory
- SSTV: the list of received pictures now loads only the ones on screen (previously up to 100)
- Pi API stays at 5.02 and the M5 firmware at 4.21. If you already ran Update Pi for v5.02, you do not need to run it again

● What's New in v5.02 (compared to v5.00)
[CW keying]
- New keying method "Direct to the rig's USB": key CW with RTS or DTR on a USB port other than the CAT port (via the Pi, PC keying). You can use a paddle without a Wifi_Rig_CW Server. Confirmed on the FTX-1F (RTS)
- Paddle keying in CW now works over direct CI-V too. Only the keying is sent straight to a Wifi_Rig_CW Server in Wi-Fi mode (no Pi; set its address in the keyer area)
- Added support for the F2A Keyer Link (a USB key interface, not on sale yet). Use it for CW via the Pi, and for F2A in FM and D-STAR. In FM over direct CI-V, the Link and the app are all you need. The keyer type (Auto / Straight key / Iambic A / Iambic B) can be chosen on the main screen
- Connects over USB to the Wifi_Rig_CW client Ver1.44 (ATOM S3 Lite / Chain DualKey). iPhone and iPad work over a USB cable too (the firmware will be released on GitHub, ji1ore/Wifi_Rig_CW, and M5Burner)
- The Pi port used for keying can be chosen from the keyer area of the main screen. Ports in use by the rig are marked, and the app shows whether the chosen port works. The keying method, port and buffer (BLE Delay) are saved for each profile
- Added "Connecting a key for CW" to the in-app manual (choosing a method, steps for each device, evening out delays away from home, troubleshooting). PDF versions are on GitHub
[MOD Input (Icom rigs)]
- The MOD Input of Icom rigs can be switched automatically (a switch on the settings screen, off by default), so you no longer need to change it in the rig's menu
- Via the Pi: voice = MIC+USB and data = USB while connected. If there is no contact for 30 seconds, the Pi restores the MOD Input to what it was before connecting
- Direct CI-V over Wi-Fi / LAN: voice is set to Wi-Fi only while the app sends voice or F2A. If it cannot be switched, the app does not transmit, to avoid an unmodulated signal
- Supported: IC-705 / IC-905 / IC-9700 / IC-7610 / IC-7300MK2 / IC-7110 (IC-7300 via the Pi only). Nothing is changed over Bluetooth CI-V or on other brands
[CW auto reply and decode]
- During the report exchange, the app now waits for the other station to hand over with BK or K before replying
- Added a "Noise level" for CW decode (off by default). Set it from NL in the decode area; weaker audio is not decoded, so fewer meaningless characters appear when there is no signal. Saved for each profile
[Main/Sub rigs (FTX-1, IC-7110, IC-9700, IC-7610)]
- A "DW ON/OFF" button turns the rig's dual receive (Dualwatch) on or off. The VFO button switches Main and Sub
[Pi and M5]
- Pi API updated to 5.02 (run Admin -> Update Pi after updating the app). Update Hamlib is not needed (unless you use the IC-7110 and did not run it for v5.00). mfsk-core stays at 0.18.0 and the M5 firmware at 4.21
- Update Pi now also updates the program that relays CW keying (cw_bridge.py)

● What's New in v5.00 (compared to v4.50)
[IC-7110]
- Added support for the Icom IC-7110 (via the Pi and over direct CI-V). Hamlib does not support the IC-7110 yet, so its own definition is added on the Pi. To use it via the Pi, run Update Pi and Update Hamlib once each after updating the app, then choose IC-7110 in the rig list (CI-V address: default BA)
- The VFO button selects MAIN / SUB (tap) and swaps their contents (long-press). The other band's frequency is shown too, and the display follows when you switch on the rig. Dualwatch must be ON on the rig to use SUB
- The IC-7110 transmits on MAIN only (except in split), so the app blocks PTT, CW text and auto-reply transmissions while SUB is selected, to avoid transmitting on a frequency other than the one shown
- D-STAR (DV): callsign settings and received callsigns are supported; the CI-V bridge is not needed, even via the Pi
- IC-7110 support is new and some functions have not been confirmed on a real rig yet. Please report anything you notice
[FT8 / FT4]
- Message history: the Hist button on the FT8 screen shows the messages sent and received for a period you choose (kept on the device for 90 days)
- Missing log entries: contacts that reached RR73 but are not in the log can be found in the history and added
- Auto QSOs are now logged when RR73 is sent or received. Previously a contact could be missing if the other station's final 73 was not received
[CW]
- Faster return to receive: for text sent via the Pi, the sending time is now calculated from the actual code length. Short messages no longer stay in "sending" for an extra 1 to 2.5 seconds, and messages with many 0s and 9s are no longer at risk of being cut off
- Long-press BK-IN to choose how quickly the rig returns to receive (full, or semi with a number of dits; Icom rigs via the Pi)
- FTX-1: fixed CW text not being transmitted via the Pi (it is written to the rig's TEXT memory 5 and played; turn BK-IN on)
[D-STAR / noise reduction]
- New "Get the latest list" button in the D-STAR settings: opens Icom Japan's page inside the app, and once you accept the terms and download the file, the repeater list is imported directly. The version of the imported list is shown
- Fixed the shift direction (duplex) not being set correctly when choosing a repeater, which left the rig in simplex, for example. The setting is now read back from the rig and shown (IC-7110)
- On the IC-7110, choosing a repeater from the list sets the frequency, duplex and R1/R2 in one step. The duplex direction read from the rig is shown at the upper right of the frequency on the main screen
- IC-7110 D-STAR: fixed the repeater line disappearing after releasing PTT, which could also hide received callsigns and messages
- Better repeater list import: entries other than D-STAR are skipped, and R2 no longer gets a wrong value for repeaters without a gateway
- NR (noise reduction) turns off automatically in FM and D-STAR and on the FT8/FT4 and RTTY screens, and returns to your setting in other modes. Opening the FT8/FT4 or RTTY screen also turns CW decoding off
[RX audio / other]
- When the received audio suddenly gets very loud, only the playback is held to a safe level (normal levels and decoding are not affected)
- Fixed the end of speech sometimes being cut off when PTT is released (transmission now stops after the Pi has played everything, about 0.5 to 1 second after release)
- If the antenna tuner cannot be used (for example, none is connected), TUNER goes back to OFF and the app tells you
- Direct CI-V (Icom): fixed the CW TX offset not being set correctly
- Fixed the app sometimes stalling while waiting for iCloud on the first launch after a reinstall
[VPN (WireGuard)]
- Audio and control could stop for 10 to 15 seconds about every 2 minutes over the VPN: new VPN configurations no longer include PersistentKeepalive
- If you already use the VPN: edit the tunnel in the WireGuard app, clear the 25 in "Persistent keepalive", then turn the tunnel off and on again (no need to set up the VPN again)
[Pi / M5]
- Pi API updated to 5.00 (run Admin -> Update Pi after updating the app). mfsk-core stays 0.18.0, M5 firmware stays 4.21
- Fixed D-STAR and C4FM sometimes missing from the mode list after reconnecting to the same rig (for example, from a second device)

● What's New in v4.50 (compared to v4.25)
[CW auto reply]
- Caller list after CQ: in AUTO RUN, while it listens after each CQ, the band skimmer also decodes the callers one by one and lists them under the status line, strongest first. Tap one to send the report to it; if you do nothing, the strongest is answered (can be turned off on the RIG CONNECT screen)
- Non-standard replies: questions about your rig, power, antenna or weather and closing greetings are recognised and answered from your details on the TEXT screen (blank items are never sent). Choose on the RIG CONNECT screen whether to confirm before sending. Runs on the device only; no paid AI; takes no part in decoding
- It no longer starts replying while the other station is still sending (the end is judged from the last received element as well as the last word; weak noise elements do not count)
- Final messages end with "E E"; after TU it waits only a few seconds before the next CQ (a station that starts sending in that time is still answered)
- A station calling right after the previous station's closing (TU 73 E E) is answered
- Callsigns with a cut-off first letter (common on FM) use the DeepCW copy; a partial call of yours with ? (e.g. I1OR?) gets your call again; noise-like calls decoded only by DeepCW are not used until heard twice
- Fixed the report being repeated when a callsign correction and an acknowledgement (R / TU) came together
- Fixed CQ being sent twice when AUTO RUN / AUTO HUNT was pressed twice
[CW]
- Fixed the DeepCW display sometimes showing the caller's callsign as your own call that was in the same transmission
- F2A (CW on FM): 0.4 s of silence before each transmission, and the reply waits for the other station's VOX to drop
- CW skimmer (new): tap the S-meter on the CW screen to decode several CW signals in the passband at once (DistillCW, on the device). Tap a line to move onto it; long-press to put it in the DX field or start AUTO HUNT; when the tuned station stops sending, its last not-yet-final characters are shown early in light purple (display only)
- Non-standard messages the classifier cannot handle also go to the on-device AI (Apple Intelligence) on supported devices (no network)
- Fixed the SSTV send and static-IP buttons staying in Japanese in the English UI
[Pi / M5]
- Pi API stays 4.25 (no Update Pi needed). mfsk-core stays 0.18.0, M5 firmware stays 4.21

● What's New in v4.25 (compared to v4.24)
[CW auto reply (new)]
- AUTO RUN / AUTO HUNT / AUTO STOP / TEXT on the CW transmit screen answer simple QSOs automatically from the received decode (same logic as the Android version)
- RUN: calls CQ, sends a report ("<call> UR 599 ... BK") to the station that answers, and after their "R TU / 599" sends "TU <my call>" and logs the QSO. A closing "TU TU 73 EE" from the other side starts the next CQ right away
- HUNT: when the station in the DX field (or, if it is empty, the station calling CQ) is ready, calls it with "<my call> K" and closes with "TU 73" after the report exchange
- Uncertain callsigns are asked back with a partial call + "?" or "QRZ?". DeepCW's copy is used in the decision too
- QSOs that needed asking back are logged as "check" and are not sent to eQSL / Smart HAMLOG automatically
- Use it only while you are watching: it stops after 10 minutes without your input and pauses for confirmation after 10 automatic QSOs. Long-press the status line to see its decision log
[CW]
- DX button: puts the other station's callsign before "UR 599" (CQ and ANS; also used by the auto reply)
- Long-press a cyan callsign in the decode to put it in the DX field
[Spots]
- Spots whose comment says QRT (off the air) get a red QRT mark and are dimmed (POTA / SOTA lists, band scope)
[FT8]
- Via the Pi: when your transmission ran over the period boundary, the Pi skipped the other station's reply period, so the QSO could repeat the same message. It now keeps recording and decodes the reply, and a late-starting transmission is trimmed at the head so it ends within its period
- CI-V direct: during a QSO the next message is decided from the fast decoder (ft8_lib)
[Pi / M5]
- Pi API updated to 4.25 (run Admin -> Update Pi after updating the app). mfsk-core stays at 0.18.0. M5 firmware stays at 4.21

● What's New in v4.24 (compared to v4.23)
CW neural assist (DeepCW):
- DeepCW now re-reads over an 8-second window (was 12 s) every 0.5 s (was 1 s), settling about 1–2 s behind the DSP (about 1.5 s sooner). The Core ML model was rebuilt for 8-second input; DeepCW's copy starts about 8 s after decoding starts (was about 12 s). Average accuracy on 7 test streams (recordings and synthetic): 77.2% → 78.2%
FT8:
- The mfsk-core web component used in CI-V direct mode moves to the 0.18.0 snapshot (v1-69736292f67c3fad); the SHA-256 check before loading uses the new values
- mfsk-core on the Pi is updated to 0.18.0 too. About shows the mfsk-core version actually built on the Pi ("not built" if none)
Pi / M5:
- Pi API updated to 4.24 (Admin → Update Pi required after updating the app; rebuilding the FT8 decoder takes 15–30 minutes). M5 firmware stays at 4.21

● What's New in v4.23 (compared to v4.22)
CW neural assist (DeepCW):
- Bundles the open DeepCW model (e04/deepcw-engine, MIT) and runs it on the device (from about 12 s after decoding starts; runs on Core ML). The upper line shows the DSP copy at once (underlined) and replaces it with DeepCW's copy. Gray = low confidence, cyan = candidate confirmed by the audio, amber = word replaced by a candidate. The lower (green) line is the DSP copy
DSP decoding:
- Fewer dropped leading dits (J→O, 1→MM, R→N) and fewer misreads when the first element is stretched after silence. Stopped replacing weak words with dictionary words (orange)
Main screen:
- Shows the selected station (callsign, POTA/SOTA ref, name). The clear button clears the station on the main, CW TX and RTTY screens and the log pre-fill
Smart HAMLOG:
- Success = 2xx and status: created; STATION_CALLSIGN added to the ADIF; connection test tells the reason; batch sends paced at 0.6 s; on 429, waits for Retry-After (or 60 s) and retries up to 3 times
Linking:
- The wifirigctrl://setfreq URL scheme is now a public specification (URL_SCHEME.md)
Pi / M5:
- Pi API stays at 4.22 (no Pi update needed). M5 firmware stays at 4.21

● What's New in v4.22 (compared to v4.21)

Pi connection fix (Pi side):
- Fixed the app no longer connecting to the Pi (/rigs and other calls timing out after 10 s). Repeated RTTY RX disconnects/reconnects made the Pi's audio fan-out thread deadlock with itself and exhaust the 40-thread pool used by synchronous API calls
- Re-entrant subscriber lock, queue work moved outside the lock, 3 s cap on subscribe waits, 1 s timeout in RTTY RX, thread pool limit 40 → 100

Pi API update (v4.22):
- api.py unified at v4.22 across the Android-embedded, iOS-embedded and FastAPI distributions. The only app-side change is the expected API version. Update the Pi (Admin → Update Pi) to use it

● What's New in v4.21 (compared to v4.20)

Frequency display:
- The selected VFO (A / B / Main / Sub) is shown at the top-left of the large frequency
- The other VFO's frequency and mode are shown small at the bottom-right (e.g. "B 7.04100 CW"). Via the Pi: on Main/Sub rigs such as the FTX-1 only in dual display (M/S, S/M); on A/B rigs on the FT-991 and on rigs whose other VFO Hamlib can read. In CI-V direct mode the other VFO is read with Icom CI-V commands

Macro pad:
- Choose whether to use shortcut keys (when off, the pad works as a normal keyboard) and where they work (main screen only / all screens). With "All screens", the knob changes the frequency UP/DOWN and the mode, SPK and VFO keys work on other screens too (PTT and item selection stay on the main screen)

Messages from the Pi:
- The app tells the Pi its display language, so messages and logs from the Pi (setup, update, errors) appear in the same language as the app (English / Japanese)

FT8:
- Fixed CQ AUTO via the Pi not advancing with compound calls such as /1, and sometimes ending a QSO without sending 73 after RR73
- Updated to mfsk-core 0.17.0 (via the Pi and CI-V direct)

Fixes:
- Fixed the CI-V IP address, user name, password and ports not being saved and reverting when the connect screen was reopened
- The launch screen shows the app version

Pi API update (v4.21):
- api.py unified at v4.21 across the Android-embedded, iOS-embedded and FastAPI distributions (other-VFO readout, display-language switching, FT8 CQ AUTO fixes). Update the Pi (Admin → Update Pi) to use them

● What's New in v4.20 (compared to v4.11)

Macro pad / external keyboard:
- Operate the main control screen with a USB/Bluetooth macro pad, keyboard or rotary encoder (Main Control screen → top-right menu → "Macro Pad Keys").
- Knob left/right = UP/DOWN of the selected item (direction can be reversed). Other keys can be assigned to item selection, modes, SPK, PTT or VFO. The pressed key is shown on the spot (with an Input Test). The MEM list can also be scrolled with the knob.
- Default layout 1=CW / 2=FM / 3=STEP / 4=SPK / 5=PTT / 6=FREQ.
- While a hardware keyboard (macro pad etc.) is connected, text fields show the app's own on-screen keyboard (letters, numbers and symbols).

APRS:
- Phone-only APRS send/receive over CI-V without a Pi (uses the Wi-Fi CI-V RS-BA1 audio).
- New APRS receive decoder on the Pi (no DireWolf, 1200/9600 bps). Choose Own / DireWolf / OFF. Both stereo channels (Main and Sub) are decoded.
- Bearing/distance to received stations uses the phone's location. Fixed CI-V APRS sometimes not keying.

ACARS:
- Receives and shows VHF ACARS on 131.450 MHz via the Pi.

Main/Sub rigs (FTX-1 etc.):
- Fixed the display/operating side getting out of sync; MEM (POTA) frequencies now go to the displayed side; starting APRS switches the APRS side to an FM-type mode.

Stability:
- Fixed "rig disconnected" right after connecting an FTX-1 via the Pi (together with the Pi-side fix for duplicate rigctld). English UI cleaned up for the macro pad, SSTV and static-IP screens.

Pi API update (v4.20):
- api.py unified at v4.20 across the Android-embedded, iOS-embedded and FastAPI distributions (stereo RX decoding, serialized /radio/open, CW keyer bridge no longer takes the CAT port). A Pi update (Admin → Update Pi) is required.


● What's New in v3.27 (compared to v3.26, iOS)

Display theme:
- Added a Day/Night mode; long-press the theme-color button to switch
- Unified the theme palette (OCEAN / AMBER / MONO / AQUA) from the shared palette definition (common with Android and
  M5Stack), consistent across every screen and tuned for day and night

Improvements:
- Improved CI-V direct operation

Pi API update (v3.27):
- Tuned the Pi-side api.py RX-audio lowpass to 3400 Hz to prevent full-duplex howling
- Pi API unified at v3.27 across the Android-embedded, iOS-embedded, and FastAPI distributions. Requires Admin -> Update Pi

● What's New in v3.26 (compared to v3.25, iOS)

Band Scope / MEM SET:
- Added a "MEM SET" button to the Band Scope screen; tap it to open the memory panel (Preset / User / POTA / SOTA)

FT8:
- Added support for QSOs with non-standard and compound callsigns (e.g. JF1AWC/1); Type 4 messages whose remote or own
  call arrives in hashed form (angle brackets, e.g. <JI1ORE>) are matched correctly, and since Type 4 cannot carry SNR,
  the app replies with RR73 on receiving RRR to complete the QSO reliably

Bug fixes:
- Fixed a bug where RTTY transmit ended almost immediately (Pi-side): during RTTY TX the SPK (receive audio) playback no
  longer keeps holding the playback device, aplay failures are detected, and leftover minimodem/sox processes are reliably
  terminated at session end

Pi API update (v3.26):
- Pi API unified at v3.26 across the Android-embedded, iOS-embedded, and FastAPI distributions. Requires Admin -> Update Pi

● What's New in v3.25 (compared to v3.24, iOS)

New feature — Band Scope:
- New "Band Scope" screen: a one-shot CAT sweep (any rig, via the Pi) plus a native ICOM CI-V scope (27 00)
- POTA/SOTA spots are overlaid on the scope; the per-band span is remembered (the Pi adds /radio/scope/sweep)

SOTA / MEM SET:
- The SOTA tab is restored in MEM SET; the SOTA spot valid-time (hours) is now adjustable on the RIG CONNECT screen

CW TX:
- A GL (grid) toggle appends "/grid" to the RST report (long-press to edit your own grid); added an S-meter with
  ticks and a SPK button; selecting a CW memory in MEM SET fills the DX callsign

Receive audio (SPK):
- About twice as loud with lower latency, and recovers more reliably after keying, MEM SET, and brief Wi-Fi
  stalls (the watchdog no longer tears down a healthy live stream on a brief gap)

Bug fixes:
- Fixed a mode-change frequency shift on FT-991A-class rigs; the displayed frequency is now preserved across RTTY
  enter/exit and memory recall (the Pi re-asserts the VFO after mode and verifies by read-back)

Logging / SOTA:
- The operating-location 6-digit grid auto-fills the FT8 grid and the log's My GL (ADIF MY_GRIDSQUARE, 6-digit for
  SOTA); the log "Location" auto-fills from the active operating session; the SOTA chaser CSV supports S2S

Pi API update (v3.25):
- Pi API unified at v3.25 across the Android-embedded, iOS-embedded, and FastAPI distributions. Requires
  Admin -> Update Pi (a version-mismatch warning shows until updated)

● What's New in v3.24 (compared to v3.23, iOS)

Bug fix — transient ⚠ right after connecting:
- Fixed the ⚠ (rig link lost) indicator briefly appearing above the frequency right after connecting (fixed in the
  Pi api.py). The Pi restarts rigctld on every connect, so rig_ok was false for a few seconds; the link is now
  treated as OK until the first valid reply from the rig (up to 20 s). A genuine loss of communication is still shown

Bug fix — FTX-1 built-in APRS modem (Pi integration):
- Fixed an issue where switching AP96->AP12 after starting APRS turned BEACON TYPE OFF so APRS stopped transmitting
  (fixed in the Pi api.py). Set commands are now sent in order using a no-reply form (W <cmd> 0), eliminating the
  ~2 s rigctld stalls and the auto-restart that lost settings
- FTX-1 Main/Sub and ATU, and FT-991 BK-IN and ATU, now use the same method

FT8:
- CQ auto-QSO replies to the earliest caller when several stations answer at once; TX audio frequency is remembered
  per rig and per band

RTTY:
- Wider manual tuning range, user-adjustable AUTO follow offset on the RIG CONNECT screen, and a tuning hint toward
  2125 Hz

Pi API update (v3.24):
- Pi API updated to v3.24. Requires Admin -> Update Pi (a version-mismatch warning shows until updated)

● What's New in v3.23 (compared to v3.22, iOS)

RTTY over Raspberry Pi (minimodem):
- For Pi connections, RTTY TX/RX now runs through the Pi's minimodem (text AFSK/Baudot-modulated on the Pi with
  automatic PTT; RX audio streamed back), complementing the existing on-device software RTTY modem

QSO log:
- RTTY QSOs are logged with mode RTTY even when the rig is in USB/LSB

Improvement:
- Faster TX->RX switchover after transmit

Pi API update (v3.23):
- Added RTTY endpoints (minimodem). Requires Admin -> Update Pi (a version-mismatch warning shows until updated)

● What's New in v3.22 (compared to v3.21, same as Android)

FT8 (CI-V local):
- Local FT8/FT4 decoding is unified on mfsk-core (the Pi's high-accuracy engine) and is much faster: it reliably
  finishes within the slot (15 s) with better weak-signal decoding (iOS native decode is now mfsk-core too)
- Fixed the own-TX FT8 message auto-scrolling into view when it lands at the bottom of the list

Spots / MEMSET:
- Fixed the frequency reverting on FT8-screen entry when set from MEMSET/spots
- Stabilized frequency/mode/callsign/worked-park (POTA/SOTA) hand-off from SP2ALART and spots (mode-set retry)

Pi API update (v3.22):
- Pi API updated to v3.22 (mode-set reliability requires Admin -> Update Pi)

● What's New in v3.21 (compared to v3.20, same as Android v3.21)

QSO log:
- New QRA (name) field (ADIF NAME); the entry screen preserves input when closed and restores it on reopen
  (draft), with a Clear button

FT8:
- Tapping a decoded row reliably opens QSO start (including CQ POTA); frequency tap shows the band list and
  long-press opens memory (conflicts fixed)

FT8 / FT4 logging and integration:
- Logs the worked station's POTA/SOTA and your operating location; eQSL and Smart Ham Log are sent automatically
  for FT8 auto-QSOs; Smart Ham Log POTA/SOTA is written to the proper fields

Other:
- iCloud backup (iOS); POTA-hunted mark in MEMSET (Android); fixed the RTTY "UR 599 BK" x2 preview

Improvement:
- App bundle locales limited to en/ja (fixes Google Play auto-translation failures)

● What's New in v3.20 (compared to v3.19, same as Android v3.20)

RTTY receive rebuilt:
- Reworked into a continuous quadrature matched-filter demodulator with sub-sample timing recovery (more robust
  under noise, off-nominal baud, and fractional sample rates); the spectrum display zooms to the mark/space band
  to fill the screen width

Operating-location (POTA/SOTA) features:
- Register and manage an operating location (JCC/JGC + Maidenhead grid) via GPS or map; current-location map shows
  POTA (green) / SOTA (red) pins (inactive POTA parks hidden); operating sessions with UTC/local start-end times;
  operating-location selector on the FT8/RTTY/CW transmit screens; per-park/summit bulk ADIF export

QSO log additions:
- QSL method (JARL / hQSL / No / Card / 1-Way), worked-station GL/QTH, My GL, operating-place fields; UTC/local
  time toggle; Cancel/Save buttons moved to the dialog header

External integration:
- Automatic eQSL upload per My-Call account, Smart Ham Log (Cloudlog-compatible) QSO upload with a connection test,
  and a PSKReporter reception-report sending toggle; QSO LIST shows eQSL/SHL sent status with bulk send

Other:
- My Call history dropdown added to the connect screen

Bug fix:
- Fixed the FTX-1 built-in APRS beacon not starting (BEACON TYPE was not switching to AUTO)

Note:
- PSKReporter sending requires updating the Pi (Admin -> Update Pi)

● What's New in v3.19 (compared to v3.18, same as Android v3.19)

- Fixed transmitted CW breaking up when the CW keyer and RX audio are used together (redundant UDP key packets)
- Added a rig-communication-lost warning (rig_ok flag in /radio/status)
- Fixed network search (Pi auto-discovery) when ufw is enabled (added UDP 5001 to the allow rules)
- Pi API updated to v3.19 (update the Pi via "Update" → "Update Pi")

● What's New in v3.18 (compared to v3.17, same as Android v3.18)

Security hardening:
- Integrated ufw firewall setup into WireGuard configuration (auto-installs/enables even on an unconfigured Pi)
- Bound rigctld to loopback (127.0.0.1)
- Added device-path validation (path traversal protection)
Bug fixes:
- Fixed FT-991 / FT-991A BK-IN not turning OFF (switched CAT command to "BI")
Improvements:
- Changed the default WireGuard config filename to WG_Raspi.conf
Pi API update (v3.18):
- API version updated to 3.18 (update the Pi via "Update" → "Update Pi")

● What's New in v3.17 (compared to v3.16)

New features (same as Android v3.17):
- WireGuard setup now automatically configures the API Key on the Pi (mandatory, improved security)
  The key is stored securely in Keychain
- FT8 screen now shows an alert when mfsk-decode is not yet built, with step-by-step instructions
- Setup Pi now instructs users to run "Update Pi" afterward for mfsk-decode build

Bug fixes (same as Android v3.17):
- Fixed mfsk-decode build failure after Pi setup (rustup toolchain handling improved)
- Fixed FT8 decode stopping after api.py restart
- WireGuard Setup: added mandatory API Key field; removed unnecessary ufw toggle
- Setup Pi now transfers files from app bundle via SFTP instead of GitHub download

Pi API update (v3.17):
- API version updated to 3.17
- Added /admin/set_api_key endpoint

● What's New in v3.16 (compared to v3.15)

Pi Setup (SSH) feature added:
- Added "Pi Setup (SSH)" option on the connection settings screen
- Enter the Pi's IP address, SSH username, and password — one tap installs FastAPI, Hamlib,
  Direwolf, and mfsk-decode on a freshly installed Raspberry Pi OS (~5–10 minutes)
- Works with any SSH username (not limited to "pi")
- After setup, mfsk-decode background build is triggered automatically (monitor progress in Admin screen)

Pi API:
- No changes from v3.15

● What's New in v3.15 (compared to v3.14)

FT8 improvements:
- All decoded messages are automatically saved to ~/ALL.TXT (WSJT-X compatible format)
- Tap the "ALL" button (FT8 screen, Row 2 rightmost) → sheet shows last 500 lines with Share and Clear options

RTTY improvements:
- All TX text is now automatically prefixed with "RTRT " (RTTY identification)
- Added ×1/×2/×3 call-repeat selector to CQ and ANS panels (CQ panel selector is new in v3.15)
- Removed non-functional POTA/JCC buttons from CQ and ANS panels

Updates:
- Pi API version check updated to "3.15"
- Bundled api.py updated to v3.15 (mfsk-core v0.13.1; mfsk_version added to /admin/version; /ft8/all_txt endpoint added)

● What's New in v3.14 (compared to v3.13)

RTTY usability improvements:
- Command panel redesigned with CQ / ANS tab layout (same as Android)
- Command buttons now use the same color scheme as CW TX (TX macros: purple, TX: green)
- Frequency display: tap → direct frequency input, long-press → memory recall (MEM button removed)
- Added QSO LOG registration and log list access from the RTTY screen
- Added TX gain (volume) adjustment button (10–100%, 5% steps)
- FT-991A per-band carrier frequency calibration added (HF / 50 / 144 / 430 MHz independently adjustable)

Pi API:
- No Pi API changes from v3.13. "Update Pi" is not required.

● What's New in v3.13 (compared to v3.12)

New feature — QSO Log:
- Log contacts directly in the app: callsign, RST sent/received, band, mode, frequency, date/time
- POTA / SOTA reference fields for both your station and the other station
- ADIF export — share selected QSOs or the full log as an .adi file
- Edit previously logged QSOs

Bug fixes:
- Fixed Pi API version mismatch display: the "3.12 is required" text in the About screen
  has been corrected to "3.13"

Pi API update (v3.13):
- api.py updated to v3.13 (same as Android; tap "Admin" → "Update Pi" to update your Pi)
  - FT8 decode depth default changed to fast mode
  - mfsk-decode updated to mfsk-core v0.13.0
  - PTT audio BrokenPipeError handling added
  - setup_fastapi_radio.sh improvements

● What's New in v3.12 (compared to v3.11)

RTTY RX/TX screen added:
- RTTY button on the main screen (same feature set as Android v3.10's RTTY)
- RX: software AFSK modem (Goertzel-based 2125/2295 Hz demodulation, ITA2 decode) with
  spectrum display and auto-tune
- TX: AFSK audio via the Raspberry Pi (dial offset applied automatically, including the
  FT-991A's DATA SHIFT)
- RTTY is not available in direct CI-V mode (both RX and TX depend on the Pi's audio path)

Connection stability:
- No longer disconnects immediately when polling fails; the app shows "reconnecting"
  for up to 8 seconds, keeps the session and re-opens the rig automatically once the
  Pi is back (Pi restarts and brief Wi-Fi stalls no longer drop the session)
- Detects the "frequency stuck at 0" state left behind by a FastAPI restart on the Pi
  and re-opens the rig automatically

Audio / stability:
- AVAudioSession work moved off the main thread; fixes the app freezing while audio restarts
- CI-V audio engine auto-recovery (fixes a crash on playback after PTT)
- Fixed a crash after repeated PTT audio transmissions
- Fixed silent RX audio on iOS 26 when .local names fail to resolve (uses the resolved IP)

Admin:
- "Update Pi" completion detection now matches the create_api.sh output, and the flow
  is identical to the Android app (no api.py re-send; wait extended to 8 minutes)

Pi API update:
- api.py updated to v3.12 (same as Android; tap "Admin" → "Update Pi" to update your Pi)

● What's New in v3.11 (compared to v3.10)
- Version alignment with the Android release (Pi API 3.10)

● What's New in v3.10 (compared to v2.60)

MEM SET / SP2ALERT → FT8 screen navigation improvements:
- Fixed: when selecting an FT8/FT4 entry from MEM SET or an SP2ALERT spot, the app
  now navigates to the FT8 screen and correctly sets FT8 or FT4 mode
- Fixed: FT8 Band selection dialog (single-tap on frequency) not appearing after
  navigating from MEM SET to the FT8 screen; resolved by delaying navigation until
  the sheet dismiss animation fully completes
- Fixed FT8/FT4 navigation from the POTA and SOTA spot tabs

Pi API update:
- api.py updated to v3.10 (same as Android; tap "Update Pi" to update your Pi)

● What's New in v2.60 (compared to v2.51)

BT CI-V Bluetooth audio (iOS):
- IC-705 RX audio now plays through the iPhone speaker while connected over Bluetooth
  (via Bluetooth SCO → AVAudioEngine)

Pi API update:
- API_VERSION updated to "2.60" (Pi-side update required — tap "Update Pi")

● What's New in v2.51 (compared to v2.50)

SP2ALART integration (iOS):
- Tapping a POTA/SOTA spot in SP2ALART (v0.84 or later) opens Wifi RIG CTRL via URL scheme
  (wifirigctrl://setfreq) with the spot frequency and mode automatically pre-set
- Enable in SP2ALART Settings → Wifi RIG CTRL Link (select any mode other than OFF)
- Note: on iOS the app always comes to the foreground (background-only delivery is not
  possible on iOS, unlike the Android "Send freq/mode only" mode)

Pi-side script update (create_api.sh):
- DireWolf ADEVICE now read from ALSA_CAPTURE in .env instead of hardcoded plughw:0,0
  (Fixes DireWolf audio device setup on systems with non-standard device names)
- mawk compatibility fix: Pi setup now completes correctly on systems using mawk
- API_VERSION updated to "2.51" (Pi-side update required — tap "Update Pi")

● What's New in v2.50 (compared to v2.34)

Pi-side script changes (api.py / create_api.sh):
- Added PTT-OFF watchdog for rigs that ignore PTT-OFF during output ramp-up (e.g. FTX-1F)
  - Background thread retries T 0 every second for up to 20 seconds until the rig confirms OFF
  - Two consecutive OFF confirmations required after a rigctld restart (prevents false positives)
  - Immediately aborted if CW / APRS / FT8 transmission takes over
- Added exclusive lock for rigctld restart to prevent race conditions on rapid PTT toggling
- WebFT8 version now included in /radio/status response
- webft8 server restart now supports systemd with direct-launch fallback
- Hamlib per-model stop bits configuration (FTX-1 works with default radio settings for CAT PTT)
- USB audio device auto-detection for ALSA_CAPTURE / ALSA_PLAYBACK
  - Initial setup: interactive selection when multiple devices found, auto when only one
  - Update Pi: fully automatic (headless-friendly)
- API_VERSION updated to "2.50"

App changes:
- Pi API version check updated to "2.50" (run "Update Pi" to update your Pi)

● What's New in v2.34 (compared to v2.33)

Bug fixes:
- Fixed WebFT8 version retrieval failure after "Update Pi"
  - After running "Update Pi" from iOS, the WebFT8 version could no longer be retrieved;
    this has been fixed
  - URLSession SSL challenge handling fixed
    (changed from async data(for:) to dataTask + withCheckedContinuation)
  - adminUpdatePi: added a wait step for api.py restart before triggering WebFT8 update,
    ensuring the new api.py handles the request (not the old one still running)
  - create_api.sh: embedded server.py now includes /server_version endpoint

Pi-side script changes:
- create_api.sh: embedded server.py now includes /server_version endpoint (_VERSION = "2.34")
- create_api.sh: embedded api.py API_VERSION updated to "2.34"

● What's New in v2.33 (compared to v2.32)

Bug fix:
- Fixed WebFT8 "stuck at Loading WASM" issue (Pi-side script update, same as Android)

New features:
- "Update WebFT8 Server" button added to the Admin screen
  - Deploys server_webft8.py immediately without restarting the Pi
- "Update Pi API" now automatically runs "Update WebFT8" on completion

Pi-side script updates:
- create_api.sh: wav-save.js added to download list
- server_webft8.py: auto-fetches latest JS files from GitHub on startup

● What's New in v2.32 (compared to v2.31)

New features (CI-V direct connection):
- Repeater settings support added
  - Long-press the frequency display to open the Repeater Settings sheet
  - Set CTCSS tone mode (None / Tone / TSQL / DTCS) and tone frequency
  - Set offset direction (+/-) and offset frequency
    Presets: 100 kHz / 600 kHz / 1 MHz / 1.6 MHz / 5 MHz / 7.6 MHz
    Custom input also supported
  - While transmitting (PTT ON), the frequency display shows the actual
    TX frequency (RX frequency ± repeater offset)
  - Settings are saved across app restarts

Note:
- No Pi-side script changes (same as v2.30)

● What's New in v2.31 (compared to v2.30)

New features:
- MEM band memory panel added (equivalent to Android version)
  - Preset memories (160m–70cm), displayed in per-band sections
    · Added 70cm CW (430.050 MHz) and 70cm SSB (430.100 MHz)
  - User memories (add / edit / delete frequency + mode + step)
    · User memories shown at the top of the list
    · Mode selection changed to a dropdown picker
    · Frequency and mode default to the current rig values when adding
- BK-IN / APRS conditional panel display
  - CW mode (CW / CWR / etc.) → shows BK-IN panel
  - All other modes → shows APRS panel
  (Auto-switches in the same grid position, maximizing panel space)

Note:
- No Pi-side script changes (same as v2.30)

● What's New in v2.30 (compared to v2.20)

Pi-side API update:
- Same as the Android version (see ⑥ above)

New features:
- Network search button added to Raspberry Pi connection settings screen
  - Tap "Network Search" to discover Pi servers via UDP broadcast (same
    protocol as Android); API Port and Audio Port are not overwritten

Improvements:
- Profile auto-save on connect
  - Active profile is automatically saved when the connect button is tapped
    or when a rig is opened
- APRS stability improvements
  - Settings re-sent every 30 seconds (same as Android)
  - Heartbeat added while AP96/AP12 is running to prevent beacon drop
  - APRS Settings OK button stops running beacon when Enabled goes OFF
    or TX Method is changed

Bug fixes:
- PTT type display unified to "CAT" (was "RIG")
- C4FM / D-STAR mode switching reliability improved
  - C4FM now forces filter width to 0 (avoids errors on rigs that reject
    filter width commands in this mode)
  - getCaps (mode list fetch) now auto-retries on timeout
- Fixed CI-V direct mode sending USB instead of D-STAR when D-STAR is selected

● Features
- Real-time display of RX frequency, mode, and signal strength
- Change frequency, mode, power, squelch, and filter width
- Play received audio through the speaker; control the rig's own NR (on/off, level)
- PTT ON/OFF and audio transmission (send microphone audio to the radio)
- Wi-Fi PTT (PTT control via external devices such as M5Atom)
- BLE CW relay (connect DualKey-BLE or RemoteKeyer-BLE via BLE to relay CW key signals;
  USB CW relay is Android-only)
- FT8/FT4 receive decode and transmit (WebView-based)
- APRS beacon transmission (via DireWolf, with GPS support)
- Multiple profile support (switch between connection targets)
- API Key authentication support
- Remote access via WireGuard VPN
- QSO log (QSL method, worked-station/My GL, operating place, ADIF export)
- Operating-location (POTA/SOTA) management, operating sessions, per-park/summit bulk ADIF export
- Automatic eQSL upload, Smart Ham Log (Cloudlog-compatible) QSO upload, PSKReporter reception-report sending
- Direct CI-V connection (IC-705 / IC-9700, no Raspberry Pi required. Supports frequency,
  mode, S-meter, PTT, RF power, squelch, BK-IN, mic TX, and RX audio. CW TX/BLE keyer are
  partially supported; FT8, APRS, and Wi-Fi PTT are not available in this mode)

● Requirements
- iPhone / iPad (iOS 17.0 or later)
- Raspberry Pi Zero 2W (already set up), or an Icom IC-705 / IC-9700 (for direct CI-V)
- Wi-Fi environment

For BLE CW relay (DualKey-BLE / RemoteKeyer-BLE):
- DualKey-BLE: M5AtomS3 with Wifi_Rig_CW_DUALKEY Ver1.43 firmware
- RemoteKeyer-BLE: M5Stack Core etc. with Remotekeyer_M5Stack_Server Ver1.43 firmware
- Pair in the iPhone's Bluetooth settings

● Source Code / Build
Source is published in the following GitHub folder:
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.06/M5CoreHamCAT_iOS

Source is packaged as WifiRigCTRL_iOS_v5.06_src.zip
(README.md / LICENSES.md / PRIVACY_POLICY are also available outside the zip).

  1. Download and unzip WifiRigCTRL_iOS_v5.06_src.zip
  2. Open WifiRigCTRL_iOS.xcodeproj in Xcode 15 or later
  3. Set your developer account under Signing & Capabilities
  4. Set the target device to iPhone / iPad and build

Uses Citadel (SSH client, MIT) via Swift Package Manager; Xcode fetches it on the first build. No CocoaPods. The CW neural model (DeepCW, MIT) is bundled in Core ML format.

● Raspberry Pi Setup
Follow the same setup procedure as for the M5Core and Android versions.
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.06/RaspberryPiSetup

● Remote Access from Outside Home (WireGuard VPN)
As with the Android version, WireGuard setup is required to connect from outside your
home network.
https://github.com/ji1ore/Wifi_Rig_CTRL/tree/main/v5.02/WireGuard

2026/10/7
--
2026/8/18
v2.50 released — Android, iOS, and Pi-side API updated. See sections ⑥ and ⑦ for details.
--
2026/8/23
v2.51 released — Android, iOS, and Pi-side scripts updated. See sections ⑥ and ⑦ for details.
--
2026/9/6
v2.60 released — Android, iOS, and Pi-side API updated. See sections ⑥ and ⑦ for details.

[Android v2.60 — Key Changes]
- BT CI-V Bluetooth audio: RX audio from IC-705/IC-9700 now streams to the phone speaker
  via Bluetooth SCO when connected in BT CI-V mode
- CW BLE key stability improvements
- Pi API updated to 2.60 (tap "Update Pi" to update your Pi)

[iOS v2.60 — Key Changes]
- BT CI-V audio and stability improvements
- Pi API updated to 2.60

Source code and firmware are in the v2.60 folder on GitHub.
--
2026/9/23
v3.10 released — Android, iOS, and Pi-side API updated. See sections ⑥ and ⑦ for details.

[Android v3.10 — Key Changes]
- MEM SET / SP2ALERT: navigate to FT8 screen with correct FT8/FT4 mode applied
- MEM SET button text size unified with other buttons
- minSdkVersion updated 21 → 24 (Android 7.0 or later)
- Pi API updated to 3.10 (tap "Update Pi" to update your Pi)

[iOS v3.10 — Key Changes]
- MEM SET / SP2ALERT: navigate to FT8 screen with correct FT8/FT4 mode applied
- Fixed FT8 Band dialog not appearing after navigating from MEM SET
- Pi API updated to 3.10

Source code: v3.10 folder on GitHub (Android/iOS/Pi); M5 firmware: v3.00 folder (unchanged).
--
2026/9/28
v3.11 released — Android and iOS updated (version alignment; further CW TX shift drift fix).
--
2026/10/4
v3.13 released — Android, iOS, and Pi-side API updated. See sections ⑥ and ⑦ for details.

[Android v3.13 — Key Changes]
- Fixed "Pi API version mismatch" in About screen (was incorrectly showing "3.12 is required")
- Pi API updated to 3.13 (tap "Update Pi" to update your Pi)
  - FT8 decode speed improved (default changed to fast mode)
  - mfsk-decode v0.13.0 with improved FT8/FT4 accuracy
  - PTT audio BrokenPipeError handled gracefully
  - Pi setup scripts improved

[iOS v3.13 — Key Changes]
- Fixed "Pi API version mismatch" in About screen (same as Android)
- Pi API updated to 3.13 (same as Android)

Source code: v3.13 folder on GitHub (Android/iOS/Pi); M5 firmware: v3.00 folder (unchanged).
--
2026/10/7
v3.16 released — Android and iOS updated (Pi API unchanged). Added Raspberry Pi SSH one-tap setup (SETUP screen).

[Android v3.16 — Key Changes]
- Added "SETUP Pi" screen: enter IP/SSH username/password to auto-install Hamlib, FastAPI, and mfsk-decode on a clean Pi OS
- Works with any SSH username (not limited to "pi")

[iOS v3.16 — Key Changes]
- Added "Pi Setup (SSH)" screen: same one-tap Pi setup as Android

Source code: v3.16 folder on GitHub (Android/iOS); Pi scripts: v3.16 folder (api.py version unchanged from v3.15); M5 firmware: v3.00 folder (unchanged).
--
2026/10/6
v3.15 released — Android, iOS, and Pi API updated (mfsk-core v0.13.1, RTTY/FT8 improvements).
v3.14 released — Android and iOS updated (no Pi API changes).

[Android v3.15 — Key Changes]
- FT8: auto-reset QSO state when qso_done is missed during SSE disconnect (60-second watchdog)
- FT8: SSE reconnect delay reduced from 3 s to 1.5 s
- FT8: all decoded messages saved automatically to ~/ALL.TXT (WSJT-X compatible)
- RTTY: added PO/ALC meter; TX power ±5% buttons; TX gain expanded to 1–100%
- Pi API updated to v3.15 (mfsk-core v0.13.1; /ft8/all_txt endpoint added)

[iOS v3.15 — Key Changes]
- FT8: all decoded messages saved automatically to ~/ALL.TXT; "ALL" button shows last 500 lines
- RTTY: "RTRT " prefix auto-added; ×1/×2/×3 call-repeat selector added to CQ and ANS panels
- Pi API version check updated to "3.15" (api.py v3.15 bundled)

Source code: v3.15 folder on GitHub (Android/iOS/Pi); M5 firmware: v3.00 folder (unchanged).
--
2026/10/6
[Android v3.14 — Key Changes]
- RTTY command button color scheme unified with CW TX screen (TX macros: dark purple, CQ REPEAT/TX: dark green)
- Long-press any command button to fill the TX text field for editing before sending
- TX gain adjustment button added (10–100%, seekbar)
- FT-991A per-band carrier frequency calibration added (HF / 50 / 144 / 430 MHz)

[iOS v3.14 — Key Changes]
- RTTY command panel redesigned with CQ / ANS tab layout (same as Android)
- Frequency display: tap → direct input, long-press → memory recall (MEM button removed)
- QSO LOG registration and log list access added to the RTTY screen
- TX gain adjustment button added (10–100%, 5% steps)
- FT-991A per-band carrier frequency calibration added

Source code: v3.14 folder on GitHub (Android/iOS); Pi scripts: v3.13 folder (unchanged); M5 firmware: v3.00 folder.
--
2026/10/3
v3.12 released — Android, iOS, and Pi-side API updated. See sections ⑥ and ⑦ for details.

[Android v3.12 — Key Changes]
- RTTY receive tuning overhaul (spectrum display, auto-tune, FIX mode)
- RTTY TX path unified to AFSK via the Pi (dial offset applied automatically); RTTY disabled in direct CI-V mode
- Auto-recovers when the Pi reports frequency 0 after a service restart
- Fixed RX audio dropping for other clients when leaving the RTTY screen
- Fixed "Update Hamlib" completion detection
- Pi API updated to 3.12 (tap "Update Pi" to update your Pi)

[iOS v3.12 — Key Changes]
- RTTY RX/TX screen added (via the Pi; not available in direct CI-V mode)
- Keeps the session through Pi restarts and brief Wi-Fi stalls, re-opening the rig automatically
- Audio freeze/crash fixes (audio session work off the main thread, CI-V engine auto-recovery)
- Fixed silent RX audio on iOS 26
- "Update Pi" flow aligned with the Android app
- Pi API updated to 3.12

[Pi API 3.12 — Key Changes]
- Rig and audio device selections persisted; auto-recovery survives a FastAPI restart
- RX audio clipping removed (+20 dB → +6 dB); audio dropouts on reconnect fixed
- Diagnostics endpoint /admin/amixer added; mfsk-core v0.12.0

[GitHub folder layout change (v3.12)]
- Android / iOS sources are published as zip archives (Wifi_RIG_CTRL_Android_v3.12_src.zip / WifiRigCTRL_iOS_v3.12_src.zip)
- APK, README, LICENSES, PRIVACY_POLICY, RaspberryPiSetup and WireGuard remain as individual files
- Files not needed to build (e.g. ft8_lib test WAV data) are omitted

Source code: v3.12 folder on GitHub (Android/iOS/Pi); M5 firmware: v3.00 folder (unchanged).
--