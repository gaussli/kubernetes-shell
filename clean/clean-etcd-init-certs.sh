#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【清理 etcd 证书】"

# ------------------------- 删除 etcd 证书 -------------------------
if [ -d "${ETCD_PKI_DIR}" ]; then
    log_msg "删除 etcd 证书，路径：${ETCD_PKI_DIR}"
    
    # 删除证书文件
    rm -f ${ETCD_PKI_DIR}/ca.key
    rm -f ${ETCD_PKI_DIR}/ca.crt
    rm -f ${ETCD_PKI_DIR}/ca.srl
    
    rm -f ${ETCD_PKI_DIR}/server.key
    rm -f ${ETCD_PKI_DIR}/server.crt
    rm -f ${ETCD_PKI_DIR}/server.csr
    rm -f ${ETCD_PKI_DIR}/server_ext.conf
    
    rm -f ${ETCD_PKI_DIR}/client.key
    rm -f ${ETCD_PKI_DIR}/client.crt
    rm -f ${ETCD_PKI_DIR}/client.csr
    
    rm -f ${ETCD_PKI_DIR}/peer.key
    rm -f ${ETCD_PKI_DIR}/peer.crt
    rm -f ${ETCD_PKI_DIR}/peer.csr
    rm -f ${ETCD_PKI_DIR}/peer_ext.conf
    
    # 删除临时文件
    rm -f ${ETCD_PKI_DIR}/*.csr
    rm -f ${ETCD_PKI_DIR}/*.conf
    rm -f ${ETCD_PKI_DIR}/*.srl
    
    # 如果目录为空，删除该目录
    rmdir ${ETCD_PKI_DIR} 2>/dev/null || true
    
    log_success "etcd 证书清理完成"
else
    log_msg "${ETCD_PKI_DIR} 不存在，跳过"
fi

log_task "完成【清理 etcd 证书】"
echo ""
