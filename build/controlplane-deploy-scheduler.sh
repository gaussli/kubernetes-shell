#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 kube-scheduler v${KUBE_VERSION} 服务】"

# ------------------------- 下载并安装 kube-scheduler 可执行文件 -------------------------
log_msg "【Step 1】下载并安装 kube-scheduler 可执行文件"
K8S_BIN="/usr/local/bin/kube-scheduler"
K8S_TAR="kubernetes-server-linux-amd64.tar.gz"
K8S_DIR="kubernetes/server/bin"
K8S_ABSOLUTE_TAR="${SCRIPT_DIR}/${K8S_TAR}"
K8S_ABSOLUTE_DIR="${SCRIPT_DIR}/${K8S_DIR}"
K8S_ABSOLUTE_BIN="${SCRIPT_DIR}/${K8S_DIR}/kube-scheduler"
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

  log_msg "安装 Kubernetes ${KUBE_VERSION} 可执行文件【kube-scheduler】，并设置权限"
  install -m 755 ${K8S_ABSOLUTE_BIN} /usr/local/bin/
  log_success "安装 kube-scheduler 可执行文件完成，路径：${K8S_BIN}"
else
  log_success "kube-scheduler 已安装在 ${K8S_BIN}，跳过安装步骤"
fi

# ------------------------- 生成 kube-scheduler kubeconfig -------------------------
log_msg "【Step 2】生成 kube-scheduler kubeconfig"
KUBE_SCHEDULER_KUBECONFIG="${KUBE_CONFIG_DIR}/kube-scheduler.conf"
mkdir -p ${KUBE_CONFIG_DIR}
kubectl config set-cluster cluster \
  --certificate-authority=${KUBE_PKI_DIR}/ca.crt \
  --embed-certs=true \
  --server=https://${APISERVER_IP}:${APISERVER_PORT} \
  --kubeconfig=${KUBE_SCHEDULER_KUBECONFIG}

kubectl config set-credentials system:kube-scheduler \
  --client-certificate=${KUBE_PKI_DIR}/kube-scheduler.crt \
  --client-key=${KUBE_PKI_DIR}/kube-scheduler.key \
  --embed-certs=true \
  --kubeconfig=${KUBE_SCHEDULER_KUBECONFIG}

kubectl config set-context default \
  --cluster=cluster \
  --user=system:kube-scheduler \
  --kubeconfig=${KUBE_SCHEDULER_KUBECONFIG}

kubectl config use-context default --kubeconfig=${KUBE_SCHEDULER_KUBECONFIG}
log_success "生成 kube-scheduler kubeconfig"

# ------------------------- 设置 kube-scheduler kubeconfig 文件权限 -------------------------
log_msg "【Step 3】设置 kube-scheduler kubeconfig 文件权限"
chmod 600 ${KUBE_SCHEDULER_KUBECONFIG}
log_success "设置 kube-scheduler kubeconfig 文件权限"

# ------------------------- 创建 kube-scheduler systemd 服务 -------------------------
log_msg "【Step 4】创建 kube-scheduler systemd 服务"
cat > /etc/systemd/system/kube-scheduler.service << EOF
[Unit]
Description=Kubernetes Scheduler v${KUBE_VERSION}
Documentation=https://github.com/kubernetes/kubernetes
After=kube-apiserver.service

[Service]
ExecStart=/usr/local/bin/kube-scheduler --kubeconfig=${KUBE_SCHEDULER_KUBECONFIG} \
  --authentication-kubeconfig=${KUBE_SCHEDULER_KUBECONFIG} \
  --authorization-kubeconfig=${KUBE_SCHEDULER_KUBECONFIG} \
  --bind-address=${SCHEDULER_IP} \
  --client-ca-file=${KUBE_PKI_DIR}/ca.crt \
  --leader-elect=true \
  --v=2

Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
log_success "创建 kube-scheduler systemd 服务文件，路径：/etc/systemd/system/kube-scheduler.service"

# ------------------------- 启动 kube-scheduler systemd 服务 -------------------------
log_msg "【Step 5】启动 kube-scheduler systemd 服务"
systemctl daemon-reload
systemctl enable kube-scheduler
systemctl start kube-scheduler
log_success "启动 kube-scheduler 服务"

# ------------------------- 等待 kube-scheduler systemd 服务启动 -------------------------
log_msg "【Step 6】等待 kube-scheduler systemd 服务启动"
wait_systemd_active "kube-scheduler"

log_task "完成【部署 kube-scheduler v${KUBE_VERSION} 服务】"
echo ""