#!/bin/bash
# CellChat Docker 快速启动脚本

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
DATA_DIR="/Users/khugjil-devstation/Downloads/google-chrome/CID44971"

echo "========================================"
echo "CellChat Docker 环境"
echo "========================================"
echo ""

# 检查 Docker 是否安装
if ! command -v docker &> /dev/null; then
    echo "❌ Docker 未安装"
    echo ""
    echo "请安装 Docker Desktop for Mac:"
    echo "https://www.docker.com/products/docker-desktop"
    exit 1
fi

echo "✓ Docker 已安装"

# 检查镜像是否存在
if ! docker image inspect pancancer-cellchat &> /dev/null; then
    echo ""
    echo "[1/2] 构建 CellChat Docker 镜像..."
    echo "这可能需要 5-10 分钟（仅第一次）"
    echo ""
    
    cd "$SCRIPT_DIR"
    docker build -f Dockerfile.cellchat -t pancancer-cellchat .
    
    if [ $? -eq 0 ]; then
        echo ""
        echo "✅ 镜像构建成功"
    else
        echo ""
        echo "❌ 镜像构建失败"
        exit 1
    fi
else
    echo "✓ pancancer-cellchat 镜像已存在"
fi

echo ""
echo "[2/2] 启动 CellChat R 环境..."
echo ""
echo "数据挂载:"
echo "  项目目录: $SCRIPT_DIR → /analysis"
echo "  测试数据: $DATA_DIR → /data"
echo ""
echo "========================================"
echo ""

# 运行容器
docker run -it --rm \
    -v "$SCRIPT_DIR":/analysis \
    -v "$DATA_DIR":/data \
    -w /analysis \
    pancancer-cellchat R

echo ""
echo "========================================"
echo "Docker 会话已结束"
echo "========================================"

