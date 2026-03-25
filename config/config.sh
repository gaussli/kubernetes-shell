#!/bin/bash
# 通用配置参数（所有脚本共享）

# 证书有效期（10 年）
DAYS="3650"

# etcd 相关
ETCD_VERSION="3.5.14"
ETCD_NAME="etcd-0"
ETCD_IP="192.168.1.250"
ETCD_PORT="2379"
ETCD_PEER_PORT="2380"
ETCD_PKI_DIR="/etc/etcd/pki"
ETCD_DATA_DIR="/var/lib/etcd"

# Kubernetes 相关
KUBE_VERSION="1.31.2"
KUBE_PKI_DIR="/etc/kubernetes/pki"
KUBE_CONFIG_DIR="/etc/kubernetes"
APISERVER_IP="192.168.1.250"
APISERVER_PORT="6443"
SERVICE_CIDR="10.96.0.0/12"
SERVICE_IP="10.96.0.1"
CLUSTER_DOMAIN="cluster.local"
