#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"

log_task "开始【清理 kube-apiserver 服务】"

# ------------------------- 【Step 1】停止并禁用 kube-apiserver systemd 服务 -------------------------
log_msg "【Step 1】停止 kube-apiserver systemd 服务"
systemctl stop kube-apiserver 2>/dev/null || true
systemctl disable kube-apiserver 2>/dev/null || true
log_success "已停止并禁用 kube-apiserver systemd 服务"

# ------------------------- 【Step 2】删除 kube-apiserver systemd 服务文件 -------------------------
if [ -f "/etc/systemd/system/kube-apiserver.service" ]; then
  log_msg "【Step 2】删除 kube-apiserver systemd 服务文件【/etc/systemd/system/kube-apiserver.service】"
  rm -f /etc/systemd/system/kube-apiserver.service
  systemctl daemon-reload
  log_success "已删除 /etc/systemd/system/kube-apiserver.service 并重载 systemd"
else
  log_msg "【Step 2】kube-apiserver systemd 服务文件【/etc/systemd/system/kube-apiserver.service】不存在，跳过"
fi

# ------------------------- 【Step 3】删除可执行文件 -------------------------
if [ -f "/usr/local/bin/kube-apiserver" ]; then
  log_msg "【Step 3】删除 kube-apiserver 可执行文件【/usr/local/bin/kube-apiserver】"
  rm -f /usr/local/bin/kube-apiserver
  log_success "已删除 /usr/local/bin/kube-apiserver"
else
  log_msg "【Step 3】kube-apiserver 可执行文件【/usr/local/bin/kube-apiserver】不存在，跳过"
fi

log_task "完成【清理 kube-apiserver 服务】"
echo ""
