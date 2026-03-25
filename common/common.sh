#!/bin/bash
# Shell Name: common.sh
set -e

# 定义颜色常量
COLOR_YELLOW="\033[33m"
COLOR_GREEN="\033[32m"
COLOR_RED="\033[31m"
COLOR_RESET="\033[0m"

log_msg() {
    echo ">>> $1"
}

log_task() {
    echo -e "${COLOR_YELLOW}>>> 【任务】$1${COLOR_RESET}"
}

log_success() {
    echo -e "${COLOR_GREEN}>>> 【成功】$1${COLOR_RESET}"
}

log_error() {
    echo -e "${COLOR_RED}>>> 【出错】$1${COLOR_RESET}"
}

wait_systemd_active() {
    local max_attempts=60      # 最大尝试次数
    local attempt=0
    local sleep_seconds=2

    sleep $sleep_seconds

    log_msg "等待 $1 服务进入 active 状态..."
    while [ $attempt -lt $max_attempts ]; do
        if systemctl is-active --quiet $1; then
            log_success "$1 服务已 active。"
            return 0
        fi
        ((attempt++))
        log_msg "服务尚未 active，等待 ${sleep_seconds} 秒... (${attempt}/${max_attempts})"
        sleep $sleep_seconds
    done

    log_error "$1 服务未能进入 active 状态，超时退出。"
    return 1
}