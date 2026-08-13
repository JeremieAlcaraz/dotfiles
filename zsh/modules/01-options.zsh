

########################################################
#                 ZSH OPTIONS                          #
# Configuration du comportement de zsh                #
########################################################

# Évite les erreurs "no matches found" pour les patterns vides
setopt no_nomatch
# === NAVIGATION ===
setopt AUTO_CD                    # cd automatique sans taper "cd"

# === SHELL INTERACTIF ===
setopt INTERACTIVE_COMMENTS       # Permet commentaires # en ligne de commande

# Active explicitement l'édition vi pour ZLE.
# Zsh choisit son keymap initial avant de lire .zshenv : définir EDITOR=nvim
# dans .zshenv arrive donc trop tard pour garantir que `main` pointe vers
# `viins`. Sans cette ligne, Échap agit seulement comme préfixe Meta du mode
# Emacs, ce qui ressemble superficiellement au mode normal sans en fournir les
# motions (`0`, `$`, `w`, etc.).
bindkey -v


# === CORRECTION INTELLIGENTE ===
# setopt CORRECT                   # Corrige commandes mal tapées
# setopt CORRECT_ALL             # Corrige aussi les arguments (optionnel)

# === HISTORIQUE ===
setopt HIST_FCNTL_LOCK           # Verrouillage sécurisé du fichier historique
setopt HIST_IGNORE_ALL_DUPS      # Ignore tous les doublons dans historique
setopt SHARE_HISTORY             # Partage historique entre sessions zsh

# === DÉSACTIVATION D'OPTIONS ===
unsetopt AUTO_REMOVE_SLASH       # Garde le slash final des dossiers
unsetopt HIST_EXPIRE_DUPS_FIRST  # N'expire pas les doublons en premier

# === COMMAND NOT FOUND ===
# Désactive le message "command not found"
command_not_found_handler() { return 127; }

# === SSH / KAKU ===
# Kaku force parfois `ssh -o IdentitiesOnly=yes` quand l'agent 1Password est actif.
# Ça casse certains hosts (ex: poppy) qui nécessitent l'agent + sélection dynamique de clé.
# On désactive ce patch Kaku globalement pour garder le comportement OpenSSH standard.
export KAKU_SSH_SKIP_1PASSWORD_FIX=1

# === CACHE CANDIDATS NVIM/FZF ===
# TTL en secondes pour le cache mémoire des candidats.
: "${ZSH_V_FZF_CACHE_TTL:=3}"
export ZSH_V_FZF_CACHE_TTL

# Debug cache (0=off, 1=logs stderr).
: "${ZSH_V_FZF_CACHE_DEBUG:=0}"
export ZSH_V_FZF_CACHE_DEBUG
