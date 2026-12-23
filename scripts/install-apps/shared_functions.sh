command_exists() {
  command -v "$1" >/dev/null 2>&1
}

remove_older_apt_package() {
  local package="$1"
  local upstream_version="$2"
  local package_status
  local package_version

  package_status="$(dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)"
  if [[ "$package_status" == "install ok installed" ]]; then
    package_version="$(dpkg-query -W -f='${Version}' "$package")"
    if dpkg --compare-versions "$package_version" lt "$upstream_version"; then
      echo "  >> removing older APT package ${package} (${package_version}) <<"
      sudo apt remove -y "$package" || return 1
    fi
  fi
}

is_flatpak_installed() {
  # Verifica se um argumento foi fornecido
  if [ -z "$1" ]; then
    echo "Erro: ID do aplicativo Flatpak não fornecido para 'check_flatpak_installed'." >&2
    return 1
  fi

  local FLATPAK_ID="$1"

  if flatpak info "$FLATPAK_ID" &>/dev/null; then
    return 0
  else
    return 1
  fi
}

is_appimage_installed() {
  local app_name="$1"

  # Verifica arquivos .AppImage em diretórios comuns
  if find ~ ~/.local/bin ~/Downloads -path "$HOME/onedrive_local/*" -prune -o -type f -iname "${app_name}.AppImage" 2>/dev/null | grep -q .; then
    return 0 # true
  fi

  # Verifica atalhos .desktop contendo o nome
  if grep -i "${app_name}" ~/.local/share/applications/*.desktop 2>/dev/null | grep -q .; then
    return 0 # true
  fi

  # Verifica no PATH
  if command -v "$app_name" >/dev/null 2>&1; then
    return 0 # true
  fi

  return 1 # false
}

apply_dotfiles() {
  stow --no-folding -d "$HOME/system-setup/dotfiles" -t "$HOME" "$@"
}

# DEV CLI

install_nodejs() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists node || ! command_exists npm; then
    sudo apt update && sudo apt install -y nodejs npm
  else
    echo "  >> node and npm are already installed <<"
  fi
}

install_go() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists go; then
    GO_VERSION="1.24.4"
    curl -L "https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz" -o "go-linux.tar.gz"
    sudo tar -C /usr/local -xzf go-linux.tar.gz
    rm "go-linux.tar.gz"
  else
    echo "  >> go is already installed <<"
  fi
}

install_lazygit() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists lazygit; then
    local LAZYGIT_VERSION="0.68.0"

    local install_tmp
    install_tmp="$(mktemp -d)" || return 1
    local archive="${install_tmp}/lazygit.tar.gz"
    if ! curl -fL "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz" -o "$archive"; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! tar -xzf "$archive" -C "$install_tmp" lazygit; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! sudo install -o root -g root -m 0755 "$install_tmp/lazygit" /usr/local/bin/lazygit; then
      rm -rf "$install_tmp"
      return 1
    fi
    rm -rf "$install_tmp"
  else
    echo "  >> lazygit is already installed <<"
  fi

  if [[ -f ~/.config/lazygit/config.yml ]]; then
    rm -rf ~/.config/lazygit/
  fi
  apply_dotfiles lazygit

}

install_lazydocker() {
  local force="${1:-false}"
  local LAZYDOCKER_VERSION="0.25.2"
  remove_older_apt_package lazydocker "$LAZYDOCKER_VERSION" || return 1

  if [[ "$force" == "true" ]] || ! command_exists lazydocker; then
    local install_tmp
    install_tmp="$(mktemp -d)" || return 1
    local archive="${install_tmp}/lazydocker.tar.gz"
    if ! curl -fL "https://github.com/jesseduffield/lazydocker/releases/download/v${LAZYDOCKER_VERSION}/lazydocker_${LAZYDOCKER_VERSION}_Linux_x86_64.tar.gz" -o "$archive"; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! tar -xzf "$archive" -C "$install_tmp" lazydocker; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! sudo install -o root -g root -m 0755 "$install_tmp/lazydocker" /usr/local/bin/lazydocker; then
      rm -rf "$install_tmp"
      return 1
    fi
    rm -rf "$install_tmp"
  else
    echo "  >> lazydocker is already installed <<"
  fi
}

install_ripgrep() {
  local force="${1:-false}"
  local RIPGREP_VERSION="16.0.0"
  local external_package_version="${RIPGREP_VERSION}-1"
  remove_older_apt_package ripgrep "$external_package_version" || return 1
  local rg_installed=false
  if [[ -x "$HOME/.local/bin/rg" ]] || [[ -x /usr/local/bin/rg ]] ||
    [[ "$(dpkg-query -W -f='${Status}' ripgrep 2>/dev/null || true)" == "install ok installed" ]]; then
    rg_installed=true
  fi

  if [[ "$force" == "true" ]] || [[ "$rg_installed" != "true" ]]; then
    local install_tmp
    install_tmp="$(mktemp -d)" || return 1
    local package="${install_tmp}/ripgrep_${external_package_version}_amd64.deb"
    if ! curl -fL "https://github.com/BurntSushi/ripgrep/releases/download/${RIPGREP_VERSION}/ripgrep_${RIPGREP_VERSION}-1_amd64.deb" -o "$package"; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! sudo dpkg -i "$package"; then
      rm -rf "$install_tmp"
      return 1
    fi
    rm -rf "$install_tmp"
  else
    echo "  >> ripgrep is already installed <<"
  fi
}

install_fd_find() {
  local force="${1:-false}"
  local FD_VERSION="10.5.2"
  local fd_binary="$HOME/.local/bin/fdfind"
  local fd_installed=false
  remove_older_apt_package fd-find "$FD_VERSION" || return 1
  if [[ -x "$fd_binary" ]] || [[ -x /usr/local/bin/fdfind ]] ||
    [[ "$(dpkg-query -W -f='${Status}' fd-find 2>/dev/null || true)" == "install ok installed" ]]; then
    fd_installed=true
  fi

  if [[ "$force" == "true" ]] || [[ "$fd_installed" != "true" ]]; then
    local install_tmp
    install_tmp="$(mktemp -d)" || return 1
    local archive="${install_tmp}/fd-v${FD_VERSION}-x86_64-unknown-linux-gnu.tar.gz"
    if ! curl -fL "https://github.com/sharkdp/fd/releases/download/v${FD_VERSION}/$(basename "$archive")" -o "$archive"; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! tar -xzf "$archive" -C "$install_tmp"; then
      rm -rf "$install_tmp"
      return 1
    fi
    local extracted_binary="${install_tmp}/fd-v${FD_VERSION}-x86_64-unknown-linux-gnu/fd"
    if [[ ! -x "$extracted_binary" ]]; then
      echo "fd binary was not found in the release archive" >&2
      rm -rf "$install_tmp"
      return 1
    fi
    if ! install -Dm 0755 "$extracted_binary" "$fd_binary"; then
      rm -rf "$install_tmp"
      return 1
    fi
    rm -rf "$install_tmp"
  else
    echo "  >> fd-find is already installed <<"
  fi
}

install_tldr() {
  local force="${1:-false}"
  local TLDR_VERSION="1.9.1"
  local tldr_binary="$HOME/.local/bin/tldr"
  local tldr_installed=false
  remove_older_apt_package tealdeer "$TLDR_VERSION" || return 1

  if [[ -x "$tldr_binary" ]] || [[ -x /usr/local/bin/tldr ]] ||
    [[ "$(dpkg-query -W -f='${Status}' tealdeer 2>/dev/null || true)" == "install ok installed" ]]; then
    tldr_installed=true
  fi

  if [[ "$force" == "true" ]] || [[ "$tldr_installed" != "true" ]]; then
    local install_tmp
    install_tmp="$(mktemp -d)" || return 1
    local asset="tealdeer-linux-x86_64-musl"
    local binary_url="https://github.com/tealdeer-rs/tealdeer/releases/download/v${TLDR_VERSION}/${asset}"
    if ! curl -fL "$binary_url" -o "${install_tmp}/${asset}"; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! install -Dm 0755 "${install_tmp}/${asset}" "$tldr_binary"; then
      rm -rf "$install_tmp"
      return 1
    fi
    rm -rf "$install_tmp"
  else
    echo "  >> tldr is already installed <<"
  fi
}

install_duf() {
  local force="${1:-false}"
  local DUF_VERSION="0.9.1"
  local duf_installed=false
  local duf_binary="$HOME/.local/bin/duf"
  remove_older_apt_package duf "$DUF_VERSION" || return 1

  if [[ -x "$duf_binary" ]] || [[ -x /usr/local/bin/duf ]] ||
    [[ "$(dpkg-query -W -f='${Status}' duf 2>/dev/null || true)" == "install ok installed" ]]; then
    duf_installed=true
  fi

  if [[ "$force" == "true" ]] || [[ "$duf_installed" != "true" ]]; then
    local install_tmp
    install_tmp="$(mktemp -d)" || return 1
    local package_name="duf_${DUF_VERSION}_linux_amd64.deb"
    local release_url="https://github.com/muesli/duf/releases/download/v${DUF_VERSION}"
    local package="${install_tmp}/${package_name}"
    if ! curl -fL "${release_url}/${package_name}" -o "$package"; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! sudo dpkg -i "$package"; then
      rm -rf "$install_tmp"
      return 1
    fi
    rm -rf "$install_tmp"
  else
    echo "  >> duf is already installed <<"
  fi
}

install_zoxide() {
  local force="${1:-false}"
  local ZOXIDE_VERSION="0.11.0"
  local zoxide_binary="$HOME/.local/bin/zoxide"
  local package_status
  remove_older_apt_package zoxide "$ZOXIDE_VERSION" || return 1

  package_status="$(dpkg-query -W -f='${Status}' zoxide 2>/dev/null || true)"
  if [[ "$force" == "true" ]] && [[ "$package_status" == "install ok installed" ]]; then
    sudo apt remove -y zoxide || return 1
  fi

  if [[ "$force" == "true" ]] || ! command_exists zoxide; then
    local install_tmp
    install_tmp="$(mktemp -d)" || return 1
    local archive="${install_tmp}/zoxide-${ZOXIDE_VERSION}-x86_64-unknown-linux-musl.tar.gz"
    if ! curl -fL "https://github.com/ajeetdsouza/zoxide/releases/download/v${ZOXIDE_VERSION}/$(basename "$archive")" -o "$archive"; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! tar -xzf "$archive" -C "$install_tmp" zoxide; then
      rm -rf "$install_tmp"
      return 1
    fi
    if ! install -Dm 0755 "${install_tmp}/zoxide" "$zoxide_binary"; then
      rm -rf "$install_tmp"
      return 1
    fi
    rm -rf "$install_tmp"
  else
    echo "  >> zoxide is already installed <<"
  fi
}

install_wl_clipboard() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]]; then
    sudo apt install -y --reinstall wl-clipboard
  elif ! command_exists wl-copy || ! command_exists wl-paste; then
    sudo apt install -y wl-clipboard
  else
    echo "  >> wl-clipboard is already installed <<"
  fi
}

install_heidisql() {
  local force="${1:-false}"
  local HEIDISQL_VERSION="12.23"
  remove_older_apt_package heidisql "$HEIDISQL_VERSION" || return 1

  if [[ "$force" == "true" ]] || ! command_exists heidisql; then
    local install_tmp
    install_tmp="$(mktemp -d)" || return 1
    local package="${install_tmp}/heidisql_${HEIDISQL_VERSION}_amd64.deb"
    local package_url="https://github.com/HeidiSQL/HeidiSQL/releases/download/v${HEIDISQL_VERSION}/heidisql_${HEIDISQL_VERSION}_amd64.deb"
    if ! curl -fL "$package_url" -o "$package"; then
      rm -rf "$install_tmp"
      return 1
    fi
    if [[ "$force" == "true" ]]; then
      sudo apt install -y --reinstall "$package"
    else
      sudo apt install -y "$package"
    fi
    local install_status=$?
    rm -rf "$install_tmp"
    return "$install_status"
  else
    echo "  >> heidisql is already installed <<"
  fi
}

install_devcontainer() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists devcontainer; then
    local DEVCONTAINER_VERSION="0.91.0"
    npm install --global --prefix "$HOME/.local" "@devcontainers/cli@${DEVCONTAINER_VERSION}"
  else
    echo "  >> devcontainer CLI is already installed <<"
  fi
}

install_gke_gcloud_auth_plugin() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists gke-gcloud-auth-plugin; then
    sudo apt install google-cloud-cli-gke-gcloud-auth-plugin -y
  else
    echo "  >> gke-gcloud-auth-plugin is already installed <<"
  fi
}

install_terraform() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists terraform; then
    TERRAFORM_VERSION="1.12.2"
    TERRAFORM_ZIP="terraform_${TERRAFORM_VERSION}_linux_amd64.zip"

    curl -L "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/${TERRAFORM_ZIP}" -o "$TERRAFORM_ZIP"
    unzip "$TERRAFORM_ZIP"
    sudo install -o root -g root -m 0755 terraform /usr/local/bin/terraform
    rm "$TERRAFORM_ZIP" terraform LICENSE.txt
  else
    echo "  >> terraform already installed <<"
  fi
}

install_terragrunt() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists terragrunt; then
    GO_VERSION="1.24.4"
    curl -L "https://github.com/gruntwork-io/terragrunt/releases/download/v0.83.0/terragrunt_linux_amd64" -o "terragrunt"
    sudo install -o root -g root -m 0755 terragrunt /usr/local/bin/terragrunt
    rm "terragrunt"
  else
    echo "  >> terragrunt is already installed <<"
  fi
}

install_kubectl() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists kubectl; then
    KUBECTL_VERSION="v1.35.9"
    curl -LO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"
    sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
    rm kubectl
  else
    echo "  >> kubectl already installed <<"
  fi
}

install_az_cli() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists az; then
    curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
  else
    echo "  >> az CLI already installed <<"
  fi
}

install_helm() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists helm; then
    HELM_VERSION="v3.18.3"
    curl -L "https://get.helm.sh/helm-${HELM_VERSION}-linux-amd64.tar.gz" -o "helm-linux-amd64.tar.gz"
    tar -xzvf "helm-linux-amd64.tar.gz"
    sudo install -o root -g root -m 0755 ./linux-amd64/helm /usr/local/bin/helm
    rm "helm-linux-amd64.tar.gz"
    rm -rf ./linux-amd64
  else
    echo "  >> helm already installed <<"
  fi
}

install_helm4() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists helm4; then
    HELM_VERSION="v4.2.1"
    curl -L "https://get.helm.sh/helm-${HELM_VERSION}-linux-amd64.tar.gz" -o "helm-linux-amd64.tar.gz"
    tar -xzvf "helm-linux-amd64.tar.gz"
    sudo install -o root -g root -m 0755 ./linux-amd64/helm /usr/local/bin/helm4
    rm "helm-linux-amd64.tar.gz"
    rm -rf ./linux-amd64
  else
    echo "  >> helm4 already installed <<"
  fi
}

install_gcloud() {
  local force="${1:-false}"

  if [[ "$force" == "true" ]] || ! command_exists gcloud; then
    GCLOUD_REPO_FILE="/etc/apt/sources.list.d/google-cloud-sdk.list"
    GCLOUD_KEYRING="/usr/share/keyrings/cloud.google.gpg"

    if [ ! -f "$GCLOUD_KEYRING" ]; then
      curl https://packages.cloud.google.com/apt/doc/apt-key.gpg | sudo gpg --dearmor -o "$GCLOUD_KEYRING"
    fi

    if ! grep -q "cloud-sdk main" "$GCLOUD_REPO_FILE"; then
      echo "deb [signed-by=$GCLOUD_KEYRING] https://packages.cloud.google.com/apt cloud-sdk main" | sudo tee -a "$GCLOUD_REPO_FILE"
    fi

    sudo apt-get update && sudo apt-get install google-cloud-cli -y
  else
    echo "  >> gcloud cli already installed <<"
  fi
}

install_cloud_sql_proxy() {
  local force="${1:-false}"

  if [[ "$force" == "true" ]] || ! command_exists cloud-sql-proxy; then
    CLOUD_SQL_PROXY_VERSION="v2.25.4"
    INSTALL_PATH="/usr/local/bin/cloud-sql-proxy"
    TMP_FILE="$(mktemp)"
    curl -fL "https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/${CLOUD_SQL_PROXY_VERSION}/cloud-sql-proxy.linux.amd64" -o "$TMP_FILE"
    chmod +x "$TMP_FILE"

    echo "Installing to ${INSTALL_PATH}..."

    sudo install \
      -o root \
      -g root \
      -m 0755 \
      "$TMP_FILE" \
      "$INSTALL_PATH"
    rm "$TMP_FILE"
  else
    echo "  >> cloud-sql-proxy already installed <<"
  fi
}

install_aws_cli() {
  local force="${1:-false}"

  if [[ "$force" == "true" ]] || ! command_exists aws; then
    AWSCLI_VERSION=2.27.48
    curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64-${AWSCLI_VERSION}.zip" -o "awscliv2.zip"
    unzip -o awscliv2.zip
    sudo ./aws/install
    rm awscliv2.zip
    rm -rf ./aws
  else
    echo "  >> aws cli already installed <<"
  fi
}

install_docker() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists docker; then
    # Variáveis para caminhos de arquivo
    DOCKER_KEYRING_DIR="/etc/apt/keyrings"
    DOCKER_KEYRING_FILE="${DOCKER_KEYRING_DIR}/docker.asc"
    DOCKER_REPO_FILE="/etc/apt/sources.list.d/docker.list"
    DOCKER_REPO_LINE="deb [arch=$(dpkg --print-architecture) signed-by=${DOCKER_KEYRING_FILE}] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable"

    sudo apt-get update
    sudo apt-get install -y ca-certificates curl

    sudo install -m 0755 -d "$DOCKER_KEYRING_DIR"

    if [ ! -f "$DOCKER_KEYRING_FILE" ] || ! sudo gpg --no-default-keyring --keyring "$DOCKER_KEYRING_FILE" --list-keys >/dev/null 2>&1; then
      sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o "$DOCKER_KEYRING_FILE"
      sudo chmod a+r "$DOCKER_KEYRING_FILE"
    fi

    if ! sudo grep -qF "$DOCKER_REPO_LINE" "$DOCKER_REPO_FILE"; then
      echo "$DOCKER_REPO_LINE" | sudo tee "$DOCKER_REPO_FILE" >/dev/null
    fi

    sudo apt-get update && sudo apt-get install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin -y

  else
    echo "  >> docker already installed <<"
  fi
}

config_docker_groups() {
  if ! getent group docker >/dev/null; then
    sudo groupadd docker
  else
    echo "  >> 'docker' group already exists <<"
  fi

  if ! id -nG "$USER" | grep -qw "docker"; then
    sudo usermod -aG docker "$USER"
    newgrp docker
  else
    echo "  >> User '$USER' is already member of 'docker' group <<"
  fi
}

install_kubens() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists kubens; then
    KUBENS_VERSION=v0.9.5
    curl -L "https://github.com/ahmetb/kubectx/releases/download/${KUBENS_VERSION}/kubens_${KUBENS_VERSION}_linux_x86_64.tar.gz" -o "kubens.tar.gz"
    tar -xzvf "kubens.tar.gz"
    sudo install -o root -g root -m 0755 kubens /usr/local/bin/kubens
    rm ./kubens.tar.gz ./kubens
  else
    echo "  >> kubens already installed <<"
  fi
}

install_kubectx() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists kubectx; then
    KUBECTX_VERSION=v0.9.5
    curl -L "https://github.com/ahmetb/kubectx/releases/download/${KUBECTX_VERSION}/kubectx_${KUBECTX_VERSION}_linux_x86_64.tar.gz" -o "kubectx.tar.gz"
    tar -xzvf "kubectx.tar.gz"
    sudo install -o root -g root -m 0755 kubectx /usr/local/bin/kubectx
    rm ./kubectx.tar.gz ./kubectx
  else
    echo "  >> kubectx already installed <<"
  fi
}

install_kind() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists kind; then
    KIND_VERSION=v0.29.0
    curl -Lo ./kind https://kind.sigs.k8s.io/dl/${KIND_VERSION}/kind-linux-amd64
    sudo install -o root -g root -m 0755 kind /usr/local/bin/kind
    rm "kind"
  else
    echo "  >> kind already installed <<"
  fi
}

install_k3d() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists k3d; then
    K3D_VERSION=v5.8.3
    curl -L https://github.com/k3d-io/k3d/releases/download/${K3D_VERSION}/k3d-linux-amd64 -o k3d
    #curl -L https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | TAG=v5.0.0 bash
    #curl -Lo ./kind https://kind.sigs.k8s.io/dl/${KIND_VERSION}/kind-linux-amd64
    sudo install -o root -g root -m 0755 k3d /usr/local/bin/k3d
    rm "k3d"
  else
    echo "  >> k3d already installed <<"
  fi
}

install_k6() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists k6; then
    K6_VERSION=v1.1.0
    curl -L https://github.com/grafana/k6/releases/download/${K6_VERSION}/k6-${K6_VERSION}-linux-amd64.tar.gz -o k6.tar.gz
    tar -xzvf "k6.tar.gz"
    sudo install -o root -g root -m 0755 k6-${K6_VERSION}-linux-amd64/k6 /usr/local/bin/k6
    rm "k6.tar.gz"
    rm -rf ./k6-${K6_VERSION}-linux-amd64
  else
    echo "  >> k6 is already installed <<"
  fi
}

# DEV GUI

install_vscode_deb() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists code; then
    VSCODE_VERSION=stable
    curl -L "https://code.visualstudio.com/sha/download?build=${VSCODE_VERSION}&os=linux-deb-x64" -o code.deb
    sudo dpkg -i code.deb
    rm "code.deb"
  else
    echo "  >> vscode is already installed <<"
  fi

  apply_dotfiles vscode
}

install_chatgpt_desktop() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists chatgpt; then
    CODEX_VERSION=latest

    curl -L "https://persistent.oaistatic.com/codex-app-prod/linux/deb/${CODEX_VERSION}/chatgpt_amd64.deb" -o chatgpt_amd64.deb
    sudo dpkg -i chatgpt_amd64.deb
    rm "chatgpt_amd64.deb"
  else
    echo "  >> chatgpt is already installed <<"
  fi
}

install_codex() {
  local force="${1:-false}"

  if command -v codex >/dev/null 2>&1 && [[ "$force" != "true" ]]; then
    echo "Codex CLI is already installed."
    return 0
  fi

  echo "Installing Codex CLI..."

  curl -fsSL https://chatgpt.com/codex/install.sh | sh
}

install_vscode() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists code; then
    echo "code code/add-microsoft-repo boolean true" | sudo debconf-set-selections

    MS_KEYRING_DIR="/etc/apt/keyrings"
    MS_KEYRING_FILE="${MS_KEYRING_DIR}/packages.microsoft.gpg"
    VSCODE_REPO_FILE="/etc/apt/sources.list.d/vscode.list"
    VSCODE_REPO_LINE="deb [arch=amd64,arm64,armhf signed-by=${MS_KEYRING_FILE}] https://packages.microsoft.com/repos/code stable main"

    sudo install -d -m 0755 "$MS_KEYRING_DIR"

    if [ ! -f "$MS_KEYRING_FILE" ] || ! sudo gpg --no-default-keyring --keyring "$MS_KEYRING_FILE" --list-keys >/dev/null 2>&1; then
      wget -qO- https://packages.microsoft.com/keys/microsoft.asc | sudo gpg --dearmor | sudo tee "$MS_KEYRING_FILE" >/dev/null
      sudo chmod a+r "$MS_KEYRING_FILE" # Garante que as permissões estejam corretas
    else
      echo "  >> Microsoft GPG key already validated <<"
    fi

    if ! sudo grep -qF "$VSCODE_REPO_LINE" "$VSCODE_REPO_FILE"; then
      echo "$VSCODE_REPO_LINE" | sudo tee "$VSCODE_REPO_FILE" >/dev/null
    else
      echo "  >> VSCode repo already configured <<"
    fi

    if [ -f "packages.microsoft.gpg" ]; then
      rm -f packages.microsoft.gpg
    fi

    sudo apt update && sudo apt install -y code
  else
    echo "  >> vscode is already installed <<"
  fi

  apply_dotfiles vscode
}

install_sql_beekeeper() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists beekeeper-studio; then
    BEEKEEPER_VERSION=5.2.12
    curl -L "https://github.com/beekeeper-studio/beekeeper-studio/releases/download/v${BEEKEEPER_VERSION}/beekeeper-studio_${BEEKEEPER_VERSION}_amd64.deb" -o beekeeper-studio.deb
    sudo dpkg -i beekeeper-studio.deb
    rm "beekeeper-studio.deb"
  else
    echo "  >> beekeeper-studio is already installed <<"
  fi
}

install_mongodb_compass() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists mongodb-compass; then
    COMPASS_VERSION=1.46.5
    curl -L https://downloads.mongodb.com/compass/mongodb-compass_${COMPASS_VERSION}_amd64.deb -o mongodb-compass.deb
    sudo dpkg -i mongodb-compass.deb
    rm "mongodb-compass.deb"
  else
    echo "  >> mongodb-compass is already installed <<"
  fi
}

install_httpie() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists httpie; then
    HTTP_REPO_FILE="/etc/apt/sources.list.d/httpie.list"
    HTTP_REPO_LINE="deb [arch=amd64 signed-by=/usr/share/keyrings/httpie.gpg] https://packages.httpie.io/deb ./"
    if ! sudo grep -qF "$HTTP_REPO_LINE" "$HTTP_REPO_FILE"; then
      echo "$HTTP_REPO_LINE" | sudo tee "$HTTP_REPO_FILE" >/dev/null
    fi

    curl -SsL https://packages.httpie.io/deb/KEY.gpg | sudo gpg --dearmor -o /usr/share/keyrings/httpie.gpg
    echo "deb [arch=amd64 signed-by=/usr/share/keyrings/httpie.gpg] https://packages.httpie.io/deb ./" | sudo tee /etc/apt/sources.list.d/httpie.list >/dev/null
    sudo apt update && sudo apt install httpie -y

  else
    echo "  >> httpie is already installed <<"
  fi
}

install_ardm() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists another-redis-desktop-manager; then
    sudo snap install another-redis-desktop-manager

  else
    echo "  >> another-redis-desktop-manager is already installed <<"
  fi
}

# INTERNET GUI

install_chrome() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists google-chrome; then
    curl -L https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb -o google-chrome.deb
    sudo dpkg -i google-chrome.deb
    rm google-chrome.deb
  else
    echo "  >> google-chrome is already installed <<"
  fi

  apply_dotfiles chrome
}

# COMM GUI

install_thunderbird() {
  local force="${1:-false}"
  local keyring="/etc/apt/keyrings/packages.mozilla.org.asc"
  local sources="/etc/apt/sources.list.d/thunderbird.sources"
  local preferences="/etc/apt/preferences.d/thunderbird"

  if [[ "$force" == "true" ]] ||
    [[ ! -f "$sources" ]] ||
    ! dpkg -s thunderbird 2>/dev/null | grep -q '^Status: install ok installed$'; then

    sudo install -d -m 0755 /etc/apt/keyrings

    # Import Mozilla signing key
    wget -qO- https://packages.mozilla.org/apt/repo-signing-key.gpg |
      sudo tee "$keyring" >/dev/null

    # Verify signing key
    local fingerprint
    fingerprint=$(gpg --show-keys --with-colons "$keyring" |
      awk -F: '$1 == "fpr" {print $10; exit}')

    if [[ "$fingerprint" != "35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3" ]]; then
      echo "  >> Invalid Mozilla signing key <<"
      return 1
    fi

    # Configure Mozilla APT repository
    sudo tee "$sources" >/dev/null <<EOF
Types: deb
URIs: https://packages.mozilla.org/apt
Suites: thunderbird-deb
Components: main
Signed-By: $keyring
EOF

    # Prioritize Mozilla packages over Ubuntu Snap
    sudo tee "$preferences" >/dev/null <<'EOF'
Package: thunderbird*
Pin: origin packages.mozilla.org
Pin-Priority: 1000
EOF

    # Install or upgrade Thunderbird
    sudo apt-get update || return 1
    sudo apt-get install -y thunderbird || return 1

    # Remove legacy symbolic link
    if [[ -L /usr/local/bin/thunderbird ]] &&
      [[ "$(readlink /usr/local/bin/thunderbird)" == "/opt/thunderbird/thunderbird" ]]; then
      sudo unlink /usr/local/bin/thunderbird || return 1
    fi

    hash -r

  else
    echo "  >> thunderbird is already installed <<"
  fi
}

install_ms_teams() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists teams-for-linux; then
    sudo snap install teams-for-linux
  else
    echo "  >> teams-for-linux is already installed <<"
  fi
}

install_ferdium() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists ferdium; then
    FERDIUM_VERSION=7.2.3 #7.1.1
    curl -L https://github.com/ferdium/ferdium-app/releases/download/v${FERDIUM_VERSION}/Ferdium-linux-${FERDIUM_VERSION}-amd64.deb -o ferdium-linux.deb
    sudo dpkg -i ferdium-linux.deb
    rm ferdium-linux.deb
  else
    echo "  >> ferdium is already installed <<"
  fi
  if [[ -f ~/.config/autostart/ferdium.desktop ]]; then
    rm ~/.config/autostart/ferdium.desktop
  fi
  if [[ -f ~/.local/share/applications/ferdium.desktop ]]; then
    rm ~/.local/share/applications/ferdium.desktop
  fi
  mkdir -p ~/.local/share/applications
  stow -d ~/system-setup/dotfiles -t ~/ ferdium
}

install_csvlens() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists csvlens; then
    CSVLENS_VERSION=0.15.1
    curl -L https://github.com/YS-L/csvlens/releases/download/v${CSVLENS_VERSION}/csvlens-x86_64-unknown-linux-gnu.tar.xz -o csvlens.tar.xz
    tar -xJf csvlens.tar.xz -C ./
    sudo install -o root -g root -m 0755 csvlens-x86_64-unknown-linux-gnu/csvlens /usr/local/bin/csvlens
    rm csvlens.tar.xz
    rm -rf csvlens-x86_64-unknown-linux-gnu
  else
    echo "  >> csvlens is already installed <<"
  fi
}

## BASE

install_brave() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists brave-browser; then
    curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
    curl -fsSLo /etc/apt/sources.list.d/brave-browser-release.sources https://brave-browser-apt-release.s3.brave.com/brave-browser.sources

    sudo apt update && sudo apt install brave-browser -y
  else
    echo "  >> brave-browser is already installed <<"
  fi

  apply_dotfiles brave
}

install_spotify() {
  local force="${1:-false}"
  local keyring="/etc/apt/keyrings/spotify.asc"
  local sources="/etc/apt/sources.list.d/spotify.sources"
  local key_url="https://download.spotify.com/debian/pubkey_5384CE82BA52C83A.asc"

  if [[ "$force" == "true" ]] ||
    ! command_exists spotify ||
    [[ ! -f "$sources" ]] ||
    [[ ! -f "$keyring" ]]; then

    # Install repository signing key
    sudo install -d -m 0755 /etc/apt/keyrings || return 1
    sudo curl -fsSL "$key_url" -o "$keyring" || return 1
    sudo chmod 644 "$keyring" || return 1

    # Configure APT repository
    sudo tee "$sources" >/dev/null <<EOF
Types: deb
URIs: https://repository.spotify.com/
Suites: stable
Components: non-free
Architectures: amd64
Signed-By: $keyring
EOF

    # Remove legacy repository and signing key
    sudo rm -f /etc/apt/sources.list.d/spotify.list
    sudo rm -f /etc/apt/trusted.gpg.d/spotify.gpg

    # Install or upgrade Spotify
    sudo apt-get update || return 1
    sudo apt-get install -y spotify-client || return 1

  else
    echo "  >> spotify-client is already installed <<"
  fi

  apply_dotfiles spotify
}

install_mmex() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists mmex; then
    MMEX_VERSION=1.9.4
    MMEX_FULL_NAME="mmex_${MMEX_VERSION}-Ubuntu.24.04.noble_amd64.deb"

    curl -L "https://github.com/moneymanagerex/moneymanagerex/releases/download/v${MMEX_VERSION}/${MMEX_FULL_NAME}" -o ${MMEX_FULL_NAME}
    sudo apt install ./"${MMEX_FULL_NAME}" -y
    rm "${MMEX_FULL_NAME}"
  else
    echo "  >> mmex is already installed <<"
  fi

  apply_dotfiles mmex
}

configure_zsh() {
  DESIRED_SHELL=$(which zsh)

  if [ "$SHELL" != "$DESIRED_SHELL" ]; then
    chsh -s "$DESIRED_SHELL"
  else
    echo "  >> zsh is already configured <<"
  fi

  if [ ! -d "$HOME/.oh-my-zsh" ]; then
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
  else
    echo "  >> oh-my-zsh is already installed <<"
  fi

  apply_dotfiles zsh
}

configure_dotfiles() {
  #git clone https://github.com/RRSantos/system-setup.git ~/system-setup

  if [[ -f ~/.gitconfig ]]; then
    rm ~/.gitconfig
  fi
  stow -d ~/system-setup/dotfiles -t ~/ gitconfig

  if [[ -d ~/.config/kitty ]]; then
    rm -rf ~/.config/kitty
  fi
  mkdir -p ~/.local/share/applications
  stow -d ~/system-setup/dotfiles -t ~/ kitty
}

install_starship() {
  local force="${1:-false}"
  local starship_version="v1.27.0"
  if [[ "$force" == "true" ]] || ! command_exists starship; then
    local install_script
    install_script="$(mktemp)" || return 1
    mkdir -p "$HOME/.local/bin" || {
      rm -f "$install_script"
      return 1
    }
    if ! curl -fsSL https://starship.rs/install.sh -o "$install_script"; then
      rm -f "$install_script"
      return 1
    fi
    if ! sh "$install_script" --yes --bin-dir "$HOME/.local/bin" --version "$starship_version"; then
      rm -f "$install_script"
      return 1
    fi
    rm -f "$install_script"
  else
    echo "  >> Starship is already installed <<"
  fi

}

install_powerlevel10k() {
  local force="${1:-false}"
  POWERLEVEL10K_DIR="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
  if [[ "$force" == "true" ]] || [ ! -d "$POWERLEVEL10K_DIR" ]; then
    git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$POWERLEVEL10K_DIR"
  else
    echo "  >> Powerlevel10k is already installed <<"
  fi
}

install_fonts() {
  FONT_DIR=$HOME/.local/share/fonts
  NF_VERSION=v3.4.0
  BASE_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/${NF_VERSION}"
  FONTS=(
    "FiraCode.zip"
    "Inconsolata.zip"
    "Meslo.zip"
    "Mononoki.zip",
    "RobotoMono.zip"
  )

  if [ ! -d "$FONT_DIR" ]; then
    mkdir -p "$FONT_DIR"
  fi

  for font_file in "${FONTS[@]}"; do
    curl -L "$BASE_URL/$font_file" -o $font_file
    unzip -o $font_file "*.ttf" -d $FONT_DIR
    rm "$font_file"
  done
  curl -L "https://github.com/google/fonts/raw/refs/heads/main/ofl/inter/Inter%5Bopsz,wght%5D.ttf" -o "$FONT_DIR/Inter.ttf"

  fc-cache -fv

}

install_kitty() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists kitty; then
    curl -L https://sw.kovidgoyal.net/kitty/installer.sh | sh /dev/stdin
    cp $HOME/.local/kitty.app/share/applications/kitty.desktop ~/.local/share/applications/
    # If you want to open text files and images in kitty via your file manager also add the kitty-open.desktop file
    cp $HOME/.local/kitty.app/share/applications/kitty-open.desktop $HOME/.local/share/applications/
    # Update the paths to the kitty and its icon in the kitty desktop file(s)
    sed -i "s|Icon=kitty|Icon=$(readlink -f $HOME)/.local/kitty.app/share/icons/hicolor/256x256/apps/kitty.png|g" $HOME/.local/share/applications/kitty*.desktop
    sed -i "s|Exec=kitty|Exec=$(readlink -f $HOME)/.local/kitty.app/bin/kitty|g" $HOME/.local/share/applications/kitty*.desktop
    # Make xdg-terminal-exec (and hence desktop environments that support it use kitty)
    echo 'kitty.desktop' >$HOME/.config/xdg-terminals.list
  else
    echo "  >> kitty is already installed <<"
  fi
}

install_wezterm() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists wezterm; then
    local keyring="/usr/share/keyrings/wezterm-fury.gpg"
    local source_file="/etc/apt/sources.list.d/wezterm.sources"

    if ! command_exists curl || ! command_exists gpg; then
      sudo apt update && sudo apt install -y ca-certificates curl gnupg || return 1
    fi

    if [[ ! -s "$keyring" ]]; then
      curl -fsSL https://apt.fury.io/wez/gpg.key | sudo gpg --dearmor --yes -o "$keyring" || return 1
      sudo chmod 0644 "$keyring" || return 1
    fi

    if [[ ! -e "$source_file" ]]; then
      printf "%s\n" \
        "Types: deb" \
        "URIs: https://apt.fury.io/wez/" \
        "Suites: *" \
        "Components: *" \
        "Signed-By: $keyring" | sudo tee "$source_file" >/dev/null || return 1
    fi

    sudo apt update && sudo apt install -y wezterm || return 1
  else
    echo "  >> wezterm is already installed <<"
  fi

  apply_dotfiles wezterm
}

install_flameshot() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists flameshot; then
    sudo apt update && sudo apt install flameshot -y

  else
    echo "  >> flameshot is already installed <<"
  fi
}

install_onlyoffice() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! is_flatpak_installed org.onlyoffice.desktopeditors; then
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    flatpak install flathub org.onlyoffice.desktopeditors -y
  else
    echo "  >> onlyoffice is already installed <<"
  fi
}

install_evince() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists evince; then
    sudo apt install evince -y

  else
    echo "  >> evince is already installed <<"
  fi
}

install_bruno() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists bruno; then
    sudo mkdir -p /etc/apt/keyrings
    sudo apt update && sudo apt install gpg curl -y
    curl -fsSL "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x9FA6017ECABE0266" | gpg --dearmor | sudo tee /etc/apt/keyrings/bruno.gpg >/dev/null
    echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/bruno.gpg] http://debian.usebruno.com/ bruno stable" | sudo tee /etc/apt/sources.list.d/bruno.list
    sudo apt update && sudo apt install bruno -y
  else
    echo "  >> bruno is already installed <<"
  fi
}

install_bitwarden() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! is_flatpak_installed com.bitwarden.desktop; then
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    flatpak install flathub com.bitwarden.desktop -y
  else
    echo "  >> bitwarden is already installed <<"
  fi
}

install_remmina() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! is_flatpak_installed org.remmina.Remmina; then
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    flatpak install flathub org.remmina.Remmina -y
  else
    echo "  >> remmina is already installed <<"
  fi
}

install_joplin() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! is_appimage_installed joplin; then
    sudo add-apt-repository -y universe
    sudo apt install libfuse2t64 -y
    wget -O - https://raw.githubusercontent.com/laurent22/joplin/dev/Joplin_install_and_update.sh | bash
  else
    echo "  >> joplin is already installed <<"
  fi
}

install_qownnotes() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! is_flatpak_installed org.qownnotes.QOwnNotes; then
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    flatpak install flathub org.qownnotes.QOwnNotes -y
  else
    echo "  >> QOwnNotes is already installed <<"
  fi
}

install_draw_io() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists drawio; then
    curl -L https://github.com/jgraph/drawio-desktop/releases/download/v28.0.6/drawio-amd64-28.0.6.deb -o drawio-amd64.deb
    sudo dpkg -i drawio-amd64.deb
    rm drawio-amd64.deb
  else
    echo "  >> drawio is already installed <<"
  fi
}

install_rclone() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists rclone; then
    sudo -v
    curl https://rclone.org/install.sh | sudo bash
  else
    echo "  >> rclone is already installed <<"
  fi
}

install_onedrive_personal() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists onedrive; then
    wget -qO - https://download.opensuse.org/repositories/home:/npreining:/debian-ubuntu-onedrive/xUbuntu_24.04/Release.key |
      gpg --dearmor |
      sudo tee /usr/share/keyrings/obs-onedrive.gpg >/dev/null

    echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/obs-onedrive.gpg] https://download.opensuse.org/repositories/home:/npreining:/debian-ubuntu-onedrive/xUbuntu_25.10/ ./" |
      sudo tee /etc/apt/sources.list.d/onedrive.list

    sudo apt update && sudo apt install libfuse2t64 -y
    sudo apt install --no-install-recommends --no-install-suggests onedrive -y
  else
    echo "  >> onedrive is already installed <<"
  fi

  if [[ "$force" == "true" ]] || ! is_appimage_installed OneDriveGUI; then
    ONE_DRIVE_CLI_APP_VERSION="1.3.0"
    ONEDRIVE_CLI_APP_IMAGE_URL="https://github.com/bpozdena/OneDriveGUI/releases/download/v${ONE_DRIVE_CLI_APP_VERSION}/OneDriveGUI-${ONE_DRIVE_CLI_APP_VERSION}-x86_64.AppImage"
    INSTALL_DIR="${HOME}/.onedrivegui"
    mkdir -p $INSTALL_DIR
    curl -L $ONEDRIVE_CLI_APP_IMAGE_URL -o OneDriveGUI.AppImage
    chmod a+x OneDriveGUI.AppImage
    mv ./OneDriveGUI.AppImage ${INSTALL_DIR}/
  else
    echo "  >> onedrive-gui is already installed <<"
  fi

  if [[ -f ~/.config/autostart/ondrive_gui.desktop ]]; then
    rm ~/.config/autostart/ondrive_gui.desktop
  fi

  stow -d ~/system-setup/dotfiles -t ~/ ondrive_gui
}

install_insync() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists insync; then
    INSYNC_VERSION=3.9.11.60043
    curl -L "https://cdn.insynchq.com/builds/linux/${INSYNC_VERSION}/insync_${INSYNC_VERSION}-resolute_amd64.deb" -o insync.deb
    sudo dpkg -i insync.deb
    rm "insync.deb"
  else
    echo "  >> insync is already installed <<"
  fi
}

install_obsidian() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists obsidian; then
    OBSIDIAN_VERSION=1.9.14

    curl -L "https://github.com/obsidianmd/obsidian-releases/releases/download/v${OBSIDIAN_VERSION}/obsidian_${OBSIDIAN_VERSION}_amd64.deb" -o obsidian.deb
    sudo dpkg -i obsidian.deb
    rm "obsidian.deb"
  else
    echo "  >> obsidian is already installed <<"
  fi
}

install_codium() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists codium; then
    CODIUM_VERSION=1.105.17075

    curl -L "https://github.com/VSCodium/vscodium/releases/download/${CODIUM_VERSION}/codium_${CODIUM_VERSION}_amd64.deb" -o codium.deb
    sudo dpkg -i codium.deb
    rm "codium.deb"
  else
    echo "  >> codium is already installed <<"
  fi

  apply_dotfiles vscodium
}

install_neovim() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists /opt/nvim-linux-x86_64/bin/nvim; then
    NEOVIM_VERSION=0.13.0
    NEOVIM_PACKAGE_NAME=nvim-linux-x86_64.tar.gz

    curl -L "https://github.com/neovim/neovim/releases/download/v${NEOVIM_VERSION}/${NEOVIM_PACKAGE_NAME}" -o "${NEOVIM_PACKAGE_NAME}"
    sudo rm -rf /opt/nvim-linux-x86_64
    sudo tar -C /opt -xzf "${NEOVIM_PACKAGE_NAME}"
    rm "${NEOVIM_PACKAGE_NAME}"
  else
    echo "  >> neovim is already installed <<"
  fi

  if [[ -d ~/.config/nvim ]]; then
    rm -rf ~/.config/nvim
  fi

  stow -d ~/system-setup/dotfiles -t ~/ nvim
}

install_redshift() {
  sudo apt update && sudo apt install redshift redshift-gtk -y

  stow -d ~/system-setup/dotfiles -t ~/ redshift
  cp configs/redshift/redshift.conf ~/.config/redshift.conf

  systemctl --user daemon-reload
  systemctl --user enable redshift
  systemctl --user start redshift

}

install_eza() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists eza; then
    sudo mkdir -p /etc/apt/keyrings
    wget -qO- https://raw.githubusercontent.com/eza-community/eza/main/deb.asc | sudo gpg --dearmor -o /etc/apt/keyrings/gierens.gpg
    echo "deb [signed-by=/etc/apt/keyrings/gierens.gpg] http://deb.gierens.de stable main" | sudo tee /etc/apt/sources.list.d/gierens.list
    sudo chmod 644 /etc/apt/keyrings/gierens.gpg /etc/apt/sources.list.d/gierens.list
    sudo apt update && sudo apt install -y eza
  else
    echo "  >> eza is already installed <<"
  fi
}

install_batcat() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists batcat; then
    sudo apt install bat -y
  else
    echo "  >> batcat is already installed <<"
  fi
}

install_yazi() {
  local force="${1:-false}"
  sudo apt update && sudo apt install ffmpeg 7zip poppler-utils imagemagick -y
  if [[ "$force" == "true" ]] || ! command_exists yazi; then
    YAZI_VERSION="25.5.31"
    curl -L "https://github.com/sxyazi/yazi/releases/download/v${YAZI_VERSION}/yazi-x86_64-unknown-linux-gnu.zip" -o "yazi.zip"
    unzip -q yazi.zip -d yazi-temp
    sudo mv yazi-temp/*/{ya,yazi} /usr/local/bin
    rm -rf yazi-temp yazi.zip
  else
    echo "  >> yazi already installed <<"
  fi
}

