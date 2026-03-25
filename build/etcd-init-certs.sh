#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【生成 etcd 证书】"

# ------------------------- 创建目录 -------------------------
mkdir -p ${ETCD_PKI_DIR}
log_success "创建目录 ${ETCD_PKI_DIR}"

# ------------------------- 生成 etcd 根 CA 证书 -------------------------
# 根 CA 证书私钥
openssl genrsa -out ${ETCD_PKI_DIR}/ca.key 2048
# 根 CA 证书签发
openssl req -x509 -new -nodes -key ${ETCD_PKI_DIR}/ca.key \
    -subj "/C=CN/ST=Guangdong/L=Guangzhou/O=bee-etcd/CN=etcd Root CA" \
    -days ${DAYS} -out ${ETCD_PKI_DIR}/ca.crt
log_success "生成 etcd 根 CA 证书"

# ------------------------- 生成 etcd 服务端证书 -------------------------
# 服务端证书私钥
openssl genrsa -out ${ETCD_PKI_DIR}/server.key 2048
# 服务端证书请求
openssl req -new -key ${ETCD_PKI_DIR}/server.key \
    -subj "/CN=etcd-server" \
    -out ${ETCD_PKI_DIR}/server.csr
# 构建服务端证书扩展配置（临时文件）
ETCD_SAN="IP:${ETCD_IP}"
cat > ${ETCD_PKI_DIR}/server_ext.conf << EOF
subjectAltName = ${ETCD_SAN}
EOF
# 服务端证书签发
openssl x509 -req -in ${ETCD_PKI_DIR}/server.csr \
    -CA ${ETCD_PKI_DIR}/ca.crt -CAkey ${ETCD_PKI_DIR}/ca.key -CAcreateserial \
    -out ${ETCD_PKI_DIR}/server.crt -days ${DAYS} -sha256 \
    -extfile ${ETCD_PKI_DIR}/server_ext.conf
log_success "生成 etcd 服务端证书"

# ------------------------- 生成 etcd 客户端证书 -------------------------
# 客户端证书私钥
openssl genrsa -out ${ETCD_PKI_DIR}/client.key 2048
# 客户端证书请求
openssl req -new -key ${ETCD_PKI_DIR}/client.key \
    -subj "/CN=etcd-client" \
    -out ${ETCD_PKI_DIR}/client.csr
# 客户端证书签发
openssl x509 -req -in ${ETCD_PKI_DIR}/client.csr \
    -CA ${ETCD_PKI_DIR}/ca.crt -CAkey ${ETCD_PKI_DIR}/ca.key -CAcreateserial \
    -out ${ETCD_PKI_DIR}/client.crt -days ${DAYS} -sha256
log_success "生成 etcd 客户端证书"

# ------------------------- 生成 etcd 对等证书 -------------------------
# 对等证书私钥
openssl genrsa -out ${ETCD_PKI_DIR}/peer.key 2048
# 对等证书请求
openssl req -new -key ${ETCD_PKI_DIR}/peer.key \
    -subj "/CN=etcd-peer" \
    -out ${ETCD_PKI_DIR}/peer.csr
# 构建对等证书扩展配置（临时文件）
cat > ${ETCD_PKI_DIR}/peer_ext.conf << EOF
subjectAltName = ${ETCD_SAN}
EOF
# 对等证书签发
openssl x509 -req -in ${ETCD_PKI_DIR}/peer.csr \
    -CA ${ETCD_PKI_DIR}/ca.crt -CAkey ${ETCD_PKI_DIR}/ca.key -CAcreateserial \
    -out ${ETCD_PKI_DIR}/peer.crt -days ${DAYS} -sha256 \
    -extfile ${ETCD_PKI_DIR}/peer_ext.conf
log_success "生成 etcd 对等证书"

# ------------------------- 清理临时文件 -------------------------
rm -f ${ETCD_PKI_DIR}/*.csr ${ETCD_PKI_DIR}/*.conf
log_success "清理临时文件"

# ------------------------- 设置证书文件权限 -------------------------
chmod 600 ${ETCD_PKI_DIR}/*.key
chmod 644 ${ETCD_PKI_DIR}/*.crt
log_success "设置证书文件权限"

log_task "完成【生成 etcd 证书】"
echo ""