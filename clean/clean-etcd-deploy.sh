#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"

# ------------------------- 配置参数 -------------------------
ETCD_VERSION="3.5.14"           # etcd 版本
ETCD_DATA_DIR="/var/lib/etcd"   # 数据目录

log_task "开始【清理 etcd v${ETCD_VERSION} 服务】"

# ------------------------- 停止 etcd 服务 -------------------------
log_msg "停止 etcd 服务"
systemctl stop etcd || true
systemctl disable etcd || true
log_success "etcd 服务已停止并禁用"

# ------------------------- 删除 etcd systemd 服务文件 -------------------------
log_msg "删除 etcd systemd 服务文件"
rm -f /etc/systemd/system/etcd.service
systemctl daemon-reload
log_success "etcd systemd 服务文件已删除"

# ------------------------- 删除 etcd 数据目录 -------------------------
log_msg "删除 etcd 数据目录 ${ETCD_DATA_DIR}"
rm -rf ${ETCD_DATA_DIR}
log_success "etcd 数据目录已删除"

# ------------------------- 删除 etcd 二进制文件 -------------------------
log_msg "删除 etcd 二进制文件"
rm -f /usr/local/bin/etcd
rm -f /usr/local/bin/etcdctl
rm -f /usr/local/bin/etcdutl
log_success "etcd 二进制文件已删除"

# ------------------------- 删除 etcd 用户 -------------------------
log_msg "删除 etcd 用户"
userdel -r etcd 2>/dev/null || true
log_success "etcd 用户已删除"

log_task "完成【清理 etcd v${ETCD_VERSION} 服务】"
echo ""
