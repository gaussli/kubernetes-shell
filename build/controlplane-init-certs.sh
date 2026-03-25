#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【生成 Kubernetes Control Plane 证书】"

# ------------------------- 创建目录 -------------------------
log_msg "【Step 1】创建 PKI 目录"
mkdir -p ${KUBE_PKI_DIR}
log_success "创建 PKI 目录，路径：${KUBE_PKI_DIR}"

# ------------------------- 生成 Kubernetes CA 根证书 -------------------------
log_msg "【Step 2】生成 Kubernetes CA 根证书"
# 根 CA 证书私钥
openssl genrsa -out ${KUBE_PKI_DIR}/ca.key 2048
# 根 CA 证书签发
openssl req -x509 -new -nodes -key ${KUBE_PKI_DIR}/ca.key \
    -subj "/C=CN/ST=Guangdong/L=Guangzhou/O=Bee-Kubernetes/CN=Kubernetes Root CA" \
    -days ${DAYS} -out ${KUBE_PKI_DIR}/ca.crt
log_success "生成 Kubernetes CA 根证书"

# ------------------------- 生成 API Server 服务端证书 -------------------------
log_msg "【Step 3】生成 API Server 服务端证书"
# API Server 证书私钥
openssl genrsa -out ${KUBE_PKI_DIR}/apiserver.key 2048
# API Server 证书请求
openssl req -new -key ${KUBE_PKI_DIR}/apiserver.key \
    -subj "/CN=kube-apiserver/O=Kubernetes" \
    -out ${KUBE_PKI_DIR}/apiserver.csr
# 构建 API Server 证书扩展配置（临时文件）
SAN_LIST="DNS:kubernetes,DNS:kubernetes.default,DNS:kubernetes.default.svc,DNS:kubernetes.default.svc.${CLUSTER_DOMAIN},IP:${APISERVER_IP},IP:${SERVICE_IP}"
cat > ${KUBE_PKI_DIR}/apiserver_ext.conf << EOF
subjectAltName = ${SAN_LIST}
EOF
# API Server 证书签发
openssl x509 -req -in ${KUBE_PKI_DIR}/apiserver.csr \
    -CA ${KUBE_PKI_DIR}/ca.crt -CAkey ${KUBE_PKI_DIR}/ca.key -CAcreateserial \
    -out ${KUBE_PKI_DIR}/apiserver.crt -days ${DAYS} -sha256 \
    -extfile ${KUBE_PKI_DIR}/apiserver_ext.conf
log_success "生成 API Server 服务端证书"

# ------------------------- 生成 API Server 访问 Kubelet 的客户端证书 -------------------------
log_msg "【Step 4】生成 API Server 访问 Kubelet 的客户端证书"
# API Server -> Kubelet 客户端证书私钥
openssl genrsa -out ${KUBE_PKI_DIR}/apiserver-kubelet-client.key 2048
# API Server -> Kubelet 客户端证书请求
openssl req -new -key ${KUBE_PKI_DIR}/apiserver-kubelet-client.key \
    -subj "/CN=kube-apiserver-kubelet-client/O=system:masters" \
    -out ${KUBE_PKI_DIR}/apiserver-kubelet-client.csr
# API Server -> Kubelet 客户端证书签发
openssl x509 -req -in ${KUBE_PKI_DIR}/apiserver-kubelet-client.csr \
    -CA ${KUBE_PKI_DIR}/ca.crt -CAkey ${KUBE_PKI_DIR}/ca.key -CAcreateserial \
    -out ${KUBE_PKI_DIR}/apiserver-kubelet-client.crt -days ${DAYS} -sha256
log_success "生成 API Server 访问 Kubelet 的客户端证书"

# ------------------------- 生成 kube-controller-manager 客户端证书 -------------------------
log_msg "【Step 5】生成 kube-controller-manager 客户端证书"
# kube-controller-manager 客户端证书私钥
openssl genrsa -out ${KUBE_PKI_DIR}/kube-controller-manager.key 2048
# kube-controller-manager 客户端证书请求
openssl req -new -key ${KUBE_PKI_DIR}/kube-controller-manager.key \
    -subj "/CN=system:kube-controller-manager" \
    -out ${KUBE_PKI_DIR}/kube-controller-manager.csr
# kube-controller-manager 客户端证书签发
openssl x509 -req -in ${KUBE_PKI_DIR}/kube-controller-manager.csr \
    -CA ${KUBE_PKI_DIR}/ca.crt -CAkey ${KUBE_PKI_DIR}/ca.key -CAcreateserial \
    -out ${KUBE_PKI_DIR}/kube-controller-manager.crt -days ${DAYS} -sha256
log_success "生成 kube-controller-manager 客户端证书"

