#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

# ------------------------- 配置参数 -------------------------
APP_NAME="${KUBE_SCHEDULER_NAME}"                             # 服务名称
APP_DESCRIPTION="Kubernetes Scheduler v${KUBE_VERSION}"          # 服务描述
BIND_ADDRESS="${APISERVER_IP}"                                  # 绑定地址


log_task "开始【部署 ${APP_NAME} v${KUBE_VERSION} 服务】"

# ==================== 下载并安装 kube-scheduler 二进制文件 ====================
K8S_TAR="kubernetes-server-linux-amd64.tar.gz"
K8S_DIR="kubernetes/server/bin"
K8S_ABSOLUTE_TAR="${SCRIPT_DIR}/${K8S_TAR}"
K8S_ABSOLUTE_DIR="${SCRIPT_DIR}/${K8S_DIR}"
K8S_ABSOLUTE_BIN="${SCRIPT_DIR}/${K8S_DIR}/${APP_NAME}"
K8S_DOWNLOAD_URL="https://dl.k8s.io/v${KUBE_VERSION}/${K8S_TAR}"

if [ ! -f "${K8S_ABSOLUTE_BIN}" ]; then
    if [ ! -f "${K8S_ABSOLUTE_TAR}" ]; then
        log_msg "下载 Kubernetes ${KUBE_VERSION} 二进制文件压缩包 ${K8S_TAR} 到 ${SCRIPT_DIR}"
        wget -P ${SCRIPT_DIR} "${K8S_DOWNLOAD_URL}"
    fi

    log_msg "解压 Kubernetes ${KUBE_VERSION} 二进制文件"
    tar -C ${SCRIPT_DIR} -xzf ${K8S_ABSOLUTE_TAR}
fi

log_msg "安装 Kubernetes ${KUBE_VERSION} 二进制文件【${APP_NAME}】，并设置权限"
install -m 755 ${K8S_ABSOLUTE_BIN} /usr/local/bin/
log_success "安装 ${APP_NAME} 二进制文件完成"

# -------------------------- 生成 kube-scheduler kubeconfig -------------------------
mkdir -p ${KUBE_CONFIG_DIR}
kubectl config set-cluster cluster \
  --certificate-authority=${KUBE_PKI_DIR}/ca.crt \
  --embed-certs=true \
  --server=https://${APISERVER_IP}:${APISERVER_PORT} \
  --kubeconfig=${KUBE_CONFIG_DIR}/${APP_NAME}.conf

kubectl config set-credentials system:${APP_NAME} \
  --client-certificate=${KUBE_PKI_DIR}/${APP_NAME}.crt \
  --client-key=${KUBE_PKI_DIR}/${APP_NAME}.key \
  --embed-certs=true \
  --kubeconfig=${KUBE_CONFIG_DIR}/${APP_NAME}.conf

kubectl config set-context default \
  --cluster=cluster \
  --user=system:${APP_NAME} \
  --kubeconfig=${KUBE_CONFIG_DIR}/${APP_NAME}.conf

kubectl config use-context default --kubeconfig=${KUBE_CONFIG_DIR}/${APP_NAME}.conf
log_success "生成 ${APP_NAME} kubeconfig"

# ------------------------- 设置 kube-scheduler kubeconfig 文件权限 -------------------------
chmod 600 ${KUBE_CONFIG_DIR}/${APP_NAME}.conf
log_success "设置 ${APP_NAME} kubeconfig 文件权限"

# ------------------------- 创建 kube-scheduler 服务 -------------------------
cat > /etc/systemd/system/${APP_NAME}.service << EOF
[Unit]
Description=${APP_DESCRIPTION}
Documentation=https://github.com/kubernetes/kubernetes
After=kube-apiserver.service

[Service]
ExecStart=/usr/local/bin/${APP_NAME} --kubeconfig=${KUBE_CONFIG_DIR}/${APP_NAME}.conf \
  --authentication-kubeconfig=${KUBE_CONFIG_DIR}/${APP_NAME}.conf \
  --authorization-kubeconfig=${KUBE_CONFIG_DIR}/${APP_NAME}.conf \
  --bind-address=${BIND_ADDRESS} \
  --client-ca-file=${KUBE_PKI_DIR}/ca.crt \
  --leader-elect=true \
  --v=2

Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
log_success "创建 ${APP_NAME} systemd 服务文件，路径：/etc/systemd/system/${APP_NAME}.service"

# ------------------------- 启动 kube-scheduler 服务 -------------------------
systemctl daemon-reload
systemctl enable ${APP_NAME}
systemctl start ${APP_NAME}
log_success "启动 ${APP_NAME} 服务"

# ------------------------- 等待 kube-scheduler 服务启动 -------------------------
wait_systemd_active "${APP_NAME}"

log_task "完成【部署 ${APP_NAME} v${KUBE_VERSION} 服务】"
echo ""