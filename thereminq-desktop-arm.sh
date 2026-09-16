# install temux on android

proot-distro build --no-cache   -f Dockerfile-arm   -t twobombs/thereminq-desktop:arm64   --install-as thereminq-desktop-arm   .
export PD_DOCKER_AUTH=twobombs:dckr_pat_xxxxxxxx
proot-distro push twobombs/thereminq-desktop:arm64
