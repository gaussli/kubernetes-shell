#!/bin/bash
# Shell Name：prepare-os.sh
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【OS准备】"

# ------------------------- 操作系统检查 -------------------------
if ! grep -q "Rocky Linux release 9" /etc/redhat-release; then
    log_error "脚本仅支持 Rocky Linux 9.x"
    exit 1
fi
log_success "操作系统检查通过：Rocky Linux 9.x"

# ------------------------- 检查 yum 源并切换到 aliyun 镜像 -------------------------
if ! grep -q "mirrors.aliyun.com" /etc/yum.repos.d/rocky*.repo; then
    sed -e 's|^mirrorlist=|#mirrorlist=|g' \
        -e 's|^#baseurl=|baseurl=|g' \
        -e 's|http://dl.rockylinux.org/$contentdir|https://mirrors.aliyun.com/rockylinux|g' \
        -i.bak \
        /etc/yum.repos.d/rocky*.repo
    dnf makecache
    log_success "yum 源已切换 aliyun 镜像"
else 
    log_success "yum 源无需切换"
fi

# ------------------------- 安装 EPEL 源并切换到 aliyun 镜像 -------------------------
dnf config-manager --set-enabled crb
dnf install -y epel-release
if ! grep -q "mirrors.aliyun.com" /etc/yum.repos.d/epel*.repo; then
    if grep -q "#baseurl=" /etc/yum.repos.d/epel*.repo; then
        sed -e 's|^metalink=|#metalink=|g' \
            -e 's|^#baseurl=|baseurl=|g' \
            -e 's|https://download.example/pub|https://mirrors.aliyun.com|g' \
            -i.bak \
            /etc/yum.repos.d/epel*.repo
        dnf makecache
    fi
    log_success "EPEL 源已切换 aliyun 镜像"
else 
    log_success "EPEL 源无需切换"
fi

# ------------------------- 配置时间同步 -------------------------
# install chrony
dnf install -y chrony

# set config
cat > /etc/chrony.conf << EOF
server ntp.aliyun.com iburst
stratumweight 0
driftfile /var/lib/chrony/drift
rtcsync
makestep 10 3
bindcmdaddress 127.0.0.1
bindcmdaddress ::1
keyfile /etc/chrony.keys
logchange 0.5
logdir /var/log/chrony
EOF

# run chronyd systemd
systemctl daemon-reload
systemctl start chronyd
systemctl enable chronyd

log_task "完成【OS准备】"
echo ""