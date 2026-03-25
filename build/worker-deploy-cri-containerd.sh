#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"

echo "========== Kubernetes 部署脚本【配置 CRI】开始 =========="

# ------------------------- 1. 安装 runc 必要依赖 -------------------------
dnf install -y libseccomp container-selinux
echo "必要依赖安装完成"

cd /usr/local/src
# ------------------------- 2. 安装 runc -------------------------
echo ">>> 安装 runc"
RUNC_VERSION="1.1.12"
if [ ! -f "runc.amd64" ]; then
	wget "https://github.com/opencontainers/runc/releases/download/v${RUNC_VERSION}/runc.amd64"
fi
install -m 755 runc.amd64 /usr/local/sbin/runc
echo "runc ${RUNC_VERSION} 安装完成"

# ------------------------- 3. 安装 containerd -------------------------
echo ">>> 安装 containerd 1.7.7"
CONTAINERD_VERSION="1.7.7"
CONTAINERD_TAR="containerd-${CONTAINERD_VERSION}-linux-amd64.tar.gz"
if [ ! -f "${CONTAINERD_TAR}" ]; then
	wget "https://github.com/containerd/containerd/releases/download/v${CONTAINERD_VERSION}/${CONTAINERD_TAR}"
fi
tar -C /usr/local -xzf ${CONTAINERD_TAR}

# 生成默认配置并修改 cgroup 驱动为 systemd
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml

# 启用 config_path（用于 certs.d 目录配置镜像加速）
if grep -q "config_path =" /etc/containerd/config.toml; then
    sed -i 's|#\(config_path = ""\)|\1|' /etc/containerd/config.toml
    sed -i 's|config_path = ""|config_path = "/etc/containerd/certs.d"|' /etc/containerd/config.toml
else
    sed -i '/\[plugins."io.containerd.grpc.v1.cri".registry\]/a \    config_path = "/etc/containerd/certs.d"' /etc/containerd/config.toml
fi

# 创建 certs.d 目录
mkdir -p /etc/containerd/certs.d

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

# 创建 containerd systemd 服务文件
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

systemctl daemon-reload
systemctl enable containerd
systemctl restart containerd
echo "containerd ${CONTAINERD_VERSION} 已安装并启动"

echo "========== Kubernetes 部署脚本【配置 CRI】完成 =========="