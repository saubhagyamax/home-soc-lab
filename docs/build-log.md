# Build log

Newest first. One entry per session: what was done, what broke, what was learned.

## 2026-12-28
- Built the Ubuntu target (VM 102) from the 24.04 cloud image, with scripts in `configs/linux/`. Agent 002 `target` is Active over the lab network. Phase 5 done.
- Isolated it: only `vmbr1` at `10.10.10.30`, no gateway or DNS. Confirmed it can't reach the internet or the home router.
- Audit rules cover account, sudo, SSH and cron files, plus commands run by logged-in users.
- **Noise fixed:** Ubuntu's login banner scripts raised 68 command alerts per SSH login. Turning them off cut that to 7.
- **Learned:** the agent restarted itself shortly after its first isolated boot, and two test events sent at that moment never arrived. A repeat a minute later worked.
- Snapshot `clean` taken. Also took `clean-detections` on the Windows VM and shut it down, so only one victim runs at a time.

## 2026-12-27
- Finished [T1059.001](../detections/T1059.001.md), PowerShell, with rules 100300 to 100304: encoded commands, download and run, and code run from an alternate data stream.
- Ran five Atomic tests with Defender on. Three ran, Defender blocked one (registry payload, 62123) and one is missing its module.
- **Gaps in the built-in rules:** 92057 doesn't cover `-enc`. Download and run, and alternate data streams, only reached level 4.
- **Broke:** the first download rule missed any command containing `.ps1`, because built-in 92028 (level 0) took the event first. Fixed with copies of the rules under 92028.
- Checked 26 cases with `wazuh-logtest`, then reran the attacks live. All the expected rules fired.
- **Learned:** Wazuh checks level 0 rules first, so a quiet built-in rule can hide an event from a custom one.
- Took snapshot `clean-defender-log`, which includes the Defender channel. `clean` is kept.
- Finished [T1053.005](../detections/T1053.005.md), scheduled tasks, with rules 100200 to 100203. Built-in 60228 is level 4 whatever the task runs, and nothing covers a changed task (4702).
- Used the VM's own history as a baseline: 432 task changes and 95 existing tasks. It caught a Defender exclusion that didn't work before the rule went live.
- **Broke:** the task rules matched nothing at first, because Wazuh doesn't decode XML escapes in rule patterns. Small probe rules found it.
- Finished [T1547.001](../detections/T1547.001.md), Run keys and the Startup folder, with rules 100210 to 100215. All six fired live.
- **Gap in the built-in rules:** a Run key written by PowerShell, the policy Run key and a changed Winlogon shell raised no registry alert. Sysmon had logged all three.
- Finished [T1136.001](../detections/T1136.001.md), local accounts, with rules 100220 to 100224. Done on Windows instead of the Ubuntu target while the evaluation licence is valid. All five fired live.
- **Learned:** built-in alerts can fire without saying which account was involved. Putting the name in the description saves the analyst a step.
- **Broke:** the Atomic cleanup for the hidden account doesn't work, so check the account list after every test.
- All the planned Windows detections are done.
- Closed the WMI gap: built-in 92069 (level 0) hid WMI-started processes from 100101, 100102 and 100301. Confirmed it live, then added copies 100104, 100105 and 100305.
- Closed the moved Startup folder gap: added `Common Startup` to the Sysmon config and rule 100216.
- **Broke:** 100216 alerted on the default value, because real events double the percent signs. The crafted cases had missed it.

## 2026-12-23
- First detection finished: [T1003.001](../detections/T1003.001.md), LSASS memory, with rules 100100 to 100102. Also added [T1562.001](../detections/T1562.001.md), Defender turned off, as rule 100103.
- Defender blocked both Atomic tests at first, and Wazuh showed nothing about it. The agent wasn't collecting Defender's log. Added the `Windows Defender/Operational` channel; blocked attacks now raise 62123.
- Reran with real-time protection briefly off. All the rules fired. Protection is back on and the dumps were deleted.
- **False positive:** 100100 fired on the Wazuh agent itself each time it started. Excluded by full path.
- **Gaps closed:** name-only exclusions could be dodged by a fake `csrss.exe`, and `#+24` got past the MiniDump rule.
- Triaged the final run as a practice incident; the write-up is in the T1003.001 page.
- **Learned:** a rule only works if the log reaches the SIEM. Exclude by full path, not filename. `wazuh-logtest` can't match pasted Windows events without a temporary change to rule 60000 (see the runbook).

## 2026-12-09
- Booted the Windows VM with CPU `x86-64-v2-AES` and ballooning off. VBS is not running (`Win32_DeviceGuard` status 0, no services).
- Watched it for 20 minutes: guest agent, guest clock and SSH checked every 30s, 30/30 passed. The freeze is fixed.
- Snapshot `clean` taken.
- Confirmed the Wazuh agent reports over the lab network (`10.10.10.20` to `10.10.10.10`), then removed `net0`. The VM now has only the `vmbr1` NIC and no internet; agent 001 stays Active. Phase 4 done.
- **Learned:** CPU type `host` exposes enough to Windows 11 for it to turn on VBS after an update, which hung the nested VM. The balloon change was made at the same time, so it isn't isolated as a cause.

