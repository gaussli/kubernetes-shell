#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 kubelet v${KUBE_VERSION} 服务】"

# ------------------------- 下载并安装 kubelet 可执行文件 -------------------------
log_msg "【Step 1】下载并安装 kubelet 可执行文件"
K8S_BIN="/usr/local/bin/kubelet"
K8S_TAR="kubernetes-node-linux-amd64.tar.gz"
K8S_DIR="kubernetes/node/bin"
K8S_ABSOLUTE_TAR="${SCRIPT_DIR}/${K8S_TAR}"
K8S_ABSOLUTE_DIR="${SCRIPT_DIR}/${K8S_DIR}"
K8S_ABSOLUTE_BIN="${SCRIPT_DIR}/${K8S_DIR}/kubelet"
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
  
  log_msg "安装 Kubernetes ${KUBE_VERSION} 可执行文件【kubelet】，并设置权限"
  install -m 755 ${K8S_ABSOLUTE_BIN} /usr/local/bin/
  log_success "安装 kubelet 可执行文件完成，路径：${K8S_BIN}"
else
  log_success "kubelet 已安装在 ${K8S_BIN}，跳过安装步骤"
fi

# ------------------------- 生成 kubelet 静态服务端证书 -------------------------
log_msg "【Step 2】生成 kubelet 静态服务端证书"
SERVER_CERT="${KUBE_PKI_DIR}/kubelet-server.crt"
SERVER_KEY="${KUBE_PKI_DIR}/kubelet-server.key"
SERVER_CSR="${KUBE_PKI_DIR}/kubelet-server.csr"
SERVER_EXT="${KUBE_PKI_DIR}/kubelet_server_ext.conf"

if [ ! -f "${SERVER_CERT}" ] || [ ! -f "${SERVER_KEY}" ]; then
    # 服务端证书私钥
    openssl genrsa -out ${SERVER_KEY} 2048
    # 服务端证书请求
    openssl req -new -key ${SERVER_KEY} \
        -subj "/CN=system:node:${NODE_IP}/O=system:nodes" \
        -out ${SERVER_CSR}
    # 构建 kubelet 服务端证书扩展配置（临时文件）
    KUBELET_SAN="DNS:localhost,IP:127.0.0.1,IP:${NODE_IP}"
    cat > ${SERVER_EXT} << EOF
subjectAltName = ${KUBELET_SAN}
EOF
    # 服务端证书签发
    openssl x509 -req -in ${SERVER_CSR} \
        -CA ${KUBE_PKI_DIR}/ca.crt -CAkey ${KUBE_PKI_DIR}/ca.key -CAcreateserial \
        -out ${SERVER_CERT} -days ${DAYS} -sha256 \
        -extfile ${SERVER_EXT}
    # 删除临时请求文件
    rm -f ${SERVER_CSR} ${SERVER_EXT}
    log_success "生成 kubelet 服务端证书完成，路径：${SERVER_CERT} & ${SERVER_KEY}"
else
    log_success "kubelet 服务端证书已存在【${SERVER_CERT} & ${SERVER_KEY}】，跳过生成步骤"
fi

# ------------------------- 生成 kubelet 静态客户端证书 -------------------------
log_msg "【Step 3】生成 kubelet 静态客户端证书"
CLIENT_CERT="${KUBE_PKI_DIR}/kubelet-client.crt"
CLIENT_KEY="${KUBE_PKI_DIR}/kubelet-client.key"
CLIENT_CSR="${KUBE_PKI_DIR}/kubelet-client.csr"

if [ ! -f "${CLIENT_CERT}" ] || [ ! -f "${CLIENT_KEY}" ]; then
    # 客户端证书私钥
    openssl genrsa -out ${CLIENT_KEY} 2048
    # 客户端证书请求
    openssl req -new -key ${CLIENT_KEY} \
        -subj "/CN=system:node:${NODE_IP}/O=system:nodes" \
        -out ${CLIENT_CSR}
    # 客户端证书签发
    openssl x509 -req -in ${CLIENT_CSR} \
        -CA ${KUBE_PKI_DIR}/ca.crt -CAkey ${KUBE_PKI_DIR}/ca.key -CAcreateserial \
        -out ${CLIENT_CERT} -days ${DAYS} -sha256
    # 删除临时请求文件
    rm -f ${CLIENT_CSR}
    log_success "生成 kubelet 客户端证书完成，路径：${CLIENT_CERT} & ${CLIENT_KEY}"
