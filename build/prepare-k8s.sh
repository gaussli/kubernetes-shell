#!/bin/bash
set -e

# ------------------------- 引入依赖脚本 -------------------------
SCRIPT_DIR_NAME="$(dirname "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "${SCRIPT_DIR_NAME}/.." && pwd)"
source "${SCRIPT_DIR}/common/common.sh"
source "${SCRIPT_DIR}/config/config.sh"

log_task "开始【 Kubernetes 准备】"

# ------------------------- 关闭防火墙 -------------------------
systemctl stop firewalld
systemctl disable firewalld
iptables -F && iptables -X && iptables -t nat -F && iptables -t nat -X
log_success "防火墙已关闭及 iptables 规则已清空"

# ------------------------- 关闭 SELinux（包括内核参数） -------------------------
setenforce 0
sed -i 's/^SELINUX=enforcing$/SELINUX=disabled/' /etc/selinux/config
# Rocky 9 需要内核层禁用
grubby --update-kernel ALL --args selinux=0
log_success "SELinux 已禁用（含内核参数）"

# ------------------------- 关闭 swap -------------------------
swapoff -a
sed -i '/swap/s/^/#/' /etc/fstab
log_success "swap 已关闭"

# ------------------------- 加载内核模块 -------------------------
cat > /etc/modules-load.d/k8s.conf << EOF
overlay
br_netfilter
EOF
modprobe overlay
modprobe br_netfilter
log_success "内核模块已加载"

# ------------------------- 配置内核参数 -------------------------
cat > /etc/sysctl.d/k8s.conf << EOF
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
vm.swappiness                       = 0
fs.inotify.max_user_instances       = 8192
fs.inotify.max_user_watches         = 524288
EOF
sysctl --system
log_success "内核参数已生效"

# ------------------------- 安装基础软件包 -------------------------
dnf install -y wget curl git tar lsof conntrack-tools nfs-utils socat
log_success "基础工具安装完成"

# ------------------------- 调整系统资源限制 -------------------------
cat >> /etc/security/limits.conf << EOF
* soft nofile 655360
* hard nofile 655360
* soft nproc 655360
* hard nproc 655360
EOF
log_success "系统资源限制已调整"

log_task "完成【 Kubernetes 准备】"
log_error "【注意】请重启系统以使 SELinux 配置生效，重启命令：reboot"
echo ""