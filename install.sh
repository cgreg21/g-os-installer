#!/usr/bin/env bash
# install.sh : installe G-OS et son habillage depuis GitHub (Fedora ou CachyOS, GNOME 51).
#
#   ./install.sh                     tout installer
#   ./install.sh g-os icones         seulement ces parties
#   ./install.sh --uninstall [...]   retirer tout, ou seulement ces parties
#   ./install.sh --yes               sans confirmation
#
# Parties : g-os      extension GNOME Shell et widgets   (dépôts gef et g-os-v2)
#           theme     Rouge Encre, GTK et GNOME Shell    (dépôt rouge-encre)
#           icones    Ryu-Ink et curseurs Ryu-Katana     (dépôt ryu-ink)
#           keymap    clavier AZERTY Hybrid QWERTY       (dépôt AZERTY-Hybrid-QWERTY)
#           nautilus  fonctions en plus dans Fichiers    (dépôt nautilus-plus)
#           gdm       écran de connexion                 (dépôt rouge-encre)
#           plymouth  écran de démarrage                 (dépôt ryu-ink)
#
# À lancer sans sudo : le mot de passe est demandé pour les paquets, gdm et plymouth.
# Un dépôt privé demande une connexion préalable : gh auth login
# Autre source des dépôts : G_OS_GITHUB=<adresse> ./install.sh
set -euo pipefail

GITHUB_DEFAUT=https://github.com/cgreg21
GITHUB="${G_OS_GITHUB:-$GITHUB_DEFAUT}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
SRC="${XDG_CACHE_HOME:-$HOME/.cache}/g-os-installer"
XKB="${XDG_CONFIG_HOME:-$HOME/.config}/xkb"
SAUVEGARDES="${XDG_STATE_HOME:-$HOME/.local/state}/g-os-installer"
GNOME=51
UUID=g-os-2@greg.local
USER_THEME=user-theme@gnome-shell-extensions.gcampax.github.com
ARCHIVE=Ryu-Ink.tar.zst
TOUTES=(g-os theme icones keymap nautilus gdm plymouth)

titre() { printf '\n\033[1;31m▌\033[0m \033[1m%s\033[0m\n' "$*"; }
info()  { printf '  %s\n' "$*"; }
stop()  { printf 'Erreur : %s\n' "$*" >&2; exit 1; }

# --- Options ---------------------------------------------------------------

MODE=install
OUI=0
PARTIES=()
for arg in "$@"; do
  case "$arg" in
    --uninstall) MODE=uninstall ;;
    --yes|-y) OUI=1 ;;
    -h|--help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    g-os|theme|icones|keymap|nautilus|gdm|plymouth) PARTIES+=("$arg") ;;
    *) stop "option inconnue : $arg (voir --help)" ;;
  esac