else
    log_success "kubelet 客户端证书已存在【${CLIENT_CERT} & ${CLIENT_KEY}】，跳过生成步骤"
fi

# ------------------------- 生成 kubelet kubeconfig -------------------------
log_msg "【Step 4】生成 kubelet kubeconfig"
KUBELET_KUBECONFIG="${KUBE_CONFIG_DIR}/kubelet.conf"
mkdir -p ${KUBE_CONFIG_DIR}
kubectl config set-cluster cluster \
    --certificate-authority=${KUBE_PKI_DIR}/ca.crt \
    --embed-certs=true \
    --server=https://${APISERVER_IP}:${APISERVER_PORT} \
    --kubeconfig=${KUBELET_KUBECONFIG}

kubectl config set-credentials system:node:${NODE_IP} \
    --client-certificate=${CLIENT_CERT} \
    --client-key=${CLIENT_KEY} \
    --embed-certs=true \
    --kubeconfig=${KUBELET_KUBECONFIG}

kubectl config set-context default \
    --cluster=cluster \
    --user=system:node:${NODE_IP} \
    --kubeconfig=${KUBELET_KUBECONFIG}

kubectl config use-context default --kubeconfig=${KUBELET_KUBECONFIG}
log_success "生成 kubelet kubeconfig"

# ------------------------- 设置 kubelet kubeconfig 文件权限 -------------------------
log_msg "【Step 5】设置 kubelet kubeconfig 文件权限"
chmod 600 ${KUBELET_KUBECONFIG}
log_success "设置 kubelet kubeconfig 文件权限"

# ------------------------- 创建 KubeletConfiguration 配置文件 -------------------------
log_msg "【Step 6】创建 KubeletConfiguration 配置文件"
mkdir -p /var/lib/kubelet
cat > /var/lib/kubelet/config.yaml << EOF
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
authentication:
  anonymous:
    enabled: false
  webhook:
    enabled: true
  x509:
    clientCAFile: ${KUBE_PKI_DIR}/ca.crt
authorization:
  mode: Webhook
cgroupDriver: systemd
clusterDNS:
  - 10.96.0.10
clusterDomain: ${CLUSTER_DOMAIN}
containerRuntimeEndpoint: unix:///run/containerd/containerd.sock
nodeStatusUpdateFrequency: 10s
evictionHard:
  memory.available: "20Mi"
  nodefs.available: "5%"
  imagefs.available: "5%"
serverTLSBootstrap: false          # 服务端证书使用静态，不启用自动申请
rotateCertificates: false          # 客户端证书使用静态，不启用自动轮换
EOF
log_success "创建 KubeletConfiguration 配置文件完成，路径：/var/lib/kubelet/config.yaml"

# ==================== 创建 kubelet systemd 服务 ====================
log_msg "【Step 7】创建 kubelet systemd 服务"
cat > /etc/systemd/system/kubelet.service << EOF
[Unit]
Description=Kubernetes Kubelet v${KUBE_VERSION}
Documentation=https://github.com/kubernetes/kubernetes
After=containerd.service
Requires=containerd.service

[Service]
ExecStart=/usr/local/bin/kubelet \
  --config=/var/lib/kubelet/config.yaml \
  --kubeconfig=${KUBELET_KUBECONFIG} \
  --hostname-override=${NODE_IP} \
  --node-ip=${NODE_IP} \
  --tls-cert-file=${SERVER_CERT} \
  --tls-private-key-file=${SERVER_KEY} \
  --v=2

Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
log_success "创建 kubelet systemd 服务完成，路径：/etc/systemd/system/kubelet.service"

# ------------------------- 启动 kubelet systemd 服务 -------------------------
log_msg "【Step 8】启动 kubelet systemd 服务"
systemctl daemon-reload
systemctl enable kubelet
systemctl start kubelet
log_success "启动 kubelet 服务"

# ------------------------- 等待 kubelet systemd 服务启动 -------------------------
log_msg "【Step 9】等待 kubelet systemd 服务启动"
wait_systemd_active "kubelet"

log_task "完成【部署 kubelet v${KUBE_VERSION} 服务】"
echo ""