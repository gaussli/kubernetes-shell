# kubernetes-shell

轻量级 Kubernetes 集群部署自动化脚本集合，面向单机/小规模环境，支持一键化部署 `etcd`、`kube-apiserver`、`controller-manager`、`scheduler`、`kubelet`、`kube-proxy`、`containerd`、`crictl`、`Calico` 和 `CoreDNS`。

## 🚀 项目背景

本仓库采用纯 Bash 脚本实现 Kubernetes 1.31.x 系列从系统准备、证书生成、组件安装到运行时启动的完整流程，适合用于实验环境和学习场景。实现方式遵循可复用、配置可变、一步步走的思路，类似主流开源工具风格。

## ✅ 特性

- 可重复执行、支持多次运行（已存在文件跳过）
- 组件版本可配置：`etcd`, `kube`, `containerd`, `crictl`, `calico`, `coredns`
- 全链路系统优化: 关闭 SELinux、Swap、加载内核模块、内核参数、资源限制
- 自动生成 TLS 证书、kubeconfig 并生成 systemd 服务
- 集群运维清理脚本 in `clean/`

## 📁 目录结构

- `build/`：部署脚本
  - `prepare-os.sh`：系统环境调整
  - `prepare-k8s.sh`：Kubernetes 前置依赖准备
  - `etcd-*`：etcd 证书/部署
  - `controlplane-*`：控制平面组件部署
  - `worker-*`：工作节点组件部署
  - `plugin-*`：网络与 DNS 插件部署
- `clean/`：对应清理脚本
- `common/`：公共日志、等待函数
- `config/`：全局参数配置

## 🛠️ 准备与依赖

- 操作系统：Rocky Linux / CentOS / RHEL（基于 systemd，脚本中涉及 `dnf`, `systemctl`）
- 网络：控制平面 IP 与节点 IP 必须可达
- 工具：`wget`, `curl`, `tar`, `openssl` 等（脚本会自动安装常用工具）
- 需 root 权限

## ⚙️ 配置

编辑 `config/config.sh`：

- `MASTER_IP`, `NODE_IP`：控制平面/节点地址
- `ETCD_VERSION`, `KUBE_VERSION` 等版本配置
- `SERVICE_CIDR`, `POD_CIDR`, `CLUSTER_DOMAIN` 等网络配置

## 🎯 快速开始

```bash
git clone <仓库地址> kubernetes-shell
cd kubernetes-shell
```

> 在执行部署前，请务必先编辑 `config/config.sh`：
> - 更新 `MASTER_IP` / `NODE_IP` 为你的主机地址
> - 检查 `ETCD_VERSION`、`KUBE_VERSION`、`POD_CIDR` 等配置是否符合环境
> - 例如 `SERVICE_CIDR=10.96.0.0/12`，`POD_CIDR=10.244.0.0/16`

### 1. 系统准备

```bash
sudo bash build/prepare-os.sh
sudo bash build/prepare-k8s.sh
sudo reboot
```

> 重启后继续：

### 2. etcd 证书 + 部署

```bash
sudo bash build/etcd-init-certs.sh
sudo bash build/etcd-deploy.sh
```

### 3. 控制平面证书与部署

```bash
sudo bash build/controlplane-init-certs.sh
sudo bash build/controlplane-deploy-apiserver.sh
sudo bash build/controlplane-deploy-controller-manager.sh
sudo bash build/controlplane-deploy-scheduler.sh
```

### 4. Worker 节点组件部署（单节点场景）

```bash
sudo bash build/worker-deploy-cri-containerd.sh
sudo bash build/worker-deploy-crictl.sh
sudo bash build/worker-deploy-kubelet.sh
sudo bash build/worker-deploy-kube-proxy.sh
```

### 5. CNI 与 DNS 插件

```bash
sudo bash build/plugin-cni-calico.sh
sudo bash build/plugin-dns-coredns.sh
```

### 6. 校验

```bash
kubectl get nodes
kubectl get pods -A
```

## 🧹 清理流程

- 清理 etcd：`bash clean/clean-etcd-deploy.sh`, `bash clean/clean-etcd-init-certs.sh`
- 清理控制平面：`bash clean/clean-controlplane-deploy-apiserver.sh`, `bash clean/clean-controlplane-init-certs.sh`
- 清理 worker kubelet：`bash clean/clean-worker-deploy-kubelet.sh`

> 脚本中已经做到类似下线 service、移除文件、恢复配置等。

## 📌 维护建议

1. 首次使用前先审查 `config/config.sh`，尽量根据实际网络/资源调整。
2. 生产环境请使用正式证书治理方案，避免直接使用自签证书。
3. 关注版本升级：Kubernetes 1.31、etcd 3.5、containerd 1.7、Calico 3.28 等为当前默认。

## 💡 贡献 & 社区

欢迎提交 Issue、Fork、PR，建议：
- 增加多节点场景支持
- 引入 `kind`/`k3s` 对比部署脚本
- 补充 BATS/`shellcheck` 单元测试

## 📝 许可证

MIT
