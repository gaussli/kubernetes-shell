#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 kube-proxy v${KUBE_VERSION} 服务】"

# ------------------------- 下载并安装 kube-proxy 可执行文件 -------------------------
log_msg "【Step 1】下载并安装 kube-proxy 可执行文件"
K8S_BIN="/usr/local/bin/kube-proxy"
K8S_TAR="kubernetes-node-linux-amd64.tar.gz"
K8S_DIR="kubernetes/node/bin"
K8S_ABSOLUTE_TAR="${SCRIPT_DIR}/${K8S_TAR}"
K8S_ABSOLUTE_DIR="${SCRIPT_DIR}/${K8S_DIR}"
K8S_ABSOLUTE_BIN="${SCRIPT_DIR}/${K8S_DIR}/kube-proxy"
DOWNLOAD_URL="https://dl.k8s.io/v${KUBE_VERSION}/${K8S_TAR}"

if [ ! -f "${K8S_BIN}" ]; then
  if [ ! -f "${K8S_ABSOLUTE_BIN}" ]; then
    if [ ! -f "${K8S_ABSOLUTE_TAR}" ]; then
      log_msg "下载 Kubernetes ${KUBE_VERSION} 可执行文件压缩包 ${K8S_TAR} 到 ${SCRIPT_DIR}"
      wget -P ${SCRIPT_DIR} "${K8S_DOWNLOAD_URL}"
    fi

    log_msg "解压 Kubernetes ${KUBE_VERSION} 可执行文件压缩包"
    tar -C ${SCRIPT_DIR} -xzf ${K8S_ABSOLUTE_TAR}
  fi
  
  log_msg "安装 Kubernetes ${KUBE_VERSION} 可执行文件【kube-proxy】，并设置权限"
  install -m 755 ${K8S_ABSOLUTE_BIN} /usr/local/bin/
  log_success "安装 kube-proxy 可执行文件完成，路径：${K8S_BIN}"
else
  log_success "kube-proxy 已安装在 ${K8S_BIN}，跳过安装步骤"
fi

# ------------------------- 生成 kube-proxy 客户端证书 -------------------------
log_msg "【Step 2】生成 kube-proxy 客户端证书"
CLIENT_CERT="${KUBE_PKI_DIR}/kube-proxy.crt"
CLIENT_KEY="${KUBE_PKI_DIR}/kube-proxy.key"
CLIENT_CSR="${KUBE_PKI_DIR}/kube-proxy.csr"

if [ ! -f "${CLIENT_CERT}" ] || [ ! -f "${CLIENT_KEY}" ]; then
    # 客户端证书私钥
    openssl genrsa -out ${CLIENT_KEY} 2048
    # 客户端证书请求
    openssl req -new -key ${CLIENT_KEY} \
        -subj "/CN=system:kube-proxy" \
        -out ${CLIENT_CSR}
    # 客户端证书签发
    openssl x509 -req -in ${CLIENT_CSR} \
        -CA ${KUBE_PKI_DIR}/ca.crt -CAkey ${KUBE_PKI_DIR}/ca.key -CAcreateserial \
        -out ${CLIENT_CERT} -days ${DAYS} -sha256
    # 删除临时请求文件
    rm -f ${CLIENT_CSR}
    log_success "生成 kube-proxy 客户端证书完成，路径：${CLIENT_CERT} & ${CLIENT_KEY}"
else
    log_success "kube-proxy 客户端证书已存在【${CLIENT_CERT} & ${CLIENT_KEY}】，跳过生成步骤"
fi

# ------------------------- 生成 kube-proxy kubeconfig -------------------------
log_msg "【Step 3】生成 kube-proxy kubeconfig"
KUBEPROXY_KUBECONFIG="${KUBE_CONFIG_DIR}/kube-proxy.conf"
mkdir -p ${KUBE_CONFIG_DIR}
kubectl config set-cluster cluster \
    --certificate-authority=${KUBE_PKI_DIR}/ca.crt \
    --embed-certs=true \
    --server=https://${APISERVER_IP}:${APISERVER_PORT} \
    --kubeconfig=${KUBEPROXY_KUBECONFIG}

kubectl config set-credentials system:kube-proxy \
    --client-certificate=${CLIENT_CERT} \
    --client-key=${CLIENT_KEY} \
    --embed-certs=true \
    --kubeconfig=${KUBEPROXY_KUBECONFIG}

kubectl config set-context default \
    --cluster=cluster \
    --user=system:kube-proxy \
    --kubeconfig=${KUBEPROXY_KUBECONFIG}

kubectl config use-context default --kubeconfig=${KUBEPROXY_KUBECONFIG}
log_success "生成 kube-proxy kubeconfig"

# ------------------------- 设置 kube-proxy kubeconfig 文件权限 -------------------------
log_msg "【Step 4】设置 kube-proxy kubeconfig 文件权限"
chmod 600 ${KUBEPROXY_KUBECONFIG}
log_success "设置 kube-proxy kubeconfig 文件权限"

# ------------------------- 创建 KubeProxyConfiguration 配置文件 -------------------------
log_msg "【Step 5】创建 KubeProxyConfiguration 配置文件"
mkdir -p /var/lib/kube-proxy
cat > /var/lib/kube-proxy/config.yaml << EOF
apiVersion: kubeproxy.config.k8s.io/v1alpha1
kind: KubeProxyConfiguration
bindAddress: 0.0.0.0
clientConnection:
  kubeconfig: ${KUBEPROXY_KUBECONFIG}
clusterCIDR: ${SERVICE_CIDR}
hostnameOverride: ${NODE_IP}
mode: iptables
iptables:
  masqueradeAll: false
  masqueradeBit: 14
  minSyncPeriod: 0s
  syncPeriod: 30s
conntrack:
  maxPerCore: 32768
  min: 131072
  tcpCloseWaitTimeout: 1h0m0s
  tcpEstablishedTimeout: 24h0m0s
EOF
log_success "创建 KubeProxyConfiguration 配置文件完成，路径：/var/lib/kube-proxy/config.yaml"

# ==================== 创建 kube-proxy systemd 服务 ====================
log_msg "【Step 6】创建 kube-proxy systemd 服务"
cat > /etc/systemd/system/kube-proxy.service << EOF
[Unit]
Description=Kubernetes Kube Proxy v${KUBE_VERSION}
Documentation=https://github.com/kubernetes/kubernetes
After=network.target

[Service]
ExecStart=/usr/local/bin/kube-proxy \
  --config=/var/lib/kube-proxy/config.yaml \
  --v=2

Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
log_success "创建 kube-proxy systemd 服务完成，路径：/etc/systemd/system/kube-proxy.service"

# ------------------------- 启动 kube-proxy systemd 服务 -------------------------
log_msg "【Step 7】启动 kube-proxy systemd 服务"
systemctl daemon-reload
systemctl enable kube-proxy
systemctl start kube-proxy
log_success "启动 kube-proxy 服务"

# ------------------------- 等待 kube-proxy systemd 服务启动 -------------------------
log_msg "【Step 8】等待 kube-proxy systemd 服务启动"
wait_systemd_active "kube-proxy"

log_task "完成【部署 kube-proxy v${KUBE_VERSION} 服务】"
echo ""