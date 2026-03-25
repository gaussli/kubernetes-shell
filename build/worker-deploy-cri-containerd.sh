#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 CRI 组件 containerd】"

# ------------------------- 安装 runc 必要依赖 -------------------------
log_msg "【Step 1】安装 runc 必要依赖"
dnf install -y libseccomp container-selinux
log_success "安装 runc 必要依赖完成"

# ------------------------- 下载并安装 runc 可执行文件 -------------------------
log_msg "【Step 2】下载并安装 runc 可执行文件"
RUNC_ABSOLUTE_BIN="${SCRIPT_DIR}/runc.amd64"
RUNC_DOWNLOAD_URL="https://github.com/opencontainers/runc/releases/download/v${RUNC_VERSION}/runc.amd64"

if [ ! -f "${RUNC_ABSOLUTE_BIN}" ]; then
  log_msg "下载 runc v${RUNC_VERSION} 可执行文件到 ${SCRIPT_DIR}"
  wget -P ${SCRIPT_DIR} "${RUNC_DOWNLOAD_URL}"
fi

log_msg "安装 runc v${RUNC_VERSION} 可执行文件，并设置权限"
install -m 755 ${RUNC_ABSOLUTE_BIN} /usr/local/sbin/runc
log_success "安装 runc v${RUNC_VERSION} 可执行文件完成，路径：/usr/local/sbin/runc"

# ------------------------- 下载并安装 containerd 可执行文件 -------------------------
log_msg "【Step 3】下载并安装 containerd 可执行文件"
CONTAINERD_BIN="/usr/local/bin/containerd"
CONTAINERD_TAR="containerd-${CONTAINERD_VERSION}-linux-amd64.tar.gz"
CONTAINERD_ABSOLUTE_TAR="${SCRIPT_DIR}/${CONTAINERD_TAR}"
CONTAINERD_DOWNLOAD_URL="https://github.com/containerd/containerd/releases/download/v${CONTAINERD_VERSION}/${CONTAINERD_TAR}"

if [ ! -f "${CONTAINERD_BIN}" ]; then
    if [ ! -f "${CONTAINERD_ABSOLUTE_TAR}" ]; then
        log_msg "下载 containerd v${CONTAINERD_VERSION} 可执行文件压缩包 ${CONTAINERD_TAR} 到 ${SCRIPT_DIR}"
        wget -P ${SCRIPT_DIR} "${CONTAINERD_DOWNLOAD_URL}"
    fi

    log_msg "解压 containerd v${CONTAINERD_VERSION} 可执行文件压缩包 ${CONTAINERD_TAR} 到 /usr/local"
    tar -C /usr/local -xzf ${CONTAINERD_ABSOLUTE_TAR}
else
    log_success "containerd 已安装在 ${CONTAINERD_BIN}，跳过安装步骤"
fi

# ------------------------- 配置 containerd cgroup 驱动 -------------------------
log_msg "【Step 4】配置 containerd cgroup 驱动"
# 生成默认配置并修改 cgroup 驱动为 systemd
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml
log_success "配置 containerd cgroup 驱动完成，已设置为 systemd"

# ------------------------- 配置 containerd config_path 属性（用于 certs.d 目录配置镜像加速） -------------------------
log_msg "【Step 5】配置 containerd config_path 属性（用于 certs.d 目录配置镜像加速）"
# 启用 config_path（用于 certs.d 目录配置镜像加速）
if grep -q "config_path =" /etc/containerd/config.toml; then
    sed -i 's|#\(config_path = ""\)|\1|' /etc/containerd/config.toml
    sed -i 's|config_path = ""|config_path = "/etc/containerd/certs.d"|' /etc/containerd/config.toml
else
    sed -i '/\[plugins."io.containerd.grpc.v1.cri".registry\]/a \    config_path = "/etc/containerd/certs.d"' /etc/containerd/config.toml
fi
log_success "配置 containerd config_path 属性完成，已设置为 /etc/containerd/certs.d"

# ------------------------- 配置 containerd 镜像加速（DaoCloud 代理） -------------------------
log_msg "【Step 6】配置 containerd 镜像加速（DaoCloud 代理）"
# 创建 certs.d 目录
mkdir -p /etc/containerd/certs.d
log_success "创建 containerd certs.d 目录完成"

# 配置镜像加速（DaoCloud 代理）
echo ">>> 配置镜像加速"
for registry in docker.io registry.k8s.io quay.io ghcr.io; do
    mkdir -p /etc/containerd/certs.d/${registry}
    case ${registry} in
        docker.io)
            proxy="https://docker.m.daocloud.io"
            ;;
        registry.k8s.io)
            proxy="https://k8s.m.daocloud.io"
            ;;
        quay.io)
            proxy="https://quay.m.daocloud.io"
            ;;
        ghcr.io)
            proxy="https://ghcr.m.daocloud.io"
            ;;
    esac
    cat > /etc/containerd/certs.d/${registry}/hosts.toml << EOF
server = "https://${registry}"
[host."${proxy}"]
  capabilities = ["pull", "resolve"]
EOF
done
log_success "配置 containerd 镜像加速完成，已配置 DaoCloud 代理"

# ------------------------- 配置 containerd systemd 服务文件 -------------------------
log_msg "【Step 7】配置 containerd systemd 服务文件"
cat > /etc/systemd/system/containerd.service << EOF
# Copyright The containerd Authors.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

[Unit]
Description=containerd container runtime
Documentation=https://containerd.io
After=network.target local-fs.target

[Service]
#uncomment to enable the experimental sbservice (sandboxed) version of containerd/cri integration
#Environment="ENABLE_CRI_SANDBOXES=sandboxed"
ExecStartPre=-/sbin/modprobe overlay
ExecStart=/usr/local/bin/containerd

Type=notify
Delegate=yes
KillMode=process
Restart=always
RestartSec=5
# Having non-zero Limit*s causes performance problems due to accounting overhead
# in the kernel. We recommend using cgroups to do container-local accounting.
LimitNPROC=infinity
LimitCORE=infinity
LimitNOFILE=infinity
# Comment TasksMax if your systemd version does not supports it.
# Only systemd 226 and above support this version.
TasksMax=infinity
OOMScoreAdjust=-999

[Install]
WantedBy=multi-user.target
EOF
log_success "配置 containerd systemd 服务文件完成，路径：/etc/systemd/system/containerd.service"

# ------------------------- 启动 containerd systemd 服务 -------------------------
log_msg "【Step 8】启动 containerd systemd 服务"
systemctl daemon-reload
systemctl enable containerd
systemctl start containerd
log_success "启动 containerd systemd 服务完成"

# ------------------------- 等待 containerd systemd 服务启动 -------------------------
log_msg "【Step 9】等待 containerd systemd 服务启动"
wait_systemd_active "containerd"

log_task "完成【部署 CRI 组件 containerd】"