install_dbeaver_ce() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists dbeaver-ce; then
    sudo wget -q -O - https://dbeaver.io/debs/dbeaver.gpg.key | sudo gpg --dearmor -o /usr/share/keyrings/dbeaver.gpg.key
    echo "deb [signed-by=/usr/share/keyrings/dbeaver.gpg.key] https://dbeaver.io/debs/dbeaver-ce /" | sudo tee /etc/apt/sources.list.d/dbeaver.list
    sudo apt-get update && sudo apt-get install dbeaver-ce -y

    # sudo apt update && sudo apt install dbeaver-ce -y
  else
    echo "  >> dbeaver-ce is already installed <<"
  fi
}

install_trivy() {
  local force="${1:-false}"
  TRIVY_VERSION=0.75.0
  TRIVY_PACKAGE_NAME=trivy_Linux-64bit.deb
  if [[ "$force" == "true" ]] || ! command_exists trivy; then
    echo "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-64bit.deb"
    curl -L "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-64bit.deb" -o "${TRIVY_PACKAGE_NAME}"
    sudo dpkg -i "${TRIVY_PACKAGE_NAME}"
    rm "${TRIVY_PACKAGE_NAME}"
  else
    echo "  >> trivy is already installed <<"
  fi
}

install_yq() {
  local force="${1:-false}"

  if [[ "$force" == "true" ]] || ! command_exists yq; then
    sudo curl -L "https://github.com/mikefarah/yq/releases/latest/download/yq_linux_amd64" -o /usr/local/bin/yq
    sudo chmod +x /usr/local/bin/yq
  else
    echo "  >> yq is already installed <<"
  fi
}