done
if (( ${#PARTIES[@]} == 0 )); then PARTIES=("${TOUTES[@]}"); fi

veut() {
  local voulue partie
  for voulue in "$@"; do
    for partie in "${PARTIES[@]}"; do
      if [[ $partie == "$voulue" ]]; then return 0; fi
    done
  done
  return 1
}

confirmer() {
  local reponse
  if (( OUI )); then return 0; fi
  read -r -p "$1 [o/N] " reponse
  [[ $reponse =~ ^[oOyY]$ ]] || { echo "Annulé."; exit 1; }
}

# --- Contrôles -------------------------------------------------------------

controler() {
  (( EUID != 0 )) || stop "lancer ce script sans sudo, depuis ta session"
  [[ ! -e /.flatpak-info ]] || stop "ce terminal est dans un Flatpak (VS Code) : utiliser le terminal de GNOME"
  if command -v dnf >/dev/null; then SYSTEME=fedora
  elif command -v pacman >/dev/null; then SYSTEME=arch
  else stop "il faut Fedora ou CachyOS"; fi
  command -v gnome-shell >/dev/null || stop "il faut GNOME"
  if veut gdm && ! command -v gdm >/dev/null; then stop "GDM n'est pas installé : choisir les autres parties (voir --help)"; fi
  local version
  version=$(gnome-shell --version | grep -oE '[0-9]+' | head -n 1)
  # Le CSS de GDM remplace celui de GNOME : une autre version pourrait casser la connexion.
  [[ $version == "$GNOME" ]] || stop "prévu pour GNOME $GNOME, version trouvée : $version"
}

paquet_present() {
  if [[ $SYSTEME == fedora ]]; then rpm -q --whatprovides "$1"; else pacman -T "$1"; fi >/dev/null 2>&1
}

installer_paquets() {
  local paquets=() manquants=() paquet
  if [[ $SYSTEME == fedora ]]; then paquets_fedora; else paquets_arch; fi
  for paquet in "${paquets[@]}"; do
    paquet_present "$paquet" || manquants+=("$paquet")
  done
  if (( ${#manquants[@]} == 0 )); then return 0; fi
  titre "Paquets : ${manquants[*]}"
  if [[ $SYSTEME == fedora ]]; then
    sudo dnf install -y "${manquants[@]}"
  else
    sudo pacman -S --needed --noconfirm "${manquants[@]}" ||
      stop "paquets non installés : mettre le système à jour (sudo pacman -Syu), puis relancer"
  fi
}

node_trop_ancien() {
  ! command -v npm >/dev/null || (( $(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0) < 22 ))
}

# Les deux fonctions suivantes complètent le tableau « paquets » d'installer_paquets.
paquets_arch() {
  paquets+=(git curl)
  if veut icones; then paquets+=(zstd gtk-update-icon-cache); fi
  # gresource, qui lit le thème de GNOME Shell, est dans glib2-devel.
  if veut theme gdm; then paquets+=(python glib2-devel); fi
  if veut keymap; then paquets+=(python); fi
  if veut nautilus; then paquets+=(nautilus-python imagemagick libheif python-pillow); fi
  if veut plymouth; then paquets+=(plymouth); fi
  if veut g-os; then
    paquets+=(python zip vte4)
    if node_trop_ancien; then paquets+=(nodejs npm); fi
  fi
}

paquets_fedora() {
  command -v git >/dev/null || paquets+=(git-core)
  command -v curl >/dev/null || paquets+=(curl)
  if veut icones; then paquets+=(zstd gtk-update-icon-cache); fi
  if veut theme gdm keymap; then paquets+=(python3 glib2); fi
  if veut nautilus; then paquets+=(nautilus-python ImageMagick ImageMagick-heic python3-pillow); fi
  if veut plymouth; then paquets+=(plymouth-scripts plymouth-plugin-two-step dracut); fi
  if veut g-os; then
    paquets+=(zip glib2 vte291-gtk4)
    if node_trop_ancien; then paquets+=(nodejs npm); fi
  fi
}

# --- Téléchargements -------------------------------------------------------

gh_connecte() {
  [[ $GITHUB == "$GITHUB_DEFAUT" ]] && command -v gh >/dev/null && gh auth status >/dev/null 2>&1
}

# Clone un dépôt, ou remet sa copie de travail au niveau de GitHub.
depot() {
  local nom=$1 dossier="$SRC/$1" git=(git)
  if gh_connecte; then
    git+=(-c credential.helper= -c 'credential.helper=!gh auth git-credential')
  fi
  export GIT_TERMINAL_PROMPT=0
  if [[ -d $dossier/.git ]]; then
    "${git[@]}" -C "$dossier" fetch -q --depth 1 "$GITHUB/$nom.git" HEAD &&
      git -C "$dossier" reset -q --hard FETCH_HEAD
  else
    "${git[@]}" clone -q --depth 1 "$GITHUB/$nom.git" "$dossier"
  fi || { echo "Erreur : dépôt $nom inaccessible (s'il est privé : gh auth login)" >&2; return 1; }
  info "$nom $(git -C "$dossier" log -1 --format='%h du %cs')"
}

telecharger() {
  local depots=() pids=() nom pid echec=0
  if veut g-os; then depots+=(gef g-os-v2); fi
  if veut theme gdm; then depots+=(rouge-encre); fi
  if veut icones plymouth; then depots+=(ryu-ink); fi
  if veut keymap; then depots+=(AZERTY-Hybrid-QWERTY); fi
  if veut nautilus; then depots+=(nautilus-plus); fi
  titre "Dépôts GitHub"
  mkdir -p "$SRC"
  for nom in "${depots[@]}"; do depot "$nom" & pids+=($!); done
  for pid in "${pids[@]}"; do wait "$pid" || echec=1; done
  (( echec == 0 )) || exit 1
  if veut icones; then telecharger_icones; fi
}

somme_icones() { cut -d ' ' -f 1 "$SRC/ryu-ink/$ARCHIVE.sha256"; }

# Les icônes pèsent trop lourd pour git : elles sont jointes à la dernière version publiée.
telecharger_icones() {
  local archive="$SRC/$ARCHIVE" somme
  somme=$(somme_icones)
  if [[ $(cat "$DATA/icons/Ryu-Ink/.g-os-installer" 2>/dev/null) == "$somme" ]]; then return 0; fi
  if echo "$somme  $archive" | sha256sum --check --status 2>/dev/null; then return 0; fi
  info "$ARCHIVE (plusieurs centaines de Mo)"
  if gh_connecte; then
    gh release download --repo "${GITHUB#https://github.com/}/ryu-ink" --pattern "$ARCHIVE" --output "$archive" --clobber
  else
    curl -fL --progress-bar -o "$archive" "$GITHUB/ryu-ink/releases/latest/download/$ARCHIVE"
  fi || stop "téléchargement de $ARCHIVE impossible"
  echo "$somme  $archive" | sha256sum --check --status || stop "$ARCHIVE est abîmée ou ne correspond pas au dépôt"
}

# --- Constructions ---------------------------------------------------------

# Lance une commande dans un dossier ; son journal n'est montré qu'en cas d'échec.
construire() {
  local nom=$1 dossier=$2 journal="$SRC/journaux/$1.log"
  shift 2
  if ! (cd "$dossier" && "$@") >"$journal" 2>&1; then
    tail -n 20 "$journal" >&2
    echo "Erreur : construction de $nom (journal : $journal)" >&2
    return 1
  fi
}

npm_construire() { npm ci --no-audit --no-fund && npm run "$1"; }

# « gef package » relance tout script « package » qui ne se réduit pas à lui : celui de
# reclock, qui copie aussi sa licence, tournerait sans fin. La licence est donc copiée ici.
construire_widget() {
  npm pkg set scripts.package='gef package' && npm_construire package || return 1
  if [[ -f LICENSE ]]; then cp LICENSE dist-widget/*/; fi
}

construire_g_os() {
  local depot="$SRC/g-os-v2" version dossier nom echec=0
  ZIP="$depot/g-os/build/$UUID.shell-extension.zip"
  version="$(git -C "$SRC/gef" rev-parse HEAD) $(git -C "$depot" rev-parse HEAD)"
  if [[ -f $ZIP && $(cat "$SRC/g-os.version" 2>/dev/null) == "$version" ]]; then
    info "g-os déjà construit"
    return 0
  fi
  rm -f "$SRC/g-os.version"
  # nvm refuse de marcher avec cette variable, que VS Code en Flatpak laisse parfois.
  unset NPM_CONFIG_PREFIX
  info "gef"
  construire gef "$SRC/gef" npm_construire build
  info "widgets"
  for dossier in "$depot"/g-os-widget-*/; do
    # Quatre constructions à la fois.
    while (( $(jobs -rp | wc -l) >= 4 )); do wait -n || echec=1; done
    construire "$(basename "$dossier")" "$dossier" construire_widget &
  done
  while (( $(jobs -p | wc -l) > 0 )); do wait -n || echec=1; done
  (( echec == 0 )) || exit 1
  # Prend les widgets construits ici, au lieu de les télécharger.
  {
    echo '{'
    for dossier in "$depot"/g-os-widget-*/; do
      nom=$(basename "$dossier")
      printf '"%s": "../%s/dist-widget/%s",\n' "${nom#g-os-widget-}" "$nom" "${nom#g-os-widget-}"
    done | sed '$ s/,$//'
    echo '}'
  } > "$depot/g-os/widgets.local.json"
  info "extension"
  construire g-os "$depot/g-os" npm_construire package
  [[ -s $ZIP ]] || stop "paquet g-os absent : $ZIP"
  echo "$version" > "$SRC/g-os.version"
}

preparer() {
  titre "Construction"
  mkdir -p "$SRC/journaux"
  if veut g-os; then construire_g_os; fi
  if veut theme gdm; then
    info "Rouge Encre"
    # Refait le CSS pour le GNOME installé et copie le fond d'écran actuel pour GDM.
    construire rouge-encre "$SRC/rouge-encre" python3 -I "$SRC/rouge-encre/build.py"
  fi
}

# --- Installation ----------------------------------------------------------

# Écrit dans les réglages plutôt que d'appeler « gnome-extensions enable », qui refuse
# une extension que le Shell n'a pas encore vue (elle ne l'est qu'à la session suivante).
extension() {
  python3 -I - "$1" "$2" <<'EOF'
import ast, subprocess, sys
action, uuid = sys.argv[1:]
def lire(cle):
    texte = subprocess.check_output(["gsettings", "get", "org.gnome.shell", cle], text=True)
    return ast.literal_eval(texte.strip().removeprefix("@as "))
def ecrire(cle, valeur):
    subprocess.check_call(["gsettings", "set", "org.gnome.shell", cle, str(valeur)])
actives, inactives = lire("enabled-extensions"), lire("disabled-extensions")
if action == "activer":
    if uuid not in actives:
        ecrire("enabled-extensions", actives + [uuid])
    if uuid in inactives:
        ecrire("disabled-extensions", [u for u in inactives if u != uuid])
    ecrire("disable-user-extensions", "false")
elif uuid in actives:
    ecrire("enabled-extensions", [u for u in actives if u != uuid])
EOF
}

installer_g_os() {
  titre "G-OS"
  gnome-extensions install --force "$ZIP"
  extension activer "$UUID"
  info "extension installée et activée"
}

installer_theme() {
  titre "Thème Rouge Encre"
  # rouge-encre-scheme cherche User Themes dans le dossier personnel.
  if [[ ! -d $DATA/gnome-shell/extensions/$USER_THEME ]]; then
    local zip="$SRC/user-theme.zip"
    curl -fsSL -o "$zip" "https://extensions.gnome.org/download-extension/$USER_THEME.shell-extension.zip?shell_version=$GNOME" ||
      stop "téléchargement de l'extension User Themes impossible"
    gnome-extensions install --force "$zip"
  fi
  extension activer "$USER_THEME"
  bash "$SRC/rouge-encre/install.sh" --yes --watch
  # La variante claire ou sombre est choisie par le service rouge-encre-scheme.
  gsettings set org.gnome.desktop.interface gtk-theme RougeEncre
}

# Met un thème d'icônes en place ; garde une sauvegarde s'il ne vient pas de ce script.
poser_icones() {
  local nouveau=$1 nom=$2 version=$3 cible="$DATA/icons/$2" garde
  echo "$version" > "$nouveau/.g-os-installer"
  if [[ -e $cible/.g-os-installer && ! -L $cible ]]; then
    rm -rf -- "$cible"
  elif [[ -e $cible || -L $cible ]]; then
    garde="$SAUVEGARDES/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$garde"
    mv -- "$cible" "$garde/$nom"
    info "ancien $nom gardé dans $garde"
  fi
  mv -- "$nouveau" "$cible"
}

installer_icones() {
  titre "Icônes Ryu-Ink et curseurs Ryu-Katana"
  local version temp
  mkdir -p "$DATA/icons"
  # Sur le même disque que la cible, pour que la mise en place soit un simple renommage.
  temp=$(mktemp -d "$DATA/icons/.g-os-installer.XXXXXX")
  # shellcheck disable=SC2064
  trap "rm -rf -- '$temp'" EXIT

  version=$(somme_icones)
  if [[ $(cat "$DATA/icons/Ryu-Ink/.g-os-installer" 2>/dev/null) == "$version" ]]; then
    info "Ryu-Ink déjà à jour"
  else
    tar --zstd -xf "$SRC/$ARCHIVE" -C "$temp"
    [[ -s $temp/Ryu-Ink/index.theme ]] || stop "archive d'icônes inattendue"
    gtk-update-icon-cache -qft "$temp/Ryu-Ink"
    poser_icones "$temp/Ryu-Ink" Ryu-Ink "$version"
    rm -f -- "$SRC/$ARCHIVE"
  fi

  version=$(git -C "$SRC/ryu-ink" rev-parse HEAD:Ryu-Katana)
  if [[ $(cat "$DATA/icons/Ryu-Katana/.g-os-installer" 2>/dev/null) == "$version" ]]; then
    info "Ryu-Katana déjà à jour"
  else
    cp -a "$SRC/ryu-ink/Ryu-Katana" "$temp/"
    poser_icones "$temp/Ryu-Katana" Ryu-Katana "$version"
  fi
  rm -rf -- "$temp"
  trap - EXIT

  gsettings set org.gnome.desktop.interface icon-theme Ryu-Ink
  gsettings set org.gnome.desktop.interface cursor-theme Ryu-Katana
  info "icônes et curseurs sélectionnés"
}

# Ajoute ou retire la disposition dans le registre XKB personnel et dans les réglages de
# GNOME, sans toucher aux autres dispositions.
disposition() {
  python3 -I - "$1" "$XKB" "${2:-}" <<'EOF'
import ast, pathlib, re, subprocess, sys
action, xkb, source = sys.argv[1:]
NOM = "azerty_hybrid"
registre = pathlib.Path(xkb, "rules/evdev.xml")
BLOC = re.compile(r"[ \t]*<layout>(?:(?!</layout>).)*?<name>%s</name>.*?</layout>[ \t]*\n?" % NOM, re.S)
texte = registre.read_text(encoding="utf-8") if registre.exists() else ""

if action == "ajouter":
    modele = pathlib.Path(source).read_text(encoding="utf-8")
    if not texte:
        registre.parent.mkdir(parents=True, exist_ok=True)
        registre.write_text(modele, encoding="utf-8")
    elif not BLOC.search(texte):
        if "</layoutList>" not in texte:
            sys.exit(f"Erreur : {registre} n'a pas de <layoutList>, y ajouter la disposition à la main")
        avant, apres = texte.rsplit("</layoutList>", 1)
        registre.write_text(avant.rstrip() + "\n" + BLOC.search(modele)[0] + "  </layoutList>" + apres, encoding="utf-8")
elif BLOC.search(texte):
    texte = BLOC.sub("", texte)
    if "<layout>" in texte:
        registre.write_text(texte, encoding="utf-8")
    else:
        registre.unlink()

CLE = ["org.gnome.desktop.input-sources", "sources"]
lu = subprocess.check_output(["gsettings", "get", *CLE], text=True).strip()
sources = ast.literal_eval(lu.removeprefix("@a(ss) "))
nous = ("xkb", NOM)
if action == "ajouter" and nous not in sources:
    if not sources:
        # Liste vide : GNOME suit le clavier du système. Le garder en premier.
        etat = subprocess.run(["localectl", "status"], capture_output=True, text=True).stdout
        trouve = lambda cle: (re.search(rf"{cle}: *(\S+)", etat) or ["", ""])[1].split(",")[0]
        variante = trouve("X11 Variant")
        sources = [("xkb", (trouve("X11 Layout") or "us") + (f"+{variante}" if variante else ""))]
    sources.append(nous)
    subprocess.check_call(["gsettings", "set", *CLE, str(sources)])
elif action == "retirer" and nous in sources:
    sources.remove(nous)
    subprocess.check_call(["gsettings", "set", *CLE, str(sources) if sources else "@a(ss) []"])
EOF
}

installer_keymap() {
  titre "Clavier AZERTY Hybrid QWERTY"
  local source="$SRC/AZERTY-Hybrid-QWERTY/linux" cible="$XKB/symbols/azerty_hybrid" garde
  if [[ -f $cible ]] && ! cmp -s "$source/azerty_hybrid" "$cible"; then
    garde="$SAUVEGARDES/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$garde"
    cp -p -- "$cible" "$garde/"
    info "ancienne disposition gardée dans $garde"
  fi
  install -D -m 644 "$source/azerty_hybrid" "$cible"
  disposition ajouter "$source/evdev.xml"
  info "disposition ajoutée ; Super+Espace pour en changer, après réouverture de la session"
}

# Retire les liens qui mènent à notre copie de nautilus-plus ; « morts » : seulement
# ceux dont le fichier n'existe plus.
delier_nautilus() {
  local lien
  for lien in "$DATA"/nautilus-python/extensions/*.py; do
    [[ -L $lien && $(readlink "$lien") == "$DATA/nautilus-plus/"* ]] || continue
    if [[ ${1:-} != morts || ! -e $lien ]]; then rm -f -- "$lien"; fi
  done
}

installer_nautilus() {
  titre "Fichiers (nautilus-plus)"
  local copie="$DATA/nautilus-plus" extensions="$DATA/nautilus-python/extensions"
  local fichier nom lien temp a_lier=() gardes=0
  mkdir -p "$extensions"
  for fichier in "$SRC/nautilus-plus"/*.py; do
    nom=$(basename "$fichier")
    lien="$extensions/$nom"
    # Un fichier ou un lien valide vers un autre dossier (copie de développement) est gardé.
    if [[ -e $lien && $(readlink "$lien") != "$copie/"* ]]; then gardes=$((gardes + 1)); else a_lier+=("$nom"); fi
  done
  if (( gardes )); then info "$gardes extensions déjà en place, venues d'un autre dossier : gardées"; fi
  if (( ${#a_lier[@]} == 0 )); then return 0; fi

  # Des liens et non des copies : les extensions cherchent « tools » et « icons » à côté d'elles.
  temp=$(mktemp -d "$DATA/.nautilus-plus.XXXXXX")
  chmod 755 "$temp"
  git -C "$SRC/nautilus-plus" archive HEAD | tar -xf - -C "$temp"
  rm -rf -- "$copie"
  mv -- "$temp" "$copie"
  for nom in "${a_lier[@]}"; do ln -sfn "$copie/$nom" "$extensions/$nom"; done
  delier_nautilus morts
  info "${#a_lier[@]} extensions installées ; « nautilus -q » ferme Fichiers et les charge à la réouverture"
}

installer_gdm() {
  titre "Écran de connexion (GDM)"
  sudo bash "$SRC/rouge-encre/install-gdm.sh"
}

installer_plymouth() {
  titre "Écran de démarrage (Plymouth)"
  info "l'image de démarrage est reconstruite, cela peut prendre quelques minutes"
  sudo bash "$SRC/ryu-ink/Plymouth/installer.sh"
}

# --- Désinstallation -------------------------------------------------------

desinstaller_g_os() {
  titre "Retrait de G-OS"
  extension desactiver "$UUID"
  if [[ -d $DATA/gnome-shell/extensions/$UUID ]]; then
    gnome-extensions uninstall "$UUID" || rm -rf -- "${DATA:?}/gnome-shell/extensions/$UUID"
  fi
  info "les réglages et les données des widgets sont conservés"
}

desinstaller_theme() {
  titre "Retrait du thème"
  bash "$SRC/rouge-encre/install.sh" --uninstall --yes
  gsettings reset org.gnome.desktop.interface gtk-theme
  extension desactiver "$USER_THEME"
}

desinstaller_icones() {
  titre "Retrait des icônes"
  gsettings reset org.gnome.desktop.interface icon-theme
  gsettings reset org.gnome.desktop.interface cursor-theme
  info "icônes de GNOME rétablies ; les fichiers restent dans $DATA/icons (Ryu-Ink, Ryu-Katana)"
}

desinstaller_keymap() {
  titre "Retrait du clavier"
  disposition retirer
  rm -f -- "$XKB/symbols/azerty_hybrid"
}

desinstaller_nautilus() {
  titre "Retrait de nautilus-plus"
  delier_nautilus
  rm -rf -- "$DATA/nautilus-plus"
  info "les réglages restent dans ~/.config/nautilus-plus"
}

desinstaller_gdm() {
  titre "Retrait du thème de connexion"
  sudo bash "$SRC/rouge-encre/install-gdm.sh" --uninstall
}

desinstaller_plymouth() {
  titre "Retrait du thème de démarrage"
  local image noyau actuel
  if [[ $SYSTEME == arch ]]; then
    if [[ -d /usr/share/plymouth/themes/cachyos-bootanimation ]]; then
      sudo plymouth-set-default-theme cachyos-bootanimation
    else
      sudo plymouth-set-default-theme bgrt
    fi
    if command -v limine-mkinitcpio >/dev/null; then sudo limine-mkinitcpio; else sudo mkinitcpio -P; fi
    return 0
  fi
  actuel=$(uname -r)
  sudo plymouth-set-default-theme bgrt
  # Le noyau en cours et les plus récents ; les anciens restent intacts, en secours.
  for image in /lib/modules/*/; do
    noyau=$(basename "$image")
    [[ -f /boot/initramfs-$noyau.img ]] || continue
    if [[ $(printf '%s\n' "$actuel" "$noyau" | sort -V | tail -n 1) == "$noyau" ]]; then
      info "image de démarrage de $noyau"
      sudo dracut --force --kver "$noyau"
    fi
  done
}

# --- Déroulement -----------------------------------------------------------

controler
if [[ $MODE == install ]]; then
  echo "Installation : ${PARTIES[*]}"
  confirmer "Continuer ?"
  installer_paquets
  telecharger
  if veut g-os theme gdm; then preparer; fi
  if veut g-os; then installer_g_os; fi
  if veut theme; then installer_theme; fi
  if veut icones; then installer_icones; fi
  if veut keymap; then installer_keymap; fi
  if veut nautilus; then installer_nautilus; fi
  if veut gdm; then installer_gdm; fi
  if veut plymouth; then installer_plymouth; fi
  titre "Terminé : ${PARTIES[*]}"
  info "Redémarrer pour tout voir (fermer la session suffit pour G-OS, le thème et les icônes)."
else
  echo "Retrait : ${PARTIES[*]}"
  confirmer "Continuer ?"
  # Les scripts de retrait du thème et de GDM viennent du dépôt.
  if veut theme gdm && [[ ! -d $SRC/rouge-encre ]]; then
    mkdir -p "$SRC"
    depot rouge-encre
  fi
  if veut g-os; then desinstaller_g_os; fi
  if veut theme; then desinstaller_theme; fi
  if veut icones; then desinstaller_icones; fi
  if veut keymap; then desinstaller_keymap; fi
  if veut nautilus; then desinstaller_nautilus; fi
  if veut gdm; then desinstaller_gdm; fi
  if veut plymouth; then desinstaller_plymouth; fi
  titre "Retiré : ${PARTIES[*]}"
  info "Redémarrer pour revenir à l'apparence d'origine."
fi
