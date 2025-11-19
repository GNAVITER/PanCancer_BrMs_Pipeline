#!/bin/bash

################################################################################
# Docker 构建监控脚本
################################################################################

LOG_FILE="build.log"
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

clear

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}    Docker 镜像构建实时监控${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

if [ ! -f "$LOG_FILE" ]; then
    echo "❌ 构建日志文件不存在: $LOG_FILE"
    exit 1
fi

# 检查构建是否仍在进行
if ps aux | grep -q "[d]ocker build.*Dockerfile.full-r-env"; then
    echo -e "${GREEN}✅ 构建进程正在运行${NC}"
else
    echo -e "${YELLOW}⚠️  构建进程未找到（可能已完成或失败）${NC}"
fi

echo ""
echo "日志文件大小: $(du -h "$LOG_FILE" | cut -f1)"
echo "总行数: $(wc -l < "$LOG_FILE")"
echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}最新输出 (最近 50 行):${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

tail -50 "$LOG_FILE"

echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "命令:"
echo "  bash monitor_build.sh              # 再次运行此脚本"
echo "  tail -f build.log                  # 实时监控"
echo "  tail -100 build.log                # 查看最新 100 行"
echo "  docker images | grep full-r-env    # 检查镜像是否构建完成"
echo ""



