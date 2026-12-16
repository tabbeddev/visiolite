FROM quay.io/fedora/fedora-bootc:latest

# 1. Enable RPM Fusion Repositories
RUN dnf install -y \
	https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
	https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm

# 2. Install everything
COPY container-manifests/packages.toml /tmp/a-packages.toml
COPY container-manifests/do-packages.py /tmp/a-packages.py
COPY container-manifests/do-services.py /tmp/a-services.py

RUN python3 /tmp/a-packages.py

COPY container-manifests/files.toml /tmp/a-files.toml
COPY container-manifests/do-files.py /tmp/a-files.py

RUN python3 /tmp/a-files.py

RUN dnf swap ffmpeg-free ffmpeg -y --allowerasing

RUN mkdir -p /etc/yum.repos.d && cp /usr/share/dnf5/repos.d/* /etc/yum.repos.d/

# 3. Create user - User Directory will be created by visiolite-fix-homes on bootup
RUN useradd -MG wheel -s /bin/bash tvuser && echo "tvuser:iwanttobechanged" | chpasswd && chfn --full-name "TV User" tvuser

# 4. Copy everything else
COPY container-files/ /
COPY build/container-files/ /

# 5. Finishing touches
RUN python3 /tmp/a-services.py && rm /tmp/a-*