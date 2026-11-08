#!/bin/zsh
set -euo pipefail

DIR="${HOME}/git/personal/neovim"
# Branch de release: contém backports pós-tag que ainda não geraram release.
BRANCH="release-0.12"

cd "$DIR" || {
  echo "Diretório não encontrado: $DIR" >&2
  exit 1
}

# Evita descartar alterações locais ao trocar de branch.
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Há alterações locais no repositório. Guarde-as ou descarte-as antes de continuar." >&2
  exit 1
fi

# Busca e seleciona o branch de release; não faz pull de stable/nightly/master.
git fetch --force origin "refs/heads/${BRANCH}:refs/remotes/origin/${BRANCH}"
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

