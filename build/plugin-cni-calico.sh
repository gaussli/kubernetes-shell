#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 CNI 网络插件 Calico】"

# -------------------------- 下载 Calico 清单 -------------------------
log_msg "【Step 1】下载 Calico v${CALICO_VERSION} 清单"
CALICO_MANIFEST_ABSOLUTE_FILE="${SCRIPT_DIR}/calico.yaml"
MANIFEST_DOWNLOAD_URL="https://raw.githubusercontent.com/projectcalico/calico/v${CALICO_VERSION}/manifests/calico.yaml"
if [ ! -f "${CALICO_MANIFEST_ABSOLUTE_FILE}" ]; then
    log_msg "下载 Calico v${CALICO_VERSION} 清单到 ${SCRIPT_DIR}"
    wget -P ${SCRIPT_DIR} ${MANIFEST_DOWNLOAD_URL}
fi
log_success "下载 Calico v${CALICO_VERSION} 清单完成，路径：${CALICO_MANIFEST_ABSOLUTE_FILE}"

# ------------------------- 备份 Calico 清单 -------------------------
log_msg "【Step 2】备份 Calico v${CALICO_VERSION} 清单"
if [ ! -f "${CALICO_MANIFEST_ABSOLUTE_FILE}.bak" ]; then
	cp "${CALICO_MANIFEST_ABSOLUTE_FILE}" "${CALICO_MANIFEST_ABSOLUTE_FILE}.bak"
	log_success "备份 ${CALICO_MANIFEST_ABSOLUTE_FILE} 完成"
else
  log_success "备份文件 ${CALICO_MANIFEST_ABSOLUTE_FILE}.bak 已存在，跳过备份步骤"
fi

# ------------------------- 配置 BGP 模式（禁用 VXLAN 和 IPIP）-------------------------
log_msg "【Step 3】配置 Calico BGP 模式（无封装）"
# 确保 IPIP 和 VXLAN 环境变量显式设置为 Never
sed -i "s|# - name: CALICO_IPV4POOL_IPIP|- name: CALICO_IPV4POOL_IPIP|g" "${CALICO_MANIFEST_ABSOLUTE_FILE}"
sed -i "s|#   value: \"Always\"|  value: \"Never\"|g" "${CALICO_MANIFEST_ABSOLUTE_FILE}"
sed -i "s|# - name: CALICO_IPV4POOL_VXLAN|- name: CALICO_IPV4POOL_VXLAN|g" "${CALICO_MANIFEST_ABSOLUTE_FILE}"
sed -i "s|#   value: \"Never\"|  value: \"Never\"|g" "${CALICO_MANIFEST_ABSOLUTE_FILE}"
log_success "配置 BGP 模式（无封装）完成"

# ------------------------- 配置 POD_CIDR -------------------------
log_msg "【Step 4】配置 Calico POD_CIDR 为 ${POD_CIDR}"
sed -i "s|# - name: CALICO_IPV4POOL_CIDR|- name: CALICO_IPV4POOL_CIDR|g" "${CALICO_MANIFEST_ABSOLUTE_FILE}"
sed -i "s|#   value: \"192.168.0.0/16\"|  value: \"${POD_CIDR}\"|g" "${CALICO_MANIFEST_ABSOLUTE_FILE}"
log_success "配置 POD_CIDR 为 ${POD_CIDR} 完成"

# ------------------------- 安装 Calico -------------------------
log_msg "【Step 5】安装 Calico"
kubectl apply -f "${CALICO_MANIFEST_ABSOLUTE_FILE}"

# ------------------------- 等待 Calico Pod 启动 -------------------------
log_msg "等待 Calico Pod 启动（可能需要几分钟）..."
sleep 10
kubectl wait --for=condition=ready pod -l k8s-app=calico-node -n kube-system --timeout=300s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l k8s-app=calico-kube-controllers -n kube-system --timeout=300s 2>/dev/null || true

# ------------------------- 验证 Calico 状态 -------------------------
log_msg "【Step 6】验证 Calico 状态"
log_msg "Pod 状态："
kubectl get pods -n kube-system -l k8s-app=calico-node -o wide
kubectl get pods -n kube-system -l k8s-app=calico-kube-controllers -o wide

log_msg "节点状态："
kubectl get nodes -o wide

log_task "完成【部署 CNI 网络插件 Calico】"
