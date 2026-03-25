#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 kube-apiserver v${KUBE_VERSION} 服务】"

# ------------------------- 下载并安装 kube-apiserver 可执行文件 -------------------------
log_msg "【Step 1】下载并安装 kube-apiserver 可执行文件"
K8S_BIN="/usr/local/bin/kube-apiserver"
K8S_TAR="kubernetes-server-linux-amd64.tar.gz"
K8S_DIR="kubernetes/server/bin"
K8S_ABSOLUTE_TAR="${SCRIPT_DIR}/${K8S_TAR}"
K8S_ABSOLUTE_DIR="${SCRIPT_DIR}/${K8S_DIR}"
K8S_ABSOLUTE_BIN="${SCRIPT_DIR}/${K8S_DIR}/kube-apiserver"
K8S_DOWNLOAD_URL="https://dl.k8s.io/v${KUBE_VERSION}/${K8S_TAR}"

if [ ! -f "${K8S_BIN}" ]; then
  if [ ! -f "${K8S_ABSOLUTE_BIN}" ]; then
    if [ ! -f "${K8S_ABSOLUTE_TAR}" ]; then
      log_msg "下载 Kubernetes ${KUBE_VERSION} 可执行文件压缩包 ${K8S_TAR} 到 ${SCRIPT_DIR}"
      wget -P ${SCRIPT_DIR} "${K8S_DOWNLOAD_URL}"
    fi

    log_msg "解压 Kubernetes ${KUBE_VERSION} 可执行文件压缩包"
    tar -C ${SCRIPT_DIR} -xzf ${K8S_ABSOLUTE_TAR}
  fi

  log_msg "安装 Kubernetes ${KUBE_VERSION} 可执行文件【kube-apiserver】，并设置权限"
  install -m 755 ${K8S_ABSOLUTE_BIN} /usr/local/bin/
  log_success "安装 kube-apiserver 可执行文件完成，路径：${K8S_BIN}"
else
  log_success "kube-apiserver 已安装在 ${K8S_BIN}，跳过安装步骤"
fi

# ------------------------- 创建 kube-apiserver systemd 服务文件 -------------------------
log_msg "【Step 2】创建 kube-apiserver systemd 服务文件"
cat > /etc/systemd/system/kube-apiserver.service << EOF
[Unit]
Description=Kubernetes API Server v${KUBE_VERSION}
Documentation=https://github.com/kubernetes/kubernetes
After=network.target etcd.service

[Service]
ExecStart=/usr/local/bin/kube-apiserver --advertise-address=${APISERVER_IP} \
  --allow-privileged=true \
  --anonymous-auth=false \
  --authorization-mode=Node,RBAC \
  --client-ca-file=${KUBE_PKI_DIR}/ca.crt \
  --enable-admission-plugins=NodeRestriction,NamespaceLifecycle,ServiceAccount,TaintNodesByCondition,Priority,MutatingAdmissionWebhook,ValidatingAdmissionWebhook \
  --enable-aggregator-routing=true \
  --enable-bootstrap-token-auth=true \
  --etcd-cafile=${ETCD_PKI_DIR}/ca.crt \
  --etcd-certfile=${ETCD_PKI_DIR}/client.crt \
  --etcd-keyfile=${ETCD_PKI_DIR}/client.key \
  --etcd-servers=https://${ETCD_IP}:${ETCD_PORT} \
  --kubelet-client-certificate=${KUBE_PKI_DIR}/apiserver-kubelet-client.crt \
  --kubelet-client-key=${KUBE_PKI_DIR}/apiserver-kubelet-client.key \
  --kubelet-certificate-authority=${KUBE_PKI_DIR}/ca.crt \
  --kubelet-preferred-address-types=InternalIP,ExternalIP,Hostname \
  --proxy-client-cert-file=${KUBE_PKI_DIR}/front-proxy-client.crt \
  --proxy-client-key-file=${KUBE_PKI_DIR}/front-proxy-client.key \
  --requestheader-allowed-names=front-proxy-client \
  --requestheader-client-ca-file=${KUBE_PKI_DIR}/front-proxy-ca.crt \
  --requestheader-extra-headers-prefix=X-Remote-Extra- \
  --requestheader-group-headers=X-Remote-Group \
  --requestheader-username-headers=X-Remote-User \
  --secure-port=${APISERVER_PORT} \
  --service-account-issuer=https://kubernetes.default.svc.${CLUSTER_DOMAIN} \
  --service-account-key-file=${KUBE_PKI_DIR}/sa.pub \
  --service-account-signing-key-file=${KUBE_PKI_DIR}/sa.key \
  --service-cluster-ip-range=${SERVICE_CIDR} \
  --service-node-port-range=30000-32767 \
  --tls-cert-file=${KUBE_PKI_DIR}/apiserver.crt \
  --tls-private-key-file=${KUBE_PKI_DIR}/apiserver.key \
  --v=2

Restart=on-failure
RestartSec=5
Type=notify
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
EOF
log_success "创建 kube-apiserver systemd 服务文件，路径：/etc/systemd/system/kube-apiserver.service"

# ------------------------- 启动 kube-apiserver systemd 服务 -------------------------
log_msg "【Step 3】启动 kube-apiserver systemd 服务"
systemctl daemon-reload
systemctl enable kube-apiserver
systemctl start kube-apiserver
log_success "启动 kube-apiserver 服务"

# ------------------------- 等待 kube-apiserver systemd 服务启动 -------------------------
log_msg "【Step 4】等待 kube-apiserver systemd 服务启动"
wait_systemd_active "kube-apiserver"

log_task "完成【部署 kube-apiserver v${KUBE_VERSION} 服务】"
echo ""