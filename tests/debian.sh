#!/usr/bin/env bash
# Run inside a fresh Debian/Ubuntu test container only (see README).
set -euo pipefail
[[ -f /.dockerenv && $EUID == 0 && $PWD == /work ]] || exit 2
export DEBIAN_FRONTEND=noninteractive
apt-get -qq -o APT::Update::Error-Mode=any update
apt-get install -qqy --no-install-recommends sudo >/dev/null
useradd -m -s /bin/bash demo
printf 'demo ALL=(ALL) NOPASSWD: ALL\n' >/etc/sudoers.d/demo
chmod 440 /etc/sudoers.d/demo
as_demo() { sudo -Hu demo -- "$@"; }
setup() { as_demo sudo bash /work/install.sh "$@"; }

before=$(dpkg-query -W | sha256sum)
plan=$(setup --dry-run)
printf '%s\n' "$plan"
for cmd in fish zoxide nvim vim curl wget rsync btop rg yazi bat fzf; do
    grep -qw "$cmd" <<<"$plan"
done
[[ $before == "$(dpkg-query -W | sha256sum)" && ! -e /home/demo/.config ]]
printf 'OK: dry-run\n'

# Real APT error before package installation. Nothing later may run.
hook=/etc/apt/apt.conf.d/99setup-test
printf 'APT::Update::Pre-Invoke { "exit 42"; };\n' >"$hook"
if setup; then printf 'Fehler wurde ignoriert!\n' >&2; exit 1; fi
rm "$hook"
[[ $before == "$(dpkg-query -W | sha256sum)" && ! -e /home/demo/.config ]]
printf 'OK: fail-fast\n'

conf=/home/demo/.config/fish/conf.d/server-setup.fish
as_demo mkdir -p /home/demo/.config/fish
as_demo touch /home/demo/.config/fish/config.fish
setup
for cmd in fish zoxide nvim vim curl wget rsync btop rg yazi fzf; do
    command -v "$cmd"
done
yazi --version
command -v bat || command -v batcat
printf 'OK: Installation\n'

[[ $(stat -c %U "$conf") == demo && ! -s /home/demo/.config/fish/config.fish ]]
[[ ! -e /root/.config/fish/conf.d/server-setup.fish ]]
as_demo env TERM=xterm fish -ic 'functions -q z zi; and bat --version; and bind \ef | string match -q "*forward-word*"; and bind \e\x7f | string match -q "*backward-kill-word*"'
printf 'OK: Fish mit zoxide, bat und Tastenkürzeln\n'

state=$(stat -c '%i %y' "$conf" /usr/local/bin/yazi)
printf 'APT::Update::Pre-Invoke { "exit 42"; };\n' >"$hook"
setup
[[ $(stat -c '%i %y' "$conf" /usr/local/bin/yazi) == "$state" ]]
printf 'OK: Zweitlauf ohne Update und ohne Neuschreiben\n'

printf '# eigene Anpassung\n' >>"$conf"
if setup; then exit 1; fi
grep -q 'eigene Anpassung' "$conf"
printf 'OK: Fremdänderungen geschützt\n'
