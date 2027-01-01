# dot-files

Everything added on top of a fresh install, driven by [mise](https://mise.jdx.dev).
It has to work on macOS and on two kinds of Linux machine: headless (Arch or CachyOS, or Ubuntu) and
with a desktop (CachyOS). The one desktop so far is `galileo`, a Minisforum AI X1 Pro 470 running
CachyOS with niri and the Noctalia shell (Wayland only). The installer's own defaults
(kernel, firmware, fprintd, snapper, limine, NetworkManager) are deliberately not repeated.

Desktop bootstrap includes `virt-viewer` for virtual machine consoles alongside Remmina.
On native Windows, mise installs shared command-line tools, including Umber.

Nothing secret lives here. See [Secrets](#secrets).

## Layout

| Path | What it is |
| --- | --- |
| `mise.toml` | Checkout entry point. The shared configuration is in `.config/mise/config.toml`. |
| `mise.unix.toml` | Linux and macOS (loaded automatically): global setup and repo checks. |
| `mise.linux.toml` | Any Linux (loaded automatically): TPM, YubiKey, gpg and gopass setup, podman, tailscale, polkit. |
| `mise.arch.toml` | Arch and CachyOS, headless or desktop: the pacman and aur packages and the polkit PAM file. |
| `mise.desktop.toml` | A machine with a desktop: apps, greetd, the keyring, Voxtype, the Chrome policy. |
| `mise.fprint.toml` | A machine with a fingerprint reader: the PAM file that tries it first. |
| `mise.luks.toml` | Opt-in, for a LUKS root booted by Limine: the systemd initramfs drop-in for FIDO2 unlock, `rebuild-initramfs` and `enroll-fido2`. A machine that already boots the way it should leaves it out. |
| `mise.headless.toml` | Opt-in, for a machine without a desktop reached remotely: the `tern-remote` user service and the `linger` task. |
| `mise.macos.toml` | Default macOS profile (loaded automatically): Homebrew formulae and casks. A tool mise can install lives in mise `[tools]` instead; brew keeps libraries, apps, fonts and CLIs without a mise build. |
| `mise.macos-workstation.toml` | Opt-in macOS profile: additional Homebrew casks. |
| `mise.windows.toml` | Native Windows (loaded automatically): WinGet desktop apps and system packages, PowerShell 7, Windows Terminal, MSVC/SDK, Gpg4win, Podman with WSL 2, and mise shims. |
| `.config/mise/config.toml` | Shared mise settings, environment, and dotfile declarations. |
| `.config/mise/conf.d/dot-files-tools.toml` | Shared tool defaults, deployed into the global mise config so shims work outside this checkout. |
| `.config/mise/config.unix.toml` | Additional tools and shell settings for Linux and macOS, including Zage. |
| `system/windows/mise-config.toml` | Native Windows user tools: secrets, runtimes, language servers, Kubernetes and cloud CLIs, Podman Compose, coding agents, and terminal tools. |
| `.config/mise/config.linux.toml`, `config.desktop.toml`, `config.headless.toml`, `config.macos.toml` | Linux-wide, desktop-only AppImages, headless-only `tern-remote`, macOS-only (git credential helpers, pinentry-mac gpg-agent). `config.toml` deploys each only where its OS or environment applies, because bootstrap reads every mise config it deploys whatever environment is selected. |
| `.miserc.toml`, `.config/mise/miserc.toml` | Turn on `auto_env` in the checkout and after global deployment. `arch`, `ubuntu`, `desktop`, `headless`, `fprint` and `luks` cannot be detected, so you choose them per machine (below). |
| `.config/` and `.local/` | Dotfiles, symlinked or copied into `~` by `mise dot apply`. |
| `.zshrc`, `.zsh_plugins.txt`, `.p10k.zsh` | Shell (zsh, antidote, powerlevel10k). The same files are used on macOS. |
| `.config/powershell/profile.ps1` | Startup settings loaded by the PowerShell 7 profile on Windows. |
| `system/` | System configuration and scripts used by `mise bootstrap`. |
| `hk.pkl` | Checks and git hooks ([hk](https://hk.jdx.dev)). Run them with `mise run check`. |

## New machine (Linux and macOS)

From the checkout, use `mise dot apply` followed by `mise bootstrap`. Select the Linux machine's
environments with `-E`. For example, on an Arch desktop:

```bash
mise -E arch,desktop dot apply
mise -E arch,desktop bootstrap --save-env
```

Use `arch,headless` on a headless Arch machine or `ubuntu` on Ubuntu. Add `fprint` and `luks`
only where they apply (galileo uses `arch,desktop,fprint,luks`). `--save-env` persists the
selection for subsequent runs.

On macOS, Homebrew must already be installed. `mise bootstrap` loads the default macOS profile
automatically. To also install the optional workstation apps, run
`mise -E macos-workstation bootstrap --save-env`.

`mise bootstrap packages prune --manager brew` removes packages not declared by the active
profiles. Keep `macos-workstation` active when pruning if you want to keep its apps.

`mise dot apply` links the global mise config and deploys Linux user units before bootstrap
enables them. It will not overwrite a conflicting regular file unless you pass `--force`.
On Linux, it also reloads user systemd units so Quadlets are generated before bootstrap inspects
their services. Run it again after adding a Quadlet or changing a user unit. Bootstrap installs
the tools and sets up the Zage user service.

### Machine-specific enrollment and logins

These steps need account access or hardware and aren't part of unattended bootstrap.
**Log out and back in first**: bootstrap adds you to the `tss` and `input` groups, and the TPM and
Voxtype need them.

1. `mise run seal-keyring`: seal the login keyring password to the TPM. Needs the keyring password.
2. **GPG.** Copy `~/.gnupg` from a machine with the keys, remove the lock files and sockets
   that came with it (see [GPG and gopass](#gpg-and-gopass)), then `mise run seal-gpg`.
3. **YubiKeys.** `mise run register-u2f` (touch each key in turn; any one registered key then
   satisfies a polkit prompt). `yubikey-drill` runs the monthly check by hand; do it once now.
4. **fnox.** `~/.config/fnox/config.toml` is not in the repo; restore it from another machine.
   Then create this machine's TPM key (`age-plugin-tpm --generate -o ~/.config/fnox/tpm.txt`),
   add its recipient to the config, and run `fnox reencrypt -p age` **on a machine that can already
   decrypt**. Recreate `~/.config/fnox/yubikey.txt` from the YubiKey's identity
   (`age-plugin-yubikey --identity`, add `--serial N` if several are plugged in). See
   [fnox keys](#fnox-keys-age-hardware-backed).
5. `mise run resolv-stub` and `mise run tailscale-up`: Tailscale MagicDNS and joining the tailnet.
6. `mise run voxtype-parakeet`: Right Ctrl push-to-talk, the Parakeet Ultra model, and the user service.
   That is what is in use now. `voxtype-setup` is the Qwen3-ASR alternative (the last one you run wins).
   `voxtype-gpu` is an optional Vulkan backend.
7. By hand: log in to Dropbox (the tray icon needs `libayatana-appindicator`, already installed).
8. Only with `luks`: `enroll-fido2` (a LUKS keyslot; **verify the flags first**, TODO in the task), then
   `rebuild-initramfs` after touching the mkinitcpio drop-in.

`mise tasks` lists every task. The ones not in the sequence above:

| Task | When |
| --- | --- |
| `check`, `hooks` | The repo's checks and the git pre-commit hook; see [Checks](#checks). |
| `rebuild-initramfs` | `luks` only. After the mkinitcpio drop-in changes. |
| `seal-keyring`, `seal-gpg` | Re-run after changing the keyring or GPG passphrase. |
| `register-u2f` | Re-run to change which YubiKeys are registered. It rewrites the whole file. |
| `docker-credential-gopass` | Build the Docker credential helper from the fork (branch `mine`) into `~/.local/bin`. Run after bootstrap; it needs Go from mise and the gopass store (`gopass clone https://github.com/casualjim/gopass`). |
| `helix-grammars` | Build Helix's tree-sitter grammars (slow). Config is tracked; `runtime/grammars` is build output and is not. The language servers named in `languages.toml` come from mise, except `systemd-lsp`, which is an OS package (TypeScript uses `tsc --lsp` from TypeScript 7). `gotmpl` uses the replacement source pinned by [Helix upstream](https://github.com/helix-editor/helix/pull/14746) because 25.07.1's source is unavailable. |
| `hindsight-install` | First time: `npx @vectorize-io/hindsight-coding-agents install all` (detects the agents), then the pi-mimir patch. Clones or fast-forwards `~/github/casualjim/pi-mimir` first (`pi-mimir-sync`). |
| `hindsight-update` | Update an existing or rsynced Hindsight, then re-apply the patch (`hindsight-patch`; an update wipes it). |
| `claude-code-config-sync` | Clone or fast-forward `casualjim/claude-code-config` and `bun install`. The Claude hooks in `~/.claude/settings.json` run from that exact path, so do this before using Claude Code on a new machine. |
| `codebase-memory-build` | Refuse active codegraph clients or workers, stop the idle native daemon, pull and build with the UI, then install. Restore a previously permanent daemon on success or failure. |
| `codebase-memory-install` | First time only: `codebase-memory-mcp install -y --hooks` (builds first). |
| `screensaver-install` | After desktop bootstrap: build `casualjim/omarchy-screensaver` branch `niri-screensaver` into `~/.local/bin`. Re-run to update. |
| `age-plugin-tpm-v2` | Arch. Runs from `mise bootstrap` (the `bootstrap` task) and rebuilds only when the pinned commit changes. Builds `age-plugin-tpm` from the leoncamel/age-plugin-tpm fork into `~/.local/bin`. It reads the `p256tagv2` stanzas age 1.4.0 writes, which the packaged 1.0.1 cannot, and adds post-quantum `age1tagpq1` keys. Remove once a release supports `age1tagpq1`. |

## Windows

Start in the inbox Windows PowerShell (5.1) with WinGet (App Installer) available:

```powershell
winget install --id Git.Git --exact
winget install --id jdx.mise --exact
```

Open a fresh, non-elevated Windows PowerShell under the account whose agents will run containers.
It should now see Git and mise on `Path`. Run:

```powershell
git clone https://github.com/casualjim/dot-files.git
Set-Location dot-files
mise dot apply
mise bootstrap
```

If WinGet reports unaccepted source agreements, run `winget list` interactively to review them
before retrying. Mise checks installed packages non-interactively. You can preview the bootstrap
with `mise bootstrap --dry-run`.

`mise bootstrap` installs PowerShell 7 (`pwsh.exe`) if missing and upgrades it to the latest stable
WinGet release on every normal run, without needing `--upgrade`. For a rerun, close PowerShell 7
sessions and invoke bootstrap from Windows PowerShell 5.1 so the installer can replace the old 7.x
files. Bootstrap also installs Visual Studio Build Tools (2026), LLVM and CMake, makes sure the
MSVC C++ workload and Windows SDK are present, and installs the mise tools. Installers may ask for
administrator approval or a restart.

The Windows desktop baseline includes editors and Git clients, browsers, communication apps,
password managers, sync clients, Yubico Authenticator, Tailscale, and media tools. See the exact app
list in `mise.windows.toml`. The user toolset in `system/windows/mise-config.toml` adds Python,
Rust with rust-analyzer, language servers, Kubernetes tools, Git LFS, and Pi, Codex, and Claude Code
alongside the shared Node, Go, Zig, and Helix setup. No Bash runtime is needed for the Windows
bootstrap. The Windows setup does not run Linux systemd/TPM services or macOS launch agents;
Headroom and the Hindsight login service are not provisioned on Windows.

Close all Windows Terminal windows and reopen Terminal from Start. Its default profile is now
**PowerShell** (7) for the standard packaged Windows Terminal. `pwsh` starts PowerShell 7 from
any other shell. Windows PowerShell 5.1 (`powershell.exe`) stays installed for compatibility.

Windows uses Podman for local Linux containers, matching rootless Podman on Linux and OrbStack on
macOS. Bootstrap installs Podman through WinGet and sets up WSL 2 if needed, without installing a
separate Linux distro. Windows may ask for administrator approval. If WSL setup requires a restart,
restart and rerun `mise bootstrap`; no separate WSL install command is needed.

Bootstrap creates and starts a rootless Podman machine under the current Windows account, leaving
existing machine and connection settings alone. Agents running under that account share the machine.
After a later reboot, run `podman machine start` if the machine is stopped, or rerun bootstrap.

Bootstrap also installs `podman-compose`. Use `podman compose` in Windows mise tasks; for example,
`mise exec -- podman compose up -d` starts the Compose project in the current directory. This uses
Podman, not Docker Desktop, and does not add a `docker` command.

Smoke test from a fresh PowerShell window:

```powershell
podman run --rm docker.io/library/alpine:latest echo 'Podman works'
mise exec -- podman compose version
```

### Windows secrets

Bootstrap installs `fnox`, the complete age distribution (`age`, `age-keygen`, `age-plugin-tag`),
`age-plugin-yubikey`, and `gopass` with Gpg4win. It checks that the tools are visible to mise. It
does not copy identities, initialize a new password store, or replace Git Credential Manager.

- **fnox:** Restore your encrypted configuration to `$HOME/.config/fnox/config.toml` and set its
  age `key_file` or named identity to one that can decrypt on Windows. For an existing YubiKey
  recipient, use the same YubiKey and its identity file. The Linux TPM identity cannot be copied
  to Windows; use another existing recipient or add a new recipient from a machine that can
  already decrypt. Use `mise exec -- fnox check` to check resolution without printing values.
- **gopass:** Import your existing GPG keys using Kleopatra or `gpg --import` from a trusted backup,
  then restore the existing store with `mise exec -- gopass clone <store-url>` if it isn't already
  present. Gpg4win handles passphrase prompts; the Linux TPM-sealed GPG session setup does not apply.

### Windows shells and editors

For native C/C++ builds, open **Developer PowerShell** or the **x64 Native Tools Command Prompt**
for that Visual Studio version to load `cl.exe`, the linker and the SDK. Use `mise exec` for
project tools if mise isn't activated in that shell. `mise install` alone installs the tools but
not the WinGet packages or the MSVC workload. Windows does not load the Unix toolset or run its
provisioning.

`mise dot apply` deploys the global mise tools, Jujutsu identity and Delta diff settings in
`%APPDATA%\jj\conf.d\50-dot-files.toml`, a Git config include that leaves Git Credential Manager
in place, and the Helix UI and theme with `pwsh` as its shell. It does not replace your primary mise,
Jujutsu, or Git config. Helix keeps its built-in language defaults on Windows rather than referencing
language servers from the Unix toolset.

Bootstrap refreshes mise shims and adds their directory to your user `Path`. It also adds a line to
PowerShell 7's `$PROFILE.CurrentUserAllHosts` to activate mise, enable PSReadLine prefix history
search, and add `ll` if it is not already defined. Existing profile contents are kept. Restart
already open editors and shells to pick up the changes.

From a new terminal outside the checkout, check `$PSVersionTable.PSVersion`, `jj config get user.name`,
and `jj config get merge-tools.delta.program` (should print `delta`, not `sh`). A Git-only clone is
not yet a Jujutsu workspace; run `jj git init --colocate` in that clone only if you want to use both
tools there.

On Windows, `jj config get working-copy.eol-conversion` should print `input`. Jujutsu normalizes
CRLF to LF when snapshotting text without forcing CRLF on checkout. It does not use Git's per-file
`.gitattributes` rules. This setting does not change Linux or macOS behavior.

## Day to day (Linux and macOS)

```bash
mise dot apply                # deploy configuration and user units before services are applied
mise bootstrap --dry-run      # preview; asks for sudo to inspect /etc
mise bootstrap                # apply
```

Edit files in this repo, not the copies in `~` (most are symlinks into here). A few are
copied instead, and need `mise dot apply` after a change: `btop.conf`, and the units and scripts
for the keyring, gpg-agent and yubikey-drill. Run `noctalia msg config-reload` after changing `.config/noctalia/config.toml`.

Bootstrap enables and starts `noctalia.service`. Systemd starts it with `graphical-session.target`,
orders it after `niri.service`, restarts it after a crash and stops it with the graphical session.
The shell runs in `session.slice`, protected by CachyOS's OOM policy. CachyOS already enables `systemd-oomd`;
keep its packaged thresholds rather than adding another OOM manager.
Noctalia holds a logind delay inhibitor to lock before sleep; no separate sleep-lock service is installed.

The desktop screensaver starts after 120 seconds idle, before the existing 300-second lock.
Noctalia stops it on activity or lock; the `screensaver.service` user unit is started on demand,
not enabled at login. Artwork lives in `.config/niri/screensaver.txt`. Run
`mise run screensaver-install`, `mise dot apply`, `systemctl --user daemon-reload`, then
`noctalia msg config-reload` after first installing it. To preview, run
`systemctl --user start screensaver.service`.

## Checks

On Linux and macOS, `hk.pkl` runs these on the repo's own files: `taplo` (TOML), `shellcheck` (the scripts), `zsh -n`
(`.zshrc`, `.p10k.zsh`), `rumdl` (Markdown), `xmllint` (fontconfig),
`niri validate` (KDL), the git and Ghostty config validators, `oxlint` (JavaScript, including the
polkit rule), and `betterleaks` plus `detect-private-key` for secrets, since this repo is public.
They only report; nothing rewrites your files.

```bash
mise run check    # every check on every file
mise run hooks    # install the git pre-commit hook in this clone
```

jj does not run git hooks, so `jj commit` skips the pre-commit hook. Run `mise run check` before
committing with jj. The check tools are declared in `mise.unix.toml`, so they are only active inside this repo.

## Things that will bite you

- **greetd is never restarted by bootstrap** (`on_change = "none"`). It runs your live session.
  Its drop-in (`system/etc/systemd/system/greetd.service.d/network-online.conf`) makes autologin wait for
  `network-online.target`, at most 60 s, so the session's apps do not start offline. It takes effect at the next boot.
- **mkinitcpio drop-in ordering (`luks` only).** The drop-in is `05-fido2-luks.conf` so it sorts before
  `10-limine-snapper-sync.conf`, which appends `sd-btrfs-overlayfs` to `HOOKS`. A later name
  would overwrite that.
- **`fontfeatures` in fontconfig hangs Pango apps.** `fonts.conf` must not append `fontfeatures`
  for the Mona Sans or Monaspace families. Ghostty hung at 100% CPU, and niri hung at login so
  the compositor was killed. Set stylistic sets in the app instead. This once needed a rescue boot.
- **The keyring unit needs the polkit rule** in `system/etc/polkit-1/`, or
  `systemd-creds decrypt` as a normal user is refused. The rule also allows `encrypt`, which the
  `seal-*` tasks need. The packaged `gnome-keyring-daemon.socket/.service` are masked on purpose.
- **polkit prompts take a fingerprint or a YubiKey touch**, then the password
  (`system/etc/pam.d/polkit-1`). `pam_faillock` locks the account for 10 minutes after 3 failed
  passwords, and the Noctalia prompt can count one typed password twice. Do not keep typing into a
  rejected prompt. `faillock --user ivan` shows the failures. `fprintd` also crashes now and then
  (`free(): invalid pointer`, not fixed upstream as far as we know); the 5 s fingerprint timeout
  keeps it from blocking the prompt.
- **What lives in `.zshrc` and what in mise.** Environment variables, PATH entries and most
  aliases are in `.config/mise/config.toml` and `config.unix.toml` (Linux-only ones in `config.linux.toml`). They
  apply once the oh-my-zsh `mise` plugin has activated mise, partway through `antidote load`,
  so anything needed earlier stays in `.zshrc` (`TERM`, history, `ZSH_CACHE_DIR`, the macOS
  Homebrew PATH). The `eza` aliases also stay there: the oh-my-zsh `eza` plugin loads after
  `mise` and would override `ls`, `ll` and `la`.
- **Voxtype's config is captured as tasks, not as a file.** It lives in `~/.config/voxtype/config.toml`,
  which Voxtype rewrites atomically, so a symlink would not survive. `voxtype-config` sets the hotkey
  (Right Ctrl, push to talk) and turns its own OSD off, and `voxtype-parakeet` or `voxtype-setup` set
  the engine and model. Together they reproduce every non-default setting (`voxtype config` shows the
  resolved result).
- **`airpods` Noctalia plugin** needs a patched librepods fork. The CachyOS package is upstream
  and is not enough, so it is not installed.
- **ssh prefers ML-DSA host keys on Arch** (`/etc/ssh/ssh_config.d/10-pq.conf`). A host that offers an
  ML-DSA key this client has not seen yet fails with "REMOTE HOST IDENTIFICATION HAS CHANGED", even though
  its ed25519 key is still the one you trust. Connect once with
  `ssh -o HostKeyAlgorithms=ssh-ed25519,ssh-mldsa44-ed25519 <host> true`: that verifies the known ed25519 key,
  and `UpdateHostKeys` records the ML-DSA key (it skips types missing from `HostKeyAlgorithms`, so both are
  listed). Later logins use ML-DSA. A plain login after the host's sshd is reloaded, before the drop-in lands,
  does the same.

## Updating

From this checkout, run `mise run update` on an Arch machine, desktop or headless. It checks for outdated items
before running updates sequentially. A failed or incomplete check stops the task before any updates. An update
failure stops later actions. Rerun after resolving the failure; interactive package prompts remain available.
The updater task, scripts and Noctalia adapter are declared only in the Linux mise configs.
Direct script entrypoints reject other operating systems before probing or changing anything.

- Runs `arch-update` on the desktop, retaining Cachy-Update's checks and prompts, or `paru -Syu` on a headless machine,
  when repository or AUR packages are outdated.
- Disables `arch-update.timer` through bootstrap and its separate tray through an XDG autostart `Hidden=true`
  override. Log out once after applying if that tray is already running.
- Updates mise itself and outdated global tools, respecting configured version constraints. The repo's own check
  tools (`mise.unix.toml`: hk, oxlint, taplo, ...) are not upgraded; bump them by hand when you want to.
- Runs `podman auto-update` when containers are outdated. The existing auto-update timer remains enabled.
- Updates only changed Noctalia plugin sources and source builds.
- Updates Hindsight only when its installed package is outdated. Reapplies its compatibility patch after
  Hindsight staging or when a pi-mimir update changes the patcher.
- Rebuilds Helix grammars when the check finds them stale or Helix is updated.
- Runs `antidote update` when a zsh plugin bundle is behind its upstream branch (pinned bundles are skipped).
- Builds codebase-memory last: it refuses while any client holds the daemon, including Tern and its background
  service, so close Tern before updating or rerun once it is closed. Everything else is already done by then.

The update task attempts the Hindsight compatibility patch even when staging fails and reports the failure.
The standalone `hindsight-update` task also synchronizes pi-mimir first.
If compatibility patching fails, the next check reports that pending work; retry does not restage Hindsight.
Grammar checks inspect configured overrides; a Helix version update refreshes bundled grammars too.

Codebase-memory updates use its native `daemon status`, `stop` and `start`, not a systemd service.
Attached clients and other codegraph processes block the update before source changes.
When the installed source revision is current, the updater skips codegraph maintenance entirely.
The task waits for shutdown, checks for new processes again before replacement, and leaves the installed
binary untouched if building or checking the candidate fails. Keep coding-agent sessions closed throughout
maintenance: the shell task cannot prevent a new client from starting between its final check and replacement.

The Noctalia System Updates Manager uses one external `Dotfiles` adapter. Its update button opens
Ghostty and runs this task once, preserving interactive prompts and the actual task exit status.
Close the terminal after reading the result. Closing it before completion reports failure.
Built-in adapters are disabled; plugin sources are not modified.

`python3 ~/.local/bin/dotfiles-update-check` lists known updates with installed and available versions.
It checks Arch/AUR packages, mise, rootless auto-update containers, Noctalia sources, antidote bundles, Hindsight
and source builds.
Pi-mimir is consumed directly from its checkout. Its check follows the configured upstream branch and
compares Git ancestry: an equal or locally ahead checkout is not an update. Known divergence reports an error.
Successful binary-build and dependency-install tasks record installed revisions under
`$XDG_STATE_HOME/dotfiles/updates` (default `~/.local/state/dotfiles/updates`). Existing builds stay unknown
until their next successful explicit source task; checkout revisions are not treated as installed binaries.

Read the adapter's `INCOMPLETE` notice when a probe fails or an installed revision is unknown.
The upstream panel can still say up to date when its update count is zero, even after a failed check;
that headline is not proof of a complete check. Noctalia source revisions describe the source catalog,
not held-back plugins whose API requires a newer shell.

Isolated checks without live upgrades:
`python3 tests/update.py`, `python3 tests/update-check.py`, `python3 tests/update-checkouts.py`,
`python3 tests/update-launch.py`, `python3 tests/hindsight-update.py`, and `python3 tests/codebase-memory-update.py`.
The Hindsight regression uses the pi-mimir checkout and an installed Node to patch an isolated runtime fixture.

On the desktop, run inside the graphical session so Noctalia IPC is available. A machine without Noctalia is
treated as headless: it skips the Noctalia plugin and screensaver checks. Arch and CachyOS only, not macOS or Ubuntu.
Tern and its components, Claude Code, Codex, pi and other self-updating apps keep their own
update ownership. No automatic config migration, orphan removal or reboot. Review `.pacnew` files with
`sudo pacdiff` and reboot after kernel or core system updates.

## Secrets

Never committed (see `.gitignore`): `*.cred` (TPM-sealed credentials, tied to one machine's
TPM) and `*.age`, `*.key`. After a TPM change or a new machine, re-seal with
`mise run seal-keyring` and `mise run seal-gpg`. The fnox, YubiKey and U2F files live under
`~/.config/fnox` and `~/.config/Yubico`, outside this repo.

### fnox keys (age, hardware-backed)

fnox's age provider encrypts to several recipients. None of the private keys is a plain file:

- **TPM** (`~/.config/fnox/tpm.txt`, `age1tag1…`): the everyday key. Bound to this machine's TPM,
  unlocks without a prompt. Create it with `age-plugin-tpm --generate -o ~/.config/fnox/tpm.txt`.
  `age-plugin-tag` (from the `age` release tarball, in mise) is needed to encrypt to it.
- **YubiKey** (`~/.config/fnox/yubikey.txt`, `age1yubikey1…`): the recovery key. A PIN once per
  session and a touch every time. Create it with
  `age-plugin-yubikey --generate --name fnox-recovery --pin-policy once --touch-policy always`
  (add `--serial N` if several keys are plugged in) and save the identity it prints.
- The other recipients belong to other machines. After changing the list, run
  `fnox reencrypt -p age`.

The identity files are untracked: they name a serial and a slot, or hold a key blob wrapped by one
machine's TPM. A TPM key is useless on another machine, so keep the YubiKey recipient in the list.

On the desktop, because the PIN is long and rarely typed, `yubikey-drill` (a user timer, `yubikey-drill.timer`)
opens a terminal once a drill is more than 25 days old and keeps asking daily until it is done.
It decrypts a canary file with the YubiKey: one PIN attempt, one touch. Run it by hand any time
with `yubikey-drill`. Three wrong PINs block the PIN, so stop after one miss.

### GPG and gopass

gpg-agent is unlocked at login the same way as the keyring, from a TPM-sealed credential:

1. Copy `~/.gnupg` from a machine that has the keys (`rsync -aHz host:.gnupg ~`). Then delete the
   lock files and socket stubs that came with it (`public-keys.d/.#lk*`, `pubring.db.lock`,
   `S.*`), or `gpg` waits forever on a lock held by a process on the other machine.
2. `mise dot apply`, then `mise bootstrap` (enables `gpg-agent-pass.service`).
3. `mise run seal-gpg` asks for the passphrase once and seals it to this TPM.

At login `gpg-agent-pass` presets the passphrase for the encryption subkey only. gopass can then
decrypt without a prompt, and nothing can sign with the key. `gpg-agent.conf` allows presetting and
caches for a day (a week at most); `systemctl --user restart gpg-agent-pass` after that.

On a headless machine linger starts the unit with no local session, so the polkit rule cannot match. There the unit
loads the credential itself (`gpg-agent-pass.service.d/headless.conf`), and `mise run seal-gpg` seals it user-scoped.

## Keeping copies in step

Most dotfiles are symlinks, so an edit lands in the repo by itself. Some are `copy` entries because the app that owns
the file rewrites it (Tern settings, `mimeapps.list`, the world-clock zones, systemd units). For those, `mise dot apply`
only goes repo to live. `dotfiles-sync-back.service` (a user service, from `mise.linux.toml`) watches the live files
and, when one is newer than and different from its repo source, copies it back. It changes the working copy only:
review with `jj diff` and commit. A source you edited but have not applied is newer than its live file, so it is
never overwritten. Run `dotfiles-sync-back` by hand to sync once. When you add or remove a copy entry in the
global mise config, the watcher notices (it also watches the repo directory behind that config), exits, and
systemd starts it again with the new list. (`mise dot save` is something else: a checkpoint in mise's local
history.)

Noctalia's Settings window writes to `~/.local/state/noctalia/settings.toml`. That file is a symlink into this repo:
Noctalia writes through a symlink and keeps it, so GUI changes need no sync-back.

## Services that run at login

Besides the desktop pieces, user services are declared in `mise.linux.toml`:

- `codebase-memory-mcp.service` is a Linux-only oneshot startup request for the native daemon.
  An already-active daemon counts as success; the unit does not adopt it, retry it, or stop clients.
  `active (exited)` records a completed startup request, not daemon health; use the native `daemon status`.
  The unit is skipped until the binary exists (`mise run codebase-memory-build`).
- `headroom.service` is generated by podman from the Quadlet `.config/containers/systemd/headroom.container`
  (a rootless container on `127.0.0.1:8788`, state in `~/.local/state/headroom`). Quadlet units cannot be
  enabled, so mise only keeps it running; its `[Install]` section wires it to login.
- `otel-desktop-viewer.service` runs `ghcr.io/ctrlspice/otel-desktop-viewer:latest` as a rootless Quadlet.
  UI: `http://127.0.0.1:8376`; OTLP gRPC: `127.0.0.1:4317`; OTLP HTTP: `http://127.0.0.1:4318`.
  All published ports bind only to IPv4 loopback. The existing Podman timer handles image updates.
- `tern-remote.service` (headless only) serves Tern's remote sessions. `tern remote install --user` wrote it; the
  repo keeps a copy. Run `mise run linger` once so it and headroom start at boot without a login.

On macOS, headroom runs in OrbStack as the Compose project `.config/headroom/compose.yaml`, declared as
`[bootstrap.compose.headroom]` in `mise.macos.toml`: the same image on `127.0.0.1:8788`, state in `~/.headroom`.
`mise bootstrap` starts it and pulls a newer image each run.

## Coding-agent config is not tracked

The settings of Claude Code, Codex, pi and omp (`~/.claude`, `~/.codex`, `~/.pi`, `~/.omp`) change too
often and carry API keys, so they are deliberately **not** in this repo. A new machine gets them by copying the
config (not the history) from another machine. What is tracked is what goes on top: the install tasks
(`hindsight-install`, `codebase-memory-install`), the hooks repo (`claude-code-config-sync`), and
`~/.hindsight/coding-agent.json`. Session history is not carried over either; Hindsight is the shared memory.

The Hindsight token is not in `coding-agent.json` (a token there would override the variable). The hooks read
`HINDSIGHT_API_TOKEN`, filled from the fnox secret `HINDSIGHT_API_KEY` before any app starts, so desktop apps have it
too: on Linux by the `dev.mise.hindsight-token` user unit (before the graphical session), on macOS by the
`hindsight-token` LaunchAgent (`launchctl setenv` at login, log in `~/Library/Logs/hindsight-token.log`). Other
shells (ssh, headless) get it from `.zshrc`. `mise bootstrap` reruns either one whenever its definition changes.
Rotating the token changes neither, so after `fnox set -g HINDSIGHT_API_KEY` run
`systemctl --user restart dev.mise.hindsight-token` on Linux or
`launchctl kickstart -k gui/$(id -u)/dev.mise.hindsight-token` on macOS, then restart the agents.

## Tern

Tern is downloaded by hand from its private server (not yet released) and kept at `~/.local/bin/tern`. It
updates itself and the components it manages: `tern` (the terminal), `omp` (the coding agent), `ovfns`
(a copy-on-write filesystem) and `abkit` (the WebKit library it embeds). **Do not install any of those
with mise or pacman**, or two updaters will fight over the same files. Only `~/.config/tern/settings.json`
is tracked here, as a copy that `dotfiles-sync-back` keeps current (see below).

## Post-quantum migration (in progress)

Goal: every secret the machines hold is encrypted so that a future quantum computer cannot read what is recorded
today. The steps run in order, and each is verified before the next starts. An agent on any machine: read this
section first, do only your machine's steps, and update the tables when a step is done. Hardware steps (TPM,
YubiKey, Secure Enclave) run on the host. The agent sandbox has no `/dev/tpmrm0`, so ask the user to run them.

| Step | State |
| --- | --- |
| 1. SSH: `mlkem768x25519` key exchange, ML-DSA and P-384 host keys (`10-pq.conf` in `mise.arch.toml`) | Done. Deployed and verified on every machine. |
| 2. TPM plugin with hybrid keys: task `age-plugin-tpm-v2`, run by `mise bootstrap` on Arch | Done. Installed on galileo and euclides. |
| 3. fnox: move to hybrid recipients only, then re-encrypt | Every hybrid key is in `~/.config/fnox/config.toml`. Next: the round trip, then `fnox reencrypt -p age` |
| 4. gopass: move from GPG to age with hybrid recipients | After step 3 |

Hybrid keys are ML-KEM-768 + P-256 (`age1tagpq1…`), or ML-KEM-768 inside the Secure Enclave on the Mac.

| Key | Plugin | Notes |
| --- | --- | --- |
| TPM (Arch) | `age-plugin-tpm` from the leoncamel fork, pinned in `mise.arch.toml` | No PIN, so services can decrypt unattended. That is deliberate. |
| Secure Enclave (Mac) | `brew:age-plugin-se`, 0.3.0 or newer | |
| YubiKey (recovery) | `age-plugin-yubikey`, 0.6.0 or newer | Arch Linux ARM still ships 0.5.1, which cannot do hybrid keys |
| Encrypting to `age1tagpq1` | `age-plugin-tagpq`, in the `age` release that mise installs | |

**Do not re-encrypt early.** age labels hybrid recipients `postquantum` and will not mix them with classic ones.
Even if it did, one classic recipient left in the list would leave every file breakable. So fnox switches in one
re-encrypt, after every row in the status table below is done. Until then, keep the current recipients.

Recipients never go in this repo. Each machine appends its own to `~/.config/fnox/pq-recipients.txt`, a line
`# <machine> <key>` followed by the recipient. That file travels between machines the same way `config.toml` in
that directory does, by copying it. Take recipients from the generate output or from the hardware
(`age-plugin-yubikey --list`), not by re-deriving them from an identity file: identity files are not
integrity-protected.

### Per machine

Arch with a TPM:

1. `mise dot apply`, then `mise bootstrap`. Check that `~/.local/state/dotfiles/age-plugin-tpm.revision` matches
   `rev` in `mise.arch.toml`, and that `command -v age-plugin-tpm` is `~/.local/bin/age-plugin-tpm`.
2. Check that the current key still decrypts: `fnox get HINDSIGHT_API_KEY`.
3. Check that `_AGE_TPM_SIMULATOR` is not set anywhere. When it is set, the plugin silently uses a software TPM with
   a public seed, and the key protects nothing.
4. `age-plugin-tpm --generate -o ~/.config/fnox/tpm-pq.txt`, without `--pin`. Append the `age1tagpq1…` recipient
   it prints to `~/.config/fnox/pq-recipients.txt`.

Mac:

1. `mise dot apply`, then `mise bootstrap`.
2. `age-plugin-se keygen --pq --access-control=none -o ~/.config/fnox/se-pq.txt`. This is the Mac's first Secure
   Enclave key. `none` means no Touch ID prompt, so the `hindsight-token` launchd agent (`fnox get
   --non-interactive`) can decrypt at login, the same unattended model as the TPM key without a PIN. `--pq` always
   makes an `age1tagpq1…` recipient, the same type as the TPM and YubiKey keys. Append the `Public key:` it prints
   to `~/.config/fnox/pq-recipients.txt`.

YubiKey recovery key, once, on any machine with the key plugged in and `age-plugin-yubikey` 0.6.0 or newer:

1. `age-plugin-yubikey --generate --type tagpq --name fnox-recovery-pq --pin-policy once --touch-policy always`
   (`tagpq` is the default in 0.6.0; add `--serial N` if several keys are plugged in). Leave out `--slot` and
   `--force`, so it takes a free slot and cannot overwrite the current key. Save the identity as
   `~/.config/fnox/yubikey-pq.txt` and append the `age1tagpq1…` recipient from `age-plugin-yubikey --list` to
   `~/.config/fnox/pq-recipients.txt`.

Mark a row done when its recipient is in `pq-recipients.txt`. Add a row for any machine missing from the table.

| Machine | Key | State |
| --- | --- | --- |
| galileo | TPM | done |
| euclides | TPM | done |
| descartes | Secure Enclave | done |
| (any) | YubiKey recovery | done (generated on galileo) |

### Cutover (once, after every row is done)

Recipients (encrypt) and the identity (decrypt) are separate in fnox. `fnox reencrypt` decrypts every secret with
the identity, then encrypts it to the recipients. So during the switch each machine's identity file holds its old
key and its new key, and only the recipients change.

1. On every machine, put the new identity next to the old one in the file fnox decrypts with (`key_file`, or
   `~/.config/fnox/age.txt` by default): append the `AGE-PLUGIN-…` line of the `*-pq.txt` file. Keep the old line.
   `fnox get HINDSIGHT_API_KEY` must still work afterwards.
2. On one machine, set `recipients` to the `age1tagpq1…` keys only (drop every `age1tag1…` and `age1yubikey1…`;
   age refuses a mix). Existing secrets still decrypt, with the old key line.
3. Round trip on a throwaway secret: `fnox set PQ_CANARY "$(date)"`, copy the config to the other machines, then
   `fnox get PQ_CANARY` on every machine and once with the YubiKey identity. This settles whether fnox needs
   `age-plugin-tagpq` on PATH and whether the Secure Enclave stanza works with the others.
4. `fnox reencrypt -p age --dry-run`, then `fnox reencrypt -p age`. Copy the config to the other machines.
5. Once every machine decrypts the re-encrypted config, remove the old key line from each identity file and
   `fnox remove PQ_CANARY`.
6. Update [fnox keys](#fnox-keys-age-hardware-backed) to describe the new keys, and mark step 3 done.

gopass comes after that. Run `gopass convert --crypto age --move=false` on a copy, add the hybrid recipients with
`gopass recipients add`, and check that every machine decrypts. Then cut over and rotate the long-lived secrets,
because the old GPG ciphertext stays in git history. Still open: whether gopass's age backend can decrypt with
hardware plugin identities, or only encrypt to them.

## Not done yet

- The fnox secrets are readable by any process running as you. A lease-style system (fnox has
  `lease`) would limit that.
- `enroll-fido2` has unverified flags.
- Zed settings and the btop themes are not captured.
- Ubuntu (apt) still needs its package list, as `mise.ubuntu.toml`.
