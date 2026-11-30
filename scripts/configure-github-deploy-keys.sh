#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"
CONFIG="$PROJECT_DIR/config.local.json"
if [[ $EUID -eq 0 || ! -f "$CONFIG" ]]; then
  echo "Kjør som vanlig controller-bruker med config.local.json på plass." >&2
  exit 1
fi

SSH_USER="$(python3 scripts/config-value.py ssh_user --config "$CONFIG")"
SSH_IDENTITY="$(python3 scripts/config-value.py ssh_identity_file --config "$CONFIG")"
WORKER_LIST="$(python3 scripts/config-value.py worker_hosts --config "$CONFIG")"
WORKERS=()
if [[ -n "$WORKER_LIST" ]]; then
  mapfile -t WORKERS <<< "$WORKER_LIST"
fi
SSH_OPTIONS=(-T -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=8)
if [[ -n "$SSH_IDENTITY" ]]; then
  SSH_OPTIONS+=(-i "$SSH_IDENTITY" -o IdentitiesOnly=yes)
fi

node_script() {
  cat <<'NODE'
set -Eeuo pipefail
umask 077
alias_name=github-pi-display-lab
repo=Geirgutt/Pi-display-lab
url="git@$alias_name:$repo.git"
key="$HOME/.ssh/pi-display-lab-deploy"
project="$HOME/Pi-display-lab"
if [[ "$2" != "~" ]]; then
  project="$2"
fi

case "$1" in
  prepare)
    mkdir -p "$HOME/.ssh"
    if [[ ! -f "$key" ]]; then
      ssh-keygen -q -t ed25519 -N '' -f "$key" -C "$(hostname)-pi-display-lab" </dev/null
    fi
    # Published by GitHub: docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints
    printf '%s\n' 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' > "$key.known_hosts"
    ssh_config="$HOME/.ssh/config"
    marker='# Pi-display-lab GitHub deploy key'
    if ! grep -Fqx "$marker" "$ssh_config" 2>/dev/null; then
      if ssh -G "$alias_name" 2>/dev/null | grep -Fx 'hostname github.com' >/dev/null; then
        echo "SSH-aliaset $alias_name finnes allerede. Kontroller oppsettet før du fortsetter." >&2
        exit 1
      fi
      {
        printf '\n%s\n' "$marker"
        cat <<'SSH_CONFIG'
Host github-pi-display-lab
    HostName github.com
    User git
    IdentityFile ~/.ssh/pi-display-lab-deploy
    IdentitiesOnly yes
    IdentityAgent none
    BatchMode yes
    StrictHostKeyChecking yes
    HostKeyAlgorithms ssh-ed25519
    UserKnownHostsFile ~/.ssh/pi-display-lab-deploy.known_hosts
Host *
SSH_CONFIG
      } >> "$ssh_config"
    fi
    ssh-keygen -y -P '' -f "$key"
    ;;
  verify)
    # GitHub authenticates successfully with exit code 1 because it provides no shell.
    greeting="$(ssh -F /dev/null -o BatchMode=yes -o IdentitiesOnly=yes -o IdentityAgent=none \
      -o StrictHostKeyChecking=yes -o HostKeyAlgorithms=ssh-ed25519 \
      -o "UserKnownHostsFile=$key.known_hosts" -i "$key" -T git@github.com 2>&1)" || status=$?
    if [[ "${status:-0}" != 1 || "$greeting" != *"Hi $repo!"* ]]; then
      echo "GitHub godkjente ikke deploy key for $repo: $greeting" >&2
      exit 1
    fi
    git ls-remote --exit-code "$url" refs/heads/main
    if [[ -e "$project/.git" ]]; then
      git -C "$project" fetch --no-tags "$url" refs/heads/main
    fi
    ;;
  activate)
    if [[ -e "$project/.git" ]]; then
      git -C "$project" remote set-url origin "$url"
    fi
    ;;
esac
NODE
}

run_on_cluster() {
  local phase="$1" host
  echo "Controller ($(hostname)) – $phase"
  node_script | bash -s -- "$phase" "$PROJECT_DIR"
  for host in "${WORKERS[@]}"; do
    echo "Worker $host – $phase"
    node_script | ssh "${SSH_OPTIONS[@]}" "$SSH_USER@$host" "bash -s -- $phase '~'"
  done
}

declare -A SEEN_KEYS=()
prepare_node() {
  local label="$1" public_key key_type key_data key_fields
  shift
  public_key="$(node_script | "$@")"
  read -r key_type key_data _ <<< "$public_key"
  key_fields="$key_type $key_data"
  if [[ "$key_type" != ssh-ed25519 || ! "$key_data" =~ ^[A-Za-z0-9+/]+={0,2}$ ]]; then
    echo "Fikk ingen offentlig Ed25519-nøkkel fra $label." >&2
    return 1
  fi
  if [[ -v 'SEEN_KEYS[$key_fields]' ]]; then
    echo "$label bruker samme nøkkel som ${SEEN_KEYS[$key_fields]}." >&2
    return 1
  fi
  SEEN_KEYS["$key_fields"]="$label"
  printf '\n%s\n%s\n' "$label" "$public_key"
}

prepare_node "Controller ($(hostname))" bash -s -- prepare "$PROJECT_DIR"
for host in "${WORKERS[@]}"; do
  prepare_node "Worker $host" ssh "${SSH_OPTIONS[@]}" "$SSH_USER@$host" "bash -s -- prepare '~'"
done
echo
echo "Legg de offentlige nøklene inn på GitHub → Settings → Deploy keys."
echo "Gi hver nøkkel nodens navn og la «Allow write access» være av."
read -r -p "Trykk Enter når alle nøklene er lagt inn, eller Ctrl+C for å avbryte: " _
run_on_cluster verify
run_on_cluster activate
echo "Alle noder kan hente fra GitHub via SSH. Repoets synlighet er ikke endret."
