#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【清理 Kubernetes Control Plane 证书】"

# ------------------------- 删除 Kubernetes Control Plane 证书 -------------------------
if [ -d "${KUBE_PKI_DIR}" ]; then
  log_msg "删除 Kubernetes Control Plane 证书，路径：${KUBE_PKI_DIR}"

  # 根 CA
  rm -f ${KUBE_PKI_DIR}/ca.key 
  rm -f ${KUBE_PKI_DIR}/ca.crt 
  rm -f ${KUBE_PKI_DIR}/ca.srl

  # API Server
  rm -f ${KUBE_PKI_DIR}/apiserver.key 
  rm -f ${KUBE_PKI_DIR}/apiserver.crt 
  rm -f ${KUBE_PKI_DIR}/apiserver.csr 
  rm -f ${KUBE_PKI_DIR}/apiserver_ext.conf

  # API Server kubelet 客户端
  rm -f ${KUBE_PKI_DIR}/apiserver-kubelet-client.key 
  rm -f ${KUBE_PKI_DIR}/apiserver-kubelet-client.crt 
  rm -f ${KUBE_PKI_DIR}/apiserver-kubelet-client.csr

  # kube-controller-manager
  rm -f ${KUBE_PKI_DIR}/kube-controller-manager.key 
  rm -f ${KUBE_PKI_DIR}/kube-controller-manager.crt 
  rm -f ${KUBE_PKI_DIR}/kube-controller-manager.csr

  # kube-scheduler
  rm -f ${KUBE_PKI_DIR}/kube-scheduler.key 
  rm -f ${KUBE_PKI_DIR}/kube-scheduler.crt 
  rm -f ${KUBE_PKI_DIR}/kube-scheduler.csr

  # admin
  rm -f ${KUBE_PKI_DIR}/admin.key 
  rm -f ${KUBE_PKI_DIR}/admin.crt 
  rm -f ${KUBE_PKI_DIR}/admin.csr

  # Service Account
  rm -f ${KUBE_PKI_DIR}/sa.key 
  rm -f ${KUBE_PKI_DIR}/sa.pub

  # Front Proxy
  rm -f ${KUBE_PKI_DIR}/front-proxy-ca.key 
  rm -f ${KUBE_PKI_DIR}/front-proxy-ca.crt 
  rm -f ${KUBE_PKI_DIR}/front-proxy-client.key 
  rm -f ${KUBE_PKI_DIR}/front-proxy-client.crt 
  rm -f ${KUBE_PKI_DIR}/front-proxy-client.csr

  # 可能残留的临时文件
  rm -f ${KUBE_PKI_DIR}/*.csr 
  rm -f ${KUBE_PKI_DIR}/*.conf 
  rm -f ${KUBE_PKI_DIR}/*.srl

  # 如果目录为空则删除目录
  rmdir ${KUBE_PKI_DIR} 2>/dev/null || true

  log_success "Kubernetes Control Plane 证书清理完成"
else
  log_msg "${KUBE_PKI_DIR} 不存在，跳过清理"
fi

log_task "完成【清理 Kubernetes Control Plane 证书】"

echo ""
