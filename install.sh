#!/usr/bin/env bash
# Linux-Server einrichten. Aufruf: sudo bash install.sh [--dry-run]
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
step=Vorbereitung
on_error() { printf 'Abbruch: %s (Zeile %s, Status %s)\n' "$step" "$2" "$1" >&2; exit "$1"; }
trap 'on_error "$?" "$LINENO"' ERR
die() { printf 'Abbruch: %s\n' "$*" >&2; exit 1; }
has() { type -P "$1" >/dev/null; }
present() { has "$1" || { [[ $1 == bat ]] && has batcat; }; }

dry=0
if (( $# == 1 )) && [[ $1 == --dry-run ]]; then
    dry=1
elif (( $# )); then
    die 'Aufruf: sudo bash install.sh [--dry-run]'
fi
[[ $EUID == 0 && -n ${SUDO_USER:-} && ${SUDO_UID:-0} != 0 ]] || die 'Bitte als normaler Benutzer mit sudo aufrufen.'
[[ $(uname -s) == Linux ]] || die 'Nur für Linux.'
for manager in apt-get dnf zypper pacman; do
    if has "$manager"; then break; fi
done
has "$manager" || die 'Kein unterstützter Paketmanager gefunden.'
printf 'Benutzer: %s | Paketmanager: %s | Dry-Run: %s\n' "$SUDO_USER" "$manager" "$dry"

packages=()
commands=()
need() {
    local cmd=$1 pkg=${2:-$1}
    if present "$cmd"; then
        printf 'Vorhanden: %s\n' "$cmd"
    else
        printf 'Fehlt: %s (%s)\n' "$cmd" "$pkg"
        packages+=("$pkg")
        commands+=("$cmd")
    fi
}

need fish
need zoxide
need fzf  # Interaktive Verzeichnissuche mit zi
need nvim neovim
if [[ $manager == dnf ]]; then need vim vim-enhanced; else need vim; fi
need curl
need wget
need rsync
need btop
need rg ripgrep
need bat

asset=''
if has yazi; then
    printf 'Vorhanden: yazi\n'
elif [[ $manager == pacman ]]; then
    need yazi
else
    version=v26.9.1
    arch=$(uname -m)
    case $arch in
        x86_64) digest=9b9c39decccf8cb0ff53a7d637d38f8a79d93bbd0099f4ea9c619ef6bb392f5d ;;
        aarch64) digest=dd569daecaae914185f295634109295ccd25c1b42b02eb89a74f651970024f2e ;;
        *) die "Yazi bitte zuerst für $arch manuell installieren." ;;
    esac
    asset=yazi-$arch-unknown-linux-musl
    printf 'Fehlt: yazi (GitHub-Release %s)\n' "$version"
    has sha256sum || die 'sha256sum fehlt.'
    need unzip
    if [[ ! -s /etc/ssl/certs/ca-certificates.crt && ! -s /etc/pki/tls/certs/ca-bundle.crt && ! -s /etc/ssl/ca-bundle.pem ]]; then
        packages+=(ca-certificates)
        printf 'Fehlt: CA-Zertifikate\n'
    fi
fi

fish_config() {
    # Alle Zugriffe im Home-Verzeichnis ohne Root-Rechte ausführen.
    sudo -H -u "$SUDO_USER" -- /bin/bash -euo pipefail -c '
        dir=$HOME/.config/fish/conf.d
        file=$dir/server-setup.fish
        if [[ -L $file || ( -e $file && ! -f $file ) ]]; then
            printf "Kein reguläres Ziel: %s\n" "$file" >&2
            exit 1
        fi
        if [[ -f $file ]]; then
            if cmp -s - "$file"; then
                printf "Unverändert: %s\n" "$file"
                exit 0
            fi
            printf "Abweichende Datei, bitte manuell prüfen: %s\n" "$file" >&2
            exit 1
        fi
        printf "Neue Fish-Konfiguration: %s\n" "$file"
        if (( $1 )); then exit 0; fi
        mkdir -p "$dir"
        new=$(mktemp "$dir/.server-setup.XXXXXXXX")
        trap '\''rm -f -- "$new"'\'' EXIT
        cat >"$new"
        fish --no-config -n "$new"
        ln -T "$new" "$file"
    ' bash "$dry" <<'FISH'
# server-setup: Die persönliche config.fish bleibt separat.
if not type -q bat; and type -q batcat
    function bat --wraps batcat
        command batcat $argv
    end
end

if status is-interactive
    bind \e\x7f backward-kill-word
    bind \e\b backward-kill-word

    bind \e\[1\;3C forward-word
    bind \e\[1\;5C forward-word
    bind \e\[1\;9C forward-word
    bind \e\[5C forward-word
    bind \e\e\[C forward-word
    bind \ef forward-word

    bind \e\[1\;3D backward-word
    bind \e\[1\;5D backward-word
    bind \e\[1\;9D backward-word
    bind \e\[5D backward-word
    bind \e\e\[D backward-word
    bind \eb backward-word

    zoxide init fish | source
end
FISH
}

if (( dry )); then fish_config; exit 0; fi
if (( ${#packages[@]} )); then
    step="Pakete: ${packages[*]}"
    case $manager in
        apt-get)
            export DEBIAN_FRONTEND=noninteractive
            apt-get -o APT::Update::Error-Mode=any update
            apt-get -y --no-install-recommends --no-upgrade --no-remove install "${packages[@]}"
            ;;
        dnf) dnf -y install "${packages[@]}" ;;
        zypper) zypper --non-interactive install --no-recommends "${packages[@]}" ;;
        pacman) pacman -S --needed --noconfirm "${packages[@]}" ;;
    esac
    for cmd in "${commands[@]}"; do
        present "$cmd" || die "Nach Installation fehlt: $cmd"
    done
fi

if [[ -n $asset ]] && ! has yazi; then
    step='Yazi herunterladen und prüfen'
    mkdir -p /usr/local/bin
    tmp=$(mktemp -d /usr/local/bin/.yazi.XXXXXXXX)
    trap 'rm -rf -- "$tmp"' EXIT
    curl -q --proto '=https' --proto-redir '=https' -fsSL -o "$tmp/release.zip" \
        "https://github.com/sxyazi/yazi/releases/download/$version/$asset.zip"
    printf '%s  %s\n' "$digest" "$tmp/release.zip" | sha256sum -c -
    unzip -p "$tmp/release.zip" "$asset/yazi" >"$tmp/yazi"
    chmod 755 "$tmp/yazi"
    ln -T "$tmp/yazi" /usr/local/bin/yazi
fi

step='Fish einrichten'
fish_config
printf 'Fertig. Mit fish eine neue Sitzung starten.\n'
