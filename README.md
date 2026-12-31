# server-setup

Persönliches Linux-Setup für Fish. Installiert nur fehlende Programme und ändert weder die Login-Shell noch die vorhandene `config.fish`.

## Starten

Als normaler Benutzer mit `sudo`-Rechten ausführen, nicht in einer Root-Shell. Benötigt Bash, sudo, gültige CA-Zertifikate und für den Download curl oder wget. Die Einzeiler funktionieren auch aus Fish. Das Skript wird zuerst vollständig heruntergeladen und nicht dauerhaft gespeichert.

**Nur prüfen:**

```sh
bash -c 's=$(curl -qfsS https://raw.githubusercontent.com/georgs77/server-setup/main/install.sh) && sudo bash -s -- --dry-run <<<"$s"'
```

**Installieren:**

```sh
bash -c 's=$(curl -qfsS https://raw.githubusercontent.com/georgs77/server-setup/main/install.sh) && sudo bash -s <<<"$s"'
```

Ohne curl: `curl -qfsS` durch `wget -O-` ersetzen. Wenn beides fehlt, lässt sich die Datei von einem anderen Rechner per `scp` übertragen und mit `sudo bash install.sh` starten.

**Vertrauen:** `main` kann sich ändern. Vor dem Ausführen als root [install.sh](install.sh) prüfen und für einen reproduzierbaren Aufruf `main` in der URL durch die vollständige geprüfte Commit-ID ersetzen. Der Dry-Run zeigt geplante Änderungen, prüft aber nicht die Erreichbarkeit von Paketquellen.

## Was eingerichtet wird

- Fish, zoxide (`z` und `zi`), fzf für `zi`, Neovim (`nvim`), Vim, curl, wget, rsync, btop, ripgrep (`rg`), Yazi und bat. Wo das Paket nur `batcat` bereitstellt, funktioniert `bat` in Fish trotzdem.
- Alt/Option oder Strg + ←/→ sowie Alt+B/F springen wortweise. Alt/Option + Rücktaste löscht das vorherige Wort. Das Terminal muss die entsprechenden Tastenfolgen an den Server weitergeben.
- Nur der aufrufende Benutzer erhält `~/.config/fish/conf.d/server-setup.fish`. Änderungen werden ohne Root-Rechte geschrieben. Gleichlautende Dateien bleiben unangetastet, bei abweichendem Inhalt bricht das Skript ab. Eigene Ergänzungen gehören in `config.fish`. Zum Rückbau der Shell-Einstellungen die Setup-Datei aus `conf.d` verschieben.
- Zum Start `fish` eingeben oder eine neue Fish-Sitzung öffnen. Beispiel: `cd /var/log`, `cd ~`, `z log`.

## Grenzen

Geprüft in frischen Containern mit Debian 12, Debian 13 und Ubuntu 24.04. Auch DNF, Zypper und Pacman sind vorgesehen, aber nicht mit jeder Distribution getestet. Die aktivierten Paketquellen müssen alle benötigten Pakete anbieten. Auf Arch wird eine aktuelle Paketdatenbank vorausgesetzt. Keine zusätzlichen Repositories, kein pauschales Systemupgrade.

Geprüft werden ausführbare Programme in den üblichen Systempfaden (`/usr/local/{sbin,bin}`, `/usr/{sbin,bin}`, `/sbin`, `/bin`), nicht private Installationen wie `~/.cargo/bin`. Es gibt keine automatische Aktualisierung vorhandener Tools. Außer bei Pacman wird ein fehlendes Yazi für x86_64 oder ARM64 aus dem [offiziellen Release](https://github.com/sxyazi/yazi/releases/tag/v26.9.1) geladen, mit der hinterlegten SHA-256-Prüfsumme abgeglichen und unter `/usr/local/bin/yazi` abgelegt. Dazu werden bei Bedarf unzip und CA-Zertifikate installiert.

Beim ersten Fehler stoppt der Ablauf. Bereits abgeschlossene Schritte werden nicht zurückgerollt. Ursache beheben und denselben Befehl erneut ausführen.

## Integrationstest

Nur in einem frischen, wegwerfbaren Docker-Container aus dem Projektverzeichnis ausführen. Der Test legt darin einen Testbenutzer mit sudo-Rechten an und provoziert absichtlich einen APT-Fehler und einen Dateikonflikt.

```sh
docker run --rm -v "$PWD:/work:ro" -w /work debian:trixie-slim bash tests/debian.sh
```