# ------------------------- 生成 kube-scheduler 客户端证书 -------------------------
log_msg "【Step 6】生成 kube-scheduler 客户端证书"
# kube-scheduler 客户端证书私钥
openssl genrsa -out ${KUBE_PKI_DIR}/kube-scheduler.key 2048
# kube-scheduler 客户端证书请求
openssl req -new -key ${KUBE_PKI_DIR}/kube-scheduler.key \
    -subj "/CN=system:kube-scheduler" \
    -out ${KUBE_PKI_DIR}/kube-scheduler.csr
# kube-scheduler 客户端证书签发
openssl x509 -req -in ${KUBE_PKI_DIR}/kube-scheduler.csr \
    -CA ${KUBE_PKI_DIR}/ca.crt -CAkey ${KUBE_PKI_DIR}/ca.key -CAcreateserial \
    -out ${KUBE_PKI_DIR}/kube-scheduler.crt -days ${DAYS} -sha256
log_success "生成 kube-scheduler 客户端证书"

# ------------------------- 生成 admin 管理用户证书 -------------------------
log_msg "【Step 7】生成 admin 管理用户证书"
# admin 管理用户证书私钥
openssl genrsa -out ${KUBE_PKI_DIR}/admin.key 2048
# admin 管理用户证书请求
openssl req -new -key ${KUBE_PKI_DIR}/admin.key \
    -subj "/CN=admin/O=system:masters" \
    -out ${KUBE_PKI_DIR}/admin.csr
# admin 管理用户证书签发
openssl x509 -req -in ${KUBE_PKI_DIR}/admin.csr \
    -CA ${KUBE_PKI_DIR}/ca.crt -CAkey ${KUBE_PKI_DIR}/ca.key -CAcreateserial \
    -out ${KUBE_PKI_DIR}/admin.crt -days ${DAYS} -sha256
log_success "生成 admin 管理用户证书"

# ------------------------- 生成 Service Account 密钥对 -------------------------
log_msg "【Step 8】生成 Service Account 密钥对"
# Service Account 密钥对私钥
openssl genrsa -out ${KUBE_PKI_DIR}/sa.key 2048
# Service Account 密钥对公钥
openssl rsa -in ${KUBE_PKI_DIR}/sa.key -pubout -out ${KUBE_PKI_DIR}/sa.pub
log_success "生成 Service Account 密钥对"

# ------------------------- 生成 Front Proxy CA -------------------------
log_msg "【Step 9】生成 Front Proxy CA 根证书"
# Front Proxy 根 CA 证书私钥
openssl genrsa -out ${KUBE_PKI_DIR}/front-proxy-ca.key 2048
# Front Proxy 根 CA 证书签发
openssl req -x509 -new -nodes -key ${KUBE_PKI_DIR}/front-proxy-ca.key \
    -subj "/C=CN/ST=Guangdong/L=Guangzhou/O=Bee-Kubernetes/CN=Front Proxy CA" \
    -days ${DAYS} -out ${KUBE_PKI_DIR}/front-proxy-ca.crt
log_success "生成 Front Proxy CA 根证书"

# ------------------------- 生成 Front Proxy 客户端证书 -------------------------
log_msg "【Step 10】生成 Front Proxy 客户端证书"
# Front Proxy Client 证书私钥
openssl genrsa -out ${KUBE_PKI_DIR}/front-proxy-client.key 2048
# Front Proxy Client 证书请求
openssl req -new -key ${KUBE_PKI_DIR}/front-proxy-client.key \
    -subj "/CN=front-proxy-client" \
    -out ${KUBE_PKI_DIR}/front-proxy-client.csr
# Front Proxy Client 证书签发
openssl x509 -req -in ${KUBE_PKI_DIR}/front-proxy-client.csr \
    -CA ${KUBE_PKI_DIR}/front-proxy-ca.crt -CAkey ${KUBE_PKI_DIR}/front-proxy-ca.key -CAcreateserial \
    -out ${KUBE_PKI_DIR}/front-proxy-client.crt -days ${DAYS} -sha256
log_success "生成 Front Proxy 客户端证书"

# ------------------------- 清理临时文件 -------------------------
log_msg "【Step 11】清理临时文件"
rm -f ${KUBE_PKI_DIR}/*.csr ${KUBE_PKI_DIR}/apiserver_ext.conf
log_success "清理临时文件"

# ------------------------- 设置证书文件权限 -------------------------
log_msg "【Step 12】设置证书文件权限"
chmod 600 ${KUBE_PKI_DIR}/*.key
chmod 644 ${KUBE_PKI_DIR}/*.crt ${KUBE_PKI_DIR}/*.pub
log_success "设置证书文件权限"

log_task "完成【生成 Kubernetes Control Plane 证书】"
echo ""