#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

init() {
  # Colors
  NORMAL=$(tput sgr0)
  WHITE=$(tput setaf 7)
  BLACK=$(tput setaf 0)
  RED=$(tput setaf 1)
  GREEN=$(tput setaf 2)
  YELLOW=$(tput setaf 3)
  BLUE=$(tput setaf 4)
  MAGENTA=$(tput setaf 5)
  CYAN=$(tput setaf 6)
  BRIGHT=$(tput bold)
  UNDERLINE=$(tput smul)
}

confirm() {
  echo -en "[${GREEN}y${NORMAL}/${RED}n${NORMAL}]: "
  read -n 1 -r
  echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    exit 0
  fi
}

print_header() {
  echo -E "$CYAN 
     _                                              _                   _ _ _ 
    | |                       /\        /\         | |                 | | (_)
    | |    _   _  ___ __ _   /  \      /  \   _ __ | |_ ___  _ __   ___| | |_ 
    | |   | | | |/ __/ _  | / /\ \    / /\ \ | '_ \| __/ _ \| '_ \ / _ \ | | |
    | |___| |_| | (_| (_| |/ ____ \  / ____ \| | | | || (_) | | | |  __/ | | |
    |______\__,_|\___\__,_/_/    \_\/_/    \_\_| |_|\__\___/|_| |_|\___|_|_|_|
        _   _ _       ___        ___           _        _ _           
        | \ | (_)_  __/ _ \ ___  |_ _|_ __  ___| |_ __ _| | | ___ _ __ 
        |  \| | \ \/ / | | / __|  | || '_ \/ __| __/ _' | | |/ _ \ '__|
        | |\  | |>  <| |_| \__ \  | || | | \__ \ || (_| | | |  __/ |   
        |_| \_|_/_/\_\\\\___/|___/ |___|_| |_|___/\__\__,_|_|_|\___|_| 


                    $BLUE https://github.com/Frost-Phoenix $RED 
        ! To make sure everything runs correctly DONT run as root ! $GREEN
                            -> '"./install.sh"' $NORMAL

    "
}

get_host() {
  echo -en "Choose a ${GREEN}host${NORMAL} - [${YELLOW}D${NORMAL}]esktop, [${YELLOW}L${NORMAL}]aptop or [${YELLOW}H${NORMAL}]omelab: "
  read -n 1 -r
  echo

  if [[ $REPLY =~ ^[Dd]$ ]]; then
    HOST='desktop'
  elif [[ $REPLY =~ ^[Ll]$ ]]; then
    HOST='laptop'
  elif [[ $REPLY =~ ^[Hh]$ ]]; then
    HOST='homelab'
  else
    echo "Invalid choice. Please select 'D' for desktop, 'L' for laptop or 'H' for homelab"
    exit 1
  fi

  echo -en "$NORMAL"
  echo -en "Use the ${YELLOW}${HOST}${NORMAL} ${GREEN}host${NORMAL}? "
  confirm
}

# This script only switches an existing installation. Never infer a new layout.
verify_storage() {
  case "$HOST" in
    desktop)
      [[ "$(findmnt -n -o SOURCE -M /)" == zroot/root ]]
      ;;
    laptop)
      [[ "$(findmnt -n -o UUID -M /)" == d763b0db-e264-4bdf-940b-14defa55c380 &&
         "$(findmnt -n -o UUID -M /boot)" == AEE5-AF3D ]]
      ;;
    homelab)
      [[ "$(findmnt -n -o PARTLABEL -M /)" == disk-system-root &&
         "$(findmnt -n -o PARTLABEL -M /boot)" == disk-system-ESP &&
         "$(findmnt -n -o PARTLABEL -M /srv)" == disk-data-srv ]]
      ;;
    *) return 1 ;;
  esac
}

run_install() {
  echo -e "\n${RED}START INSTALL PHASE${NORMAL}\n"
  sleep 0.2

  echo -en "Build and activate the selected system? "
  confirm

  echo "Building NixOS and Home Manager together..."
  nixos-rebuild switch --flake ".#${HOST}" --sudo
}

ssh_key_handling() {
  echo "Setting up ssh key..."
  # Check for existing ssh keys
  local files=("id_rsa.pub" "id_ecdsa.pub" "id_ed25519.pub")
  local file

  # Loop through each file
  for file in "${files[@]}"; do
    if [ -e "$HOME/.ssh/$file" ]; then
      echo "Found $file."
      copy_public_key "$HOME/.ssh/$file"
      return 0
    fi
  done

  # If no file is found, generate a key and add it to the agent
  echo "No key was found, would you like to generate one?"
  confirm
  echo "Please enter the email address you wish to use for the key:"
  read -r email
  echo "Use email $email?"
  confirm
  echo "Generating ssh key..."
  ssh-keygen -t ed25519 -C "$email"
  echo "Adding key to ssh-agent..."
  if [[ -n "${SSH_AUTH_SOCK:-}" ]]; then
    ssh-add "$HOME/.ssh/id_ed25519"
  else
    echo "No ssh-agent is available; SSH will read the key directly."
  fi
  copy_public_key "$HOME/.ssh/id_ed25519.pub"
}

copy_public_key() {
  local public_key="$1"
  echo "Add this public key to GitHub:"
  cat "$public_key"
}

verify_secrets_access() {
  local secrets_repository="git@github.com:praktikantonelli/nix-secrets.git"

  echo "Checking access to the private secrets repository..."
  if git ls-remote "$secrets_repository" HEAD >/dev/null 2>&1; then
    echo "Private secrets repository is accessible."
    return 0
  fi

  echo "Unable to access $secrets_repository"
  echo "Add or unlock the SSH key copied or shown above, then run the installer again."
  return 1
}

main() {
  cd "$REPO_ROOT"
  init

  print_header

  get_host
  verify_storage || {
    echo "Mounted filesystems do not match $HOST. Check the storage layout in README.md."
    return 1
  }

  ssh_key_handling
  verify_secrets_access || return 1

  run_install
}

main
