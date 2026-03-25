#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【部署 CoreDNS 插件】"

# --------------------- 下载 CoreDNS 清单 ---------------------
log_msg "【Step 1】下载 CoreDNS 清单"
COREDNS_MANIFEST_ABSOLUTE_FILE="${SCRIPT_DIR}/coredns.yaml"
MANIFEST_DOWNLOAD_URL="https://raw.githubusercontent.com/kubernetes/kubernetes/refs/tags/v${KUBE_VERSION}/cluster/addons/dns/coredns/coredns.yaml.base"
if [ ! -f "${COREDNS_MANIFEST_ABSOLUTE_FILE}" ]; then
    log_msg "下载 CoreDNS 清单到 ${SCRIPT_DIR}"
    wget -O "${COREDNS_MANIFEST_ABSOLUTE_FILE}" "${MANIFEST_DOWNLOAD_URL}"
fi
log_success "下载 CoreDNS 清单完成，路径：${COREDNS_MANIFEST_ABSOLUTE_FILE}"

# ------------------------- 备份 CoreDNS 清单 -------------------------
log_msg "【Step 2】备份 CoreDNS 清单"
if [ ! -f "${COREDNS_MANIFEST_ABSOLUTE_FILE}.bak" ]; then
    cp "${COREDNS_MANIFEST_ABSOLUTE_FILE}" "${COREDNS_MANIFEST_ABSOLUTE_FILE}.bak"
    log_success "备份 ${COREDNS_MANIFEST_ABSOLUTE_FILE} 完成"
else
    log_success "备份文件 ${COREDNS_MANIFEST_ABSOLUTE_FILE}.bak 已存在，跳过备份步骤"
fi

# ------------------------- 配置 CoreDNS 清单 -------------------------
log_msg "【Step 3】配置 CoreDNS 清单"
DNS_MEMORY_LIMIT="70Mi"
sed -i "s/__DNS__SERVER__/${DNS_SERVER}/g" "${COREDNS_MANIFEST_ABSOLUTE_FILE}"
sed -i "s/__DNS__DOMAIN__/${CLUSTER_DOMAIN}/g" "${COREDNS_MANIFEST_ABSOLUTE_FILE}"
sed -i "s/__DNS__MEMORY__LIMIT__/${DNS_MEMORY_LIMIT}/g" "${COREDNS_MANIFEST_ABSOLUTE_FILE}"
sed -i "s/__MACHINE_GENERATED_WARNING__/No Warning/g" "${COREDNS_MANIFEST_ABSOLUTE_FILE}"

# ------------------------- 安装 CoreDNS -------------------------
log_msg "【Step 4】安装 CoreDNS"
kubectl apply -f "${COREDNS_MANIFEST_ABSOLUTE_FILE}"

# ------------------------- 等待 CoreDNS Pod 启动 -------------------------
log_msg "等待 CoreDNS Pod 启动（可能需要几分钟）..."
sleep 10
kubectl wait --for=condition=ready pod -l k8s-app=kube-dns -n kube-system --timeout=120s 2>/dev/null || true

# ------------------------- 验证 CoreDNS -------------------------
log_msg "【Step 5】验证 CoreDNS"
kubectl run -it --rm test-dns --image=busybox:1.34 --restart=Never -- nslookup kubernetes.default.svc.${CLUSTER_DOMAIN}