install_istioctl() {
  local force="${1:-false}"

  if [[ "$force" == "true" ]] || ! command_exists istioctl; then
    curl -sL https://istio.io/downloadIstioctl | sh
    sudo mv ~/.istioctl/bin/istioctl /usr/local/bin/istioctl
    rm -rf ~/.istioctl
  else
    echo "  >> istioctl is already installed <<"
  fi
}

install_vegeta() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists vegeta; then
    VEGETA_VERSION="12.13.0"
    curl -L "https://github.com/tsenart/vegeta/releases/download/v${VEGETA_VERSION}/vegeta_${VEGETA_VERSION}_linux_amd64.tar.gz" -o "vegeta.tar.gz"
    sudo tar -C /usr/bin -xzf vegeta.tar.gz
    rm "vegeta.tar.gz"
  else
    echo "  >> vegeta is already installed <<"
  fi
}

install_claude_desktop() {
  local force="${1:-}"
  local package="claude-desktop"
  local keyring="/usr/share/keyrings/claude-desktop-archive-keyring.asc"
  local sources="/etc/apt/sources.list.d/claude-desktop.list"
  local fingerprint="31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE"

  if ! command -v claude-desktop >/dev/null 2>&1 || [[ "$force" == "force" ]]; then
    sudo apt-get install -y curl gnupg || return 1

    sudo curl -fsSL \
      https://downloads.claude.ai/claude-desktop/key.asc \
      -o "$keyring" || return 1

    if [[ "$(gpg --show-keys --with-colons "$keyring" |
      awk -F: '$1 == "fpr" {print $10; exit}')" != "$fingerprint" ]]; then
      echo ">> Invalid Claude Desktop signing key <<"
      return 1
    fi

    echo "deb [arch=$(dpkg --print-architecture) signed-by=${keyring}] https://downloads.claude.ai/claude-desktop/apt/stable stable main" |
      sudo tee "$sources" >/dev/null || return 1

    sudo apt-get update || return 1
    sudo apt-get install -y "$package" || return 1
  else
    echo ">> Claude Desktop is already installed <<"
  fi
}

install_claude_cli() {
  local force="${1:-}"

  if ! command -v claude >/dev/null 2>&1 || [[ "$force" == "force" ]]; then
    curl -fsSL https://claude.ai/install.sh | bash
  else
    echo ">> Claude CLI is already installed <<"
  fi
}

install_rtk() {
  local force="${1:-}"

  if ! command -v rtk >/dev/null 2>&1 || [[ "$force" == "force" ]]; then
    curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/master/install.sh | sh
  else
    echo ">> RTK is already installed <<"
  fi
}

install_glab() {
  local force="${1:-}"

  if ! command -v glab >/dev/null 2>&1 || [[ "$force" == "force" ]]; then
    sudo apt install glab
  else
    echo ">> glab is already installed <<"
  fi
}

install_delta() {
  local force="${1:-false}"
  if [[ "$force" == "true" ]] || ! command_exists delta; then
    DELTA_VERSION="0.25.0"
    PACKAGE_NAME="delta-${DELTA_VERSION}-x86_64-unknown-linux-gnu"
    curl -L "https://github.com/dandavison/delta/releases/download/${DELTA_VERSION}/${PACKAGE_NAME}.tar.gz" -o "delta.tar.gz"
    tar -C /tmp -xzf delta.tar.gz
    sudo mv "/tmp/${PACKAGE_NAME}/delta" /usr/bin/delta
    rm -rf "/tmp/${PACKAGE_NAME}/"
    rm "delta.tar.gz"
  else
    echo "  >> delta is already installed <<"
  fi
}
