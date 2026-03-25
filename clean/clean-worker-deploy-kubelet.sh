#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【清理 kubelet 服务】"

# ------------------------- 【Step 1】停止并禁用 kubelet systemd 服务 -------------------------
log_msg "【Step 1】停止 kubelet systemd 服务"
systemctl stop kubelet 2>/dev/null || true
systemctl disable kubelet 2>/dev/null || true
log_success "已停止并禁用 kubelet systemd 服务"

# ------------------------- 【Step 2】删除 kubelet systemd 服务文件 -------------------------
if [ -f "/etc/systemd/system/kubelet.service" ]; then
  log_msg "【Step 2】删除 kubelet systemd 服务文件【/etc/systemd/system/kubelet.service】"
  rm -f /etc/systemd/system/kubelet.service
  systemctl daemon-reload
  log_success "已删除 /etc/systemd/system/kubelet.service 并重载 systemd"
else
  log_msg "【Step 2】kubelet systemd 服务文件【/etc/systemd/system/kubelet.service】不存在，跳过"
fi

# ------------------------- 【Step 3】删除 kubelet 数据目录 -------------------------
if [ -d "/var/lib/kubelet" ]; then
  log_msg "【Step 3】删除 kubelet 数据目录【/var/lib/kubelet】"
  rm -rf /var/lib/kubelet
  log_success "已删除 /var/lib/kubelet"
else
  log_msg "【Step 3】kubelet 数据目录【/var/lib/kubelet】不存在，跳过"
fi

# ------------------------- 【Step 4】删除 kubelet kubeconfig 文件 -------------------------
if [ -f "/etc/kubernetes/kubelet.conf" ]; then
  log_msg "【Step 4】删除 kubelet kubeconfig 文件【/etc/kubernetes/kubelet.conf】"
  rm -f /etc/kubernetes/kubelet.conf
  log_success "已删除 /etc/kubernetes/kubelet.conf"
else
  log_msg "【Step 4】kubelet kubeconfig 文件【/etc/kubernetes/kubelet.conf】不存在，跳过"
fi

# ------------------------- 【Step 5】删除 kubelet 静态服务端证书 -------------------------
log_msg "【Step 5】删除 kubelet 静态服务端证书"
rm -f ${KUBE_PKI_DIR}/kubelet-server.crt ${KUBE_PKI_DIR}/kubelet-server.key ${KUBE_PKI_DIR}/kubelet-server.csr ${KUBE_PKI_DIR}/kubelet_server_ext.conf
log_success "已删除 kubelet 静态服务端证书"

# ------------------------- 【Step 6】删除 kubelet 静态客户端证书 -------------------------
log_msg "【Step 6】删除 kubelet 静态客户端证书"
rm -f ${KUBE_PKI_DIR}/kubelet-client.crt ${KUBE_PKI_DIR}/kubelet-client.key ${KUBE_PKI_DIR}/kubelet-client.csr
log_success "已删除 kubelet 静态客户端证书"

# ------------------------- 【Step 7】删除可执行文件 -------------------------
if [ -f "/usr/local/bin/kubelet" ]; then
  log_msg "【Step 7】删除 kubelet 可执行文件【/usr/local/bin/kubelet】"
  rm -f /usr/local/bin/kubelet
  log_success "已删除 /usr/local/bin/kubelet"
else
  log_msg "【Step 7】kubelet 可执行文件【/usr/local/bin/kubelet】不存在，跳过"
fi

log_task "完成【清理 kubelet 服务】"
echo ""
