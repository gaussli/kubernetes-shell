#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

# ------------------------- 配置参数 -------------------------
APP_DESCRIPTION="Kubernetes Controller Manager v${KUBE_VERSION}" # 服务描述
BIND_ADDRESS="${APISERVER_IP}"                                  # 绑定地址


log_task "开始【部署 kube-controller-manager v${KUBE_VERSION} 服务】"

# ==================== 下载并安装 kube-controller-manager 二进制文件 ====================
K8S_TAR="kubernetes-server-linux-amd64.tar.gz"
K8S_DIR="kubernetes/server/bin"
K8S_ABSOLUTE_TAR="${SCRIPT_DIR}/${K8S_TAR}"
K8S_ABSOLUTE_DIR="${SCRIPT_DIR}/${K8S_DIR}"
K8S_ABSOLUTE_BIN="${SCRIPT_DIR}/${K8S_DIR}/kube-controller-manager"
K8S_DOWNLOAD_URL="https://dl.k8s.io/v${KUBE_VERSION}/${K8S_TAR}"

if [ ! -f "${K8S_ABSOLUTE_BIN}" ]; then
    if [ ! -f "${K8S_ABSOLUTE_TAR}" ]; then
        log_msg "下载 Kubernetes ${KUBE_VERSION} 二进制文件压缩包 ${K8S_TAR} 到 ${SCRIPT_DIR}"
        wget -P ${SCRIPT_DIR} "${K8S_DOWNLOAD_URL}"
    fi

    log_msg "解压 Kubernetes ${KUBE_VERSION} 二进制文件"
    tar -C ${SCRIPT_DIR} -xzf ${K8S_ABSOLUTE_TAR}
fi

log_msg "安装 Kubernetes ${KUBE_VERSION} 二进制文件【kube-controller-manager】，并设置权限"
install -m 755 ${K8S_ABSOLUTE_BIN} /usr/local/bin/
log_success "安装 kube-controller-manager 二进制文件完成"

# -------------------------- 生成 kube-controller-manager kubeconfig -------------------------
mkdir -p ${KUBE_CONFIG_DIR}
kubectl config set-cluster cluster \
  --certificate-authority=${KUBE_PKI_DIR}/ca.crt \
  --embed-certs=true \
  --server=https://${APISERVER_IP}:${APISERVER_PORT} \
  --kubeconfig=${KUBE_CONFIG_DIR}/kube-controller-manager.conf

kubectl config set-credentials system:kube-controller-manager \
  --client-certificate=${KUBE_PKI_DIR}/kube-controller-manager.crt \
  --client-key=${KUBE_PKI_DIR}/kube-controller-manager.key \
  --embed-certs=true \
  --kubeconfig=${KUBE_CONFIG_DIR}/kube-controller-manager.conf

kubectl config set-context default \
  --cluster=cluster \
  --user=system:kube-controller-manager \
  --kubeconfig=${KUBE_CONFIG_DIR}/kube-controller-manager.conf

kubectl config use-context default --kubeconfig=${KUBE_CONFIG_DIR}/kube-controller-manager.conf
log_success "生成 kube-controller-manager kubeconfig"

# ------------------------- 设置 kube-controller-manager kubeconfig 文件权限 -------------------------
chmod 600 ${KUBE_CONFIG_DIR}/kube-controller-manager.conf
log_success "设置 kube-controller-manager kubeconfig 文件权限"

# ------------------------- 创建 kube-controller-manager 服务 -------------------------
cat > /etc/systemd/system/kube-controller-manager.service << EOF
[Unit]
Description=${APP_DESCRIPTION}
Documentation=https://github.com/kubernetes/kubernetes
After=kube-apiserver.service

[Service]
ExecStart=/usr/local/bin/kube-controller-manager --kubeconfig=${KUBE_CONFIG_DIR}/kube-controller-manager.conf \
  --authentication-kubeconfig=${KUBE_CONFIG_DIR}/kube-controller-manager.conf \
  --authorization-kubeconfig=${KUBE_CONFIG_DIR}/kube-controller-manager.conf \
  --bind-address=${BIND_ADDRESS} \
  --client-ca-file=${KUBE_PKI_DIR}/ca.crt \
  --cluster-name=cluster \
  --cluster-signing-cert-file=${KUBE_PKI_DIR}/ca.crt \
  --cluster-signing-key-file=${KUBE_PKI_DIR}/ca.key \
  --controllers=*,bootstrapsigner,tokencleaner \
  --leader-elect=true \
  --requestheader-client-ca-file=${KUBE_PKI_DIR}/front-proxy-ca.crt \
  --root-ca-file=${KUBE_PKI_DIR}/ca.crt \
  --service-account-private-key-file=${KUBE_PKI_DIR}/sa.key \
  --service-cluster-ip-range=${SERVICE_CIDR} \
  --use-service-account-credentials=true \
  --v=2

Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
log_success "创建 kube-controller-manager systemd 服务文件，路径：/etc/systemd/system/kube-controller-manager.service"

# ------------------------- 启动 kube-controller-manager 服务 -------------------------
systemctl daemon-reload
systemctl enable kube-controller-manager
systemctl start kube-controller-manager
log_success "启动 kube-controller-manager 服务"

# ------------------------- 等待 kube-controller-manager 服务启动 -------------------------
wait_systemd_active "kube-controller-manager"

log_task "完成【部署 kube-controller-manager v${KUBE_VERSION} 服务】"
echo ""