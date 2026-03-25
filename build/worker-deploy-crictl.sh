#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 crictl 工具】"

# -------------------------- 下载并安装 crictl 工具 -------------------------
log_msg "【Step 1】下载并安装 crictl 可执行文件"
CRICTL_BIN="/usr/local/bin/crictl"
CRICTL_TAR="crictl-v${CRICTL_VERSION}-linux-amd64.tar.gz"
CRICTL_ABSOLUTE_BIN="${SCRIPT_DIR}/crictl"
CRICTL_ABSOLUTE_TAR="${SCRIPT_DIR}/${CRICTL_TAR}"
CRICTL_DOWNLOAD_URL="https://github.com/kubernetes-sigs/cri-tools/releases/download/v${CRICTL_VERSION}/${CRICTL_TAR}"

if [ ! -f "${CRICTL_BIN}" ]; then
  if [ ! -f "${CRICTL_ABSOLUTE_BIN}" ]; then
    if [ ! -f "${CRICTL_ABSOLUTE_TAR}"]; then
      log_msg "下载 crictl v${CRICTL_VERSION} 可执行文件压缩包 ${CRICTL_TAR} 到 ${SCRIPT_DIR}"
      wget -P ${SCRIPT_DIR} ${CRICTL_DOWNLOAD_URL}
    fi

    log_msg "解压 crictl v${CRICTL_VERSION} 可执行文件压缩包"
    tar -C ${SCRIPT_DIR} -zxf ${CRICTL_ABSOLUTE_TAR}
  fi
  
  log_msg "安装 crictl v${CRICTL_VERSION} 可执行文件，并设置权限"
  install -m 755 ${CRICTL_ABSOLUTE_BIN} /usr/local/bin
  log_success "安装 crictl 可执行文件完成，路径：${CRICTL_BIN}"
else 
  log_success "crictl 已安装在 ${CRICTL_BIN}，跳过安装步骤"
fi

# ------------------------- 配置 crictl 工具 -------------------------
log_msg "【Step 2】配置 crictl 工具"
cat > /etc/crictl.yaml << EOF
runtime-endpoint: unix:///run/containerd/containerd.sock
image-endpoint: unix:///run/containerd/containerd.sock
timeout: 30
debug: false
EOF
log_success "配置 crictl 工具完成，配置文件路径：/etc/crictl.yaml"

# ------------------------- 验证 crictl 工具 -------------------------
log_msg "【Step 3】验证 crictl 工具"
crictl --version

# ------------------------- 使用 crictl 工具 -------------------------
log_msg "【Step 4】使用 crictl 工具"
crictl images