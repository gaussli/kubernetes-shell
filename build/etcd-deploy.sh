#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 etcd v${ETCD_VERSION} 服务】"

# ------------------------- 创建 etcd 用户 -------------------------
useradd -r -s /sbin/nologin -M etcd 2>/dev/null || true
log_success "创建 etcd 用户"

# ------------------------- 创建 etcd 数据目录并设置权限 -------------------------
mkdir -p ${ETCD_DATA_DIR}
chown -R etcd:etcd ${ETCD_DATA_DIR}
chown -R etcd:etcd ${ETCD_PKI_DIR}
log_success "创建 etcd 数据目录并设置权限"

# ------------------------- 下载并安装 etcd 二进制文件 -------------------------
ETCD_TAR="etcd-v${ETCD_VERSION}-linux-amd64.tar.gz"
ETCD_DIR="etcd-v${ETCD_VERSION}-linux-amd64"
ETCD_ABSOLUTE_TAR="${SCRIPT_DIR}/${ETCD_TAR}"
ETCD_ABSOLUTE_DIR="${SCRIPT_DIR}/${ETCD_DIR}"
ETCD_DOWNLOAD_URL="https://github.com/etcd-io/etcd/releases/download/v${ETCD_VERSION}/${ETCD_TAR}"

if [ ! -f "${ETCD_ABSOLUTE_TAR}" ]; then
    log_msg "下载 etcd 二进制文件压缩包 ${ETCD_TAR} 到 ${SCRIPT_DIR}"
    wget -P ${SCRIPT_DIR} "${ETCD_DOWNLOAD_URL}"
fi

log_msg "解压 etcd 二进制文件"
tar -C ${SCRIPT_DIR} -xzf ${ETCD_ABSOLUTE_TAR}

log_msg "安装 etcd 二进制文件并设置权限"
install -m 755 ${ETCD_ABSOLUTE_DIR}/etcd ${ETCD_ABSOLUTE_DIR}/etcdctl ${ETCD_ABSOLUTE_DIR}/etcdutl /usr/local/bin/

log_msg "删除 etcd 二进制文件解压包"
rm -rf ${ETCD_ABSOLUTE_DIR}
log_success "安装 etcd 二进制文件完成"

# ------------------------- 创建 etcd 服务文件 -------------------------
cat > ${ETCD_SERVICE_FILE} << EOF
[Unit]
Description=etcd key-value store v${ETCD_VERSION}
Documentation=https://github.com/etcd-io/etcd
After=network.target network-online.target
Wants=network-online.target

[Service]
Type=notify
User=etcd
Group=etcd
ExecStart=/usr/local/bin/etcd --name=${ETCD_NAME} \
  --data-dir=${ETCD_DATA_DIR} \
  --listen-client-urls=https://${ETCD_IP}:${ETCD_PORT} \
  --advertise-client-urls=https://${ETCD_IP}:${ETCD_PORT} \
  --listen-peer-urls=https://${ETCD_IP}:${ETCD_PEER_PORT} \
  --initial-advertise-peer-urls=https://${ETCD_IP}:${ETCD_PEER_PORT} \
  --initial-cluster=${ETCD_NAME}=https://${ETCD_IP}:${ETCD_PEER_PORT} \
  --initial-cluster-token=etcd-cluster \
  --initial-cluster-state=new \
  --client-cert-auth=true \
  --trusted-ca-file=${ETCD_PKI_DIR}/ca.crt \
  --cert-file=${ETCD_PKI_DIR}/server.crt \
  --key-file=${ETCD_PKI_DIR}/server.key \
  --peer-client-cert-auth=true \
  --peer-trusted-ca-file=${ETCD_PKI_DIR}/ca.crt \
  --peer-cert-file=${ETCD_PKI_DIR}/peer.crt \
  --peer-key-file=${ETCD_PKI_DIR}/peer.key \
  --log-level=info \
  --logger=zap

Restart=always
RestartSec=5
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
EOF
log_success "创建 etcd 服务文件，路径：/etc/systemd/system/etcd.service"

# ------------------------- 启动 etcd 服务 -------------------------
systemctl daemon-reload
systemctl enable etcd
systemctl start etcd
log_success "启动 etcd 服务"

# ------------------------- 等待 etcd 服务启动 -------------------------
wait_systemd_active etcd

# ------------------------- 验证 etcd 健康状态 -------------------------
log_msg "验证 etcd 健康状态"
ETCDCTL_API=3 etcdctl \
    --cacert=${ETCD_PKI_DIR}/ca.crt \
    --cert=${ETCD_PKI_DIR}/client.crt \
    --key=${ETCD_PKI_DIR}/client.key \
    --endpoints=https://${ETCD_IP}:${ETCD_PORT} \
    endpoint health

log_task "完成【部署 etcd v${ETCD_VERSION} 服务】"
echo ""
