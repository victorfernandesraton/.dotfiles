#!/bin/zsh
set -euo pipefail

DIR="${HOME}/git/personal/neovim"
# Branch de release: contém backports pós-tag que ainda não geraram release.
BRANCH="release-0.12"
# Guarda o SHA compilado para pular builds desnecessários. Apague este arquivo para forçar o build.
STATE_FILE="${HOME}/.cache/nvim-last-build-commit"

cd "$DIR" || {
  echo "Diretório não encontrado: $DIR" >&2
  exit 1
}

# Evita descartar alterações locais ao trocar de branch.
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Há alterações locais no repositório. Guarde-as ou descarte-as antes de continuar." >&2
  exit 1
fi

# Busca o branch de release; não faz pull de stable/nightly/master.
git fetch --force origin "refs/heads/${BRANCH}:refs/remotes/origin/${BRANCH}"

UPSTREAM_SHA="$(git rev-parse "origin/${BRANCH}")"

# Pula o build se nenhum commit novo chegou desde a última compilação bem-sucedida.
LAST_SHA="$(cat "${STATE_FILE}" 2>/dev/null || true)"
if [[ -n "${LAST_SHA}" && "${LAST_SHA}" == "${UPSTREAM_SHA}" ]]; then
  echo "Nada para atualizar: já compilado a partir de ${UPSTREAM_SHA:0:10} (${BRANCH})."
  exit 0
fi

git checkout --detach "origin/${BRANCH}"

# Remove build e dependências em cache da versão anterior.
make distclean

# Compile como usuário normal, nunca com sudo.
make CMAKE_BUILD_TYPE=Release

# Confirme que o executável foi compilado a partir do branch esperado.
./build/bin/nvim --version | head -n 1

cd build

# Remove pacotes antigos para não instalar acidentalmente um .deb desatualizado.
rm -f nvim-linux-*.deb(N)

# Gere o pacote como usuário normal.
cpack -G DEB

# Escolha o nome do pacote conforme a arquitetura Debian.
ARCH="$(dpkg --print-architecture)"
case "$ARCH" in
  amd64) ARCH="x86_64" ;;
  arm64) ARCH="arm64" ;;
  *)
    echo "Arquitetura não tratada pelo script: $ARCH" >&2
    exit 1
    ;;
esac

PACKAGE="nvim-linux-${ARCH}.deb"
if [[ ! -f "$PACKAGE" ]]; then
  echo "Pacote esperado não foi gerado: $PACKAGE" >&2
  echo "Pacotes encontrados: ${(j:, :)nvim-linux-*.deb(N)}" >&2
  exit 1
fi

sudo dpkg -i "$PACKAGE"

# Registra o commit compilado para pular builds redundantes em execuções futuras.
mkdir -p "${STATE_FILE:h}"
echo "${UPSTREAM_SHA}" > "${STATE_FILE}"

