#!/bin/bash
#
# Install the software needed to deploy cluster stacks from this VM
#
# (c) Kurt Garloff <s7n@garloff.de>, 2/2025
# SPDX-License-Identifier: CC-BY-SA-4.0

# ToDo: Magic to switch b/w apt, zypper, dnf, pacman, ...
ARCH=$(uname -m)
ARCH="${ARCH/x86_64/amd64}"
ARCH="${ARCH/aarch64/arm64}"
OS=$(uname -s | tr A-Z a-z)

# Usage: install_via_pkgmgr pkgnm [pkgnm [...]]
install_via_pkgmgr()
{
	sudo $INSTCMD "$@"
}

# Verify sha256sum
test_sha256()
{
	OUT=$(sha256sum "$1")
	OUT=${OUT%% *}
	if test "$OUT" != "$2"; then return 1; else return 0; fi
}

# Usage install_via_download_bin URL sha256 [newname]
install_via_download_bin()
{
	cd ~/Download
	curl -LO "$1" || return
	FNM="${1##*/}"
	if ! test_sha256 "$FNM" "$2"; then echo "Checksum mismatch for ${FNM}" 1>&2; return 1; fi
	chmod +x "$FNM"
	sudo mv "$FNM" /usr/local/bin/"$3"
}

# Usage install_via_download_bin URL sha256 extrpath [newname]
install_via_download_tgz()
{
	cd ~/Download
	curl -LO "$1" || return
	FNM="${1##*/}"
	if ! test_sha256 "$FNM" "$2"; then echo "Checksum mismatch for ${FNM}" 1>&2; return 1; fi
	tar xvzf "$FNM"
	sudo mv "$3" /usr/local/bin/"$4"
}

# Debian 12 (Bookworm)
mkdir -p ~/Download
INSTCMD="apt-get install -y --no-install-recommends --no-install-suggests"
DEB12_PKGS=(docker.io docker-cli golang jq yq git gh oras python3-openstackclient python3-octaviaclient)
DEB12_TGZS=("https://get.helm.sh/helm-v3.22.2-${OS}-${ARCH}.tar.gz")
DEB12_TCHK=("ceb5ab7ba9f8e973a79c23fe68b5932dbf4f943cb2de0679aaf54e68794a9ffd")
DEB12_TOLD=("${OS}-${ARCH}/helm")
DEB12_TNEW=(".")
DEB12_BINS=("https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-${OS}-${ARCH}"
	    "https://dl.k8s.io/release/v1.36.7/bin/${OS}/${ARCH}/kubectl"
	    "https://github.com/kubernetes-sigs/cluster-api/releases/download/v1.14.5/clusterctl-${OS}-${ARCH}"
	)
DEB12_BCHK=("aee6151561422756b764a4ae28e7f44cda5af5a9eead3cc9985112b1de8d8e0d"
	    "b08f96b43904747897fe569b3c51056b00ddfc67847f6db1bf9fe0c9583a2d26"
	    "90f0993f7586fe49cb5e4b27cc6da3e4d7cfe7f8bc244eabf3900bbf73d9a621"
    )
DEB12_BNEW=("kind" "." "clusterctl")
# Support arm64 (aarch64)
if test "$ARCH" = "arm64"; then
	DEB12_TCHK=("1206981b10ab2ec836a94c9b9041712baf465d58bf89841d57366d4e04c80e7d")
	DEB12_BCHK=("20022bee6cfcd5086cb7234d218e3454e6090022f2a8f55d1fa7fcf42c3867a2"
		    "4e83edb4cc75beae9dc7cfb42be71899d5397a7b6a2384fbe1ae163d4f544aaf"
		    "a5cec18771d950b5bf1fe91e26503d5e2cb2326b027c75b955b6b176630d3179"
	    )
fi

sudo apt-get update
install_via_pkgmgr "${DEB12_PKGS[@]}" || exit 1
for i in $(seq 0 $((${#DEB12_TGZS[*]}-1))); do
	install_via_download_tgz "${DEB12_TGZS[$i]}" "${DEB12_TCHK[$i]}" "${DEB12_TOLD[$i]}" "${DEB12_TNEW[$i]}" || exit 2
done
for i in $(seq 0 $((${#DEB12_BINS[*]}-1))); do
	install_via_download_bin "${DEB12_BINS[$i]}" "${DEB12_BCHK[$i]}" "${DEB12_BNEW[$i]}" || exit 3
done

GOBIN=/tmp go install github.com/drone/envsubst/v2/cmd/envsubst@latest
sudo mv /tmp/envsubst /usr/local/bin/

test -e "~/.bash_aliases" || echo -e "alias ll='ls -lF'\nalias k=kubectl" > ~/.bash_aliases
sudo groupmod -a -U `whoami` docker
sudo systemctl enable --now docker