## 2026-11-23 (late session)
- Built the Windows 11 VM (ID 101). Only Windows Setup used the console; the rest was done over SSH with the scripts now in `configs/windows/`.
- Working on it: Script Block Logging + audit policy, Sysmon with sysmon-modular, Wazuh agent `WIN11-LAB` Active over the lab network, Atomic Red Team with prereqs for five techniques, RDP.
- **Broke:** cancelling `Add-WindowsCapability OpenSSH.Server` didn't cancel it. Windows finished it on the update reboot and deleted the working `sshd` service. Fixed by removing the capability and reinstalling the GitHub MSI.
- **Broke:** SSH firewall rules were Private-only and Windows classed both NICs Public. Fixed with `-Profile Any`.
- **Broke, unresolved:** since the first post-update reboot, Windows freezes at 0% CPU a few minutes after boot. Disk `iothread=0,aio=threads` didn't help. Switched CPU from `host` to `x86-64-v2-AES` and turned ballooning off (suspected VBS under nested virtualisation); not yet tested.
- **Learned:** snapshot before Windows Update; never use CPU type `host` for Windows 11 guests without checking VBS; verify a reboot actually happened (`LastBootUpTime`), since SSH can answer before Windows restarts.

## 2026-11-22
- Diagnosed the failed replug: the adapter appears as `eth0` and is renamed to `nic1` a moment later, and udev can't reliably act on the final name or wait for it.
- **Fix v3:** moved the re-attach out of udev into `vmbr0-port-watch.service`, which listens to `ip monitor link` and re-attaches `nic1` to `vmbr0` whenever it's missing from the bridge. udev now only turns off USB autosuspend.
- Tests passed: simulated detach (re-attached instantly), reboot (back in about 57s), real replug (re-attached in the same second as the adapter came back).
- Phase 1 done.
- Created `vmbr1` (no physical port, no IP, comment `lab-isolated`). `vmbr0` unaffected. Phase 2 done (OPNsense still deferred).
- Built the `wazuh` VM from the Ubuntu 24.04 cloud image (checksum verified) with cloud-init instead of the installer: both NICs, user, SSH key and guest agent set on first boot. SSH was up 16s after start.
- Installed Wazuh 4.14.10 all-in-one with the Quickstart script (about 7 min). Raised the indexer heap from the installer's 1GB default to 3GB. All four services active; dashboard reachable from the Mac.
- Kept the generated admin password. The dashboard can't change `admin` ("Resource 'admin' is reserved"); the password tool is the way if needed.
- Snapshot `wazuh-fresh` taken. Thin pool shows an overprovisioning warning (160GB promised vs 141GB pool) but real use is 14%.
- Phase 3 done.

## 2026-11-21
- Planned the lab: Proxmox on the Legion 5i, Wazuh SIEM, Windows 11 and Ubuntu victims on an isolated bridge.
- Confirmed the RAM is fixed at 16GB and sized the VMs to fit (about 12.5GB in total, indexer heap capped).
- Chose Windows 11 Enterprise evaluation (x64) over LTSC.
- Started Phase 0: downloaded Proxmox VE 9.2 (SHA-256 verified), balenaEtcher 2.1.9 and virtio-win 0.1.302.
- Downloaded the Windows 11 Enterprise evaluation ISO (x64, build 26300) and flashed the Proxmox USB (32GB).
- Confirmed the home subnet is 192.168.1.0/24 (router .1); .50 and .60 were free.
- Wiped Windows, enabled VT-x/VT-d, disabled Secure Boot and installed Proxmox VE 9.2 on the SSD at 192.168.1.50. Web UI reachable from the Mac.
- Switched to the no-subscription repo and upgraded to 9.2.32; lid close ignored; 1TB HDD wiped and added as `hdd`.
- **Broke:** plugging in the charger dropped the USB-C Ethernet adapter off the USB bus. It came back as `nic1` but wasn't re-added to `vmbr0`, so the host went offline. `ifreload -a` on the console fixed it.
- **Fix:** a udev rule re-runs `ifreload -a` whenever the adapter re-registers and turns off USB autosuspend for it. Tested by unplugging and replugging the adapter: the host recovered on its own.
- **Broke again:** the first rule ran `systemd-run ifreload` from udev. After a reboot it blocked udev, `ifupdown2-pre` timed out and `vmbr0` was never created. Recovered from the console (moved the rule aside, `systemctl restart networking`).
- **Fix v2:** udev now calls a small script that only runs `ip link set nic1 master vmbr0 up`, and only if `vmbr0` already exists. Reboot test passed (back in about 49s). **Replug test failed:** the adapter did not rejoin `vmbr0` after a hot replug. Not yet diagnosed.
- **Learned:** a Linux bridge doesn't re-add a hot-plugged port; check `bridge link` when a host has an IP but no traffic. Never call systemd or ifupdown from a udev rule, and test boot-time changes with a reboot.
- Loaded ISOs on `hdd`: Ubuntu Server 24.04.5 (SHA-256 verified by Proxmox), Windows 11 eval (hash matches the Mac copy) and virtio-win.
