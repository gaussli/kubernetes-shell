#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【访问 kube-apiserver v${KUBE_VERSION} 服务】"

# ------------------------- 下载并安装 kubectl 客户端工具 -------------------------
log_msg "【Step 1】下载并安装 kubectl 客户端工具"
K8S_TAR="kubernetes-client-linux-amd64.tar.gz"
K8S_DIR="kubernetes/client/bin"
K8S_ABSOLUTE_TAR="${SCRIPT_DIR}/${K8S_TAR}"
K8S_ABSOLUTE_DIR="${SCRIPT_DIR}/${K8S_DIR}"
K8S_ABSOLUTE_BIN="${SCRIPT_DIR}/${K8S_DIR}/kubectl"
K8S_DOWNLOAD_URL="https://dl.k8s.io/v${KUBE_VERSION}/${K8S_TAR}"

if [ ! -f "${K8S_ABSOLUTE_BIN}" ]; then
    if [ ! -f "${K8S_ABSOLUTE_TAR}" ]; then
        log_msg "下载 Kubernetes Client ${KUBE_VERSION} 可执行文件压缩包 ${K8S_TAR} 到 ${SCRIPT_DIR}"
        wget -P ${SCRIPT_DIR} "${K8S_DOWNLOAD_URL}"
    fi

    log_msg "解压 Kubernetes Client ${KUBE_VERSION} 可执行文件压缩包"
    tar -C ${SCRIPT_DIR} -xzf ${K8S_ABSOLUTE_TAR}
fi

log_msg "安装 Kubernetes Client ${KUBE_VERSION} 可执行文件【kubectl】，并设置权限"
install -m 755 ${K8S_ABSOLUTE_BIN} /usr/local/bin/
log_success "安装 kubectl 客户端工具完成，路径：${K8S_ABSOLUTE_BIN}"

# ------------------------- 生成 admin kubeconfig -------------------------
log_msg "【Step 2】生成 admin kubeconfig"
KUBE_ADMIN_KUBECONFIG="${KUBE_CONFIG_DIR}/admin.conf"
mkdir -p ${KUBE_CONFIG_DIR}

kubectl config set-cluster cluster \
  --certificate-authority=${KUBE_PKI_DIR}/ca.crt \
  --embed-certs=true \
  --server=https://${APISERVER_IP}:${APISERVER_PORT} \
  --kubeconfig=${KUBE_ADMIN_KUBECONFIG}

kubectl config set-credentials admin \
  --client-certificate=${KUBE_PKI_DIR}/admin.crt \
  --client-key=${KUBE_PKI_DIR}/admin.key \
  --embed-certs=true \
  --kubeconfig=${KUBE_ADMIN_KUBECONFIG}

kubectl config set-context default \
  --cluster=cluster \
  --user=admin \
  --kubeconfig=${KUBE_ADMIN_KUBECONFIG}

kubectl config use-context default --kubeconfig=${KUBE_ADMIN_KUBECONFIG}
log_success "生成 admin kubeconfig"

# ------------------------- 设置 admin kubeconfig 文件权限 -------------------------
log_msg "【Step 3】设置 admin kubeconfig 文件权限"
chmod 600 ${KUBE_ADMIN_KUBECONFIG}
log_success "设置 admin kubeconfig 文件权限"

# ------------------------- 客户端工具配置 -------------------------
log_msg "【Step 4】配置 kubectl 客户端工具访问 API Server"
mkdir -p /root/.kube
cp ${KUBE_CONFIG_DIR}/admin.conf /root/.kube/config
log_success "配置 kubectl 客户端工具访问 API Server"

# ------------------------- 测试访问 API Server -------------------------
log_msg "【Step 5】测试访问 API Server"
kubectl cluster-info

log_task "完成【访问 kube-apiserver v${KUBE_VERSION} 服务】"
echo ""