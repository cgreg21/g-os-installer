# g-os-installer

Installe [G-OS](https://github.com/cgreg21/g-os-v2) et son habillage sur **Fedora** ou **CachyOS**, avec GNOME 51, à partir des dépôts GitHub.

```sh
git clone https://github.com/cgreg21/g-os-installer.git
cd g-os-installer
./install.sh
```

À lancer sans `sudo`, depuis le terminal de GNOME : le mot de passe est demandé quand il le faut.

| Partie | Contenu | Dépôt |
|---|---|---|
| `g-os` | Extension GNOME Shell et ses widgets | [gef](https://github.com/cgreg21/gef), [g-os-v2](https://github.com/cgreg21/g-os-v2) |
| `theme` | Rouge Encre, pour GTK et GNOME Shell | [rouge-encre](https://github.com/cgreg21/rouge-encre) |
| `icones` | Icônes Ryu-Ink et curseurs Ryu-Katana | [ryu-ink](https://github.com/cgreg21/ryu-ink) |
| `keymap` | Clavier AZERTY Hybrid QWERTY | [AZERTY-Hybrid-QWERTY](https://github.com/cgreg21/AZERTY-Hybrid-QWERTY) |
| `nautilus` | Fonctions en plus dans Fichiers | [nautilus-plus](https://github.com/cgreg21/nautilus-plus) |
| `gdm` | Écran de connexion | [rouge-encre](https://github.com/cgreg21/rouge-encre) |
| `plymouth` | Écran de démarrage | [ryu-ink](https://github.com/cgreg21/ryu-ink) |

Pour n'installer que certaines parties :

```sh
./install.sh g-os icones keymap nautilus plymouth
```

## Retirer

```sh
./install.sh --uninstall            # tout
./install.sh --uninstall plymouth   # une seule partie
```

## Écran de démarrage

- **Fedora** : l'image de démarrage est refaite avec `dracut`, pour le noyau en cours et les plus récents. Les plus anciens restent intacts, en secours.
- **CachyOS** : elle est refaite avec `limine-mkinitcpio` si le démarrage passe par Limine, sinon avec `mkinitcpio -P`. Le module `plymouth` est ajouté à `HOOKS` s'il manque. Une image d'essai est vérifiée avant de toucher à celles du démarrage.

Sur CachyOS, si l'installation des paquets échoue, mettre d'abord le système à jour avec `sudo pacman -Syu`.

## Licence

[0BSD](LICENSE) : utilisation, modification et redistribution libres, sans condition. Elle ne couvre que l'installateur : chaque dépôt installé garde la sienne.
