#!/bin/bash
# 构建完整项目 Docker 环境

set -e

echo "========================================"
echo "PanCancer BrMs 完整 Docker 构建"
echo "========================================"
echo ""

# 检查 Docker
if ! command -v docker &> /dev/null; then
    echo "❌ Docker 未安装"
    echo ""
    echo "请先安装 Docker Desktop:"
    echo "https://www.docker.com/products/docker-desktop"
    exit 1
fi

echo "✓ Docker 已安装"
echo ""

# 选择构建模式
echo "选择构建模式:"
echo "  1. 仅 CellChat (快速, 推荐先用这个)"
echo "  2. 完整环境 (慢, 但包含所有工具)"
echo "  3. 两者都构建"
echo ""
read -p "请选择 (1/2/3): " choice

case $choice in
    1)
        echo ""
        echo "[模式 1] 构建 CellChat Docker..."
        docker build -f Dockerfile.cellchat -t pancancer-cellchat .
        
        if [ $? -eq 0 ]; then
            echo ""
            echo "✅ CellChat 环境构建成功！"
            echo ""
            echo "使用方法:"
            echo "  bash run_cellchat_docker.sh"
        fi
        ;;
    2)
        echo ""
        echo "[模式 2] 构建完整 Docker 环境..."
        echo "⚠️  这将需要 30-60 分钟..."
        echo ""
        read -p "继续？(y/n) " confirm
        
        if [[ $confirm =~ ^[Yy]$ ]]; then
            docker build -f Dockerfile.complete -t pancancer-complete .
            
            if [ $? -eq 0 ]; then
                echo ""
                echo "✅ 完整环境构建成功！"
                echo ""
                echo "使用方法:"
                echo "  docker-compose run pancancer"
                echo "  # 或"
                echo "  docker run -it -v \$(pwd):/analysis pancancer-complete"
            fi
        fi
        ;;
    3)
        echo ""
        echo "[模式 3] 构建两个环境..."
        
        echo ""
        echo "步骤 1/2: 构建 CellChat 环境..."
        docker build -f Dockerfile.cellchat -t pancancer-cellchat .
        
        echo ""
        echo "步骤 2/2: 构建完整环境..."
        echo "⚠️  这将需要 30-60 分钟..."
        docker build -f Dockerfile.complete -t pancancer-complete .
        
        if [ $? -eq 0 ]; then
            echo ""
            echo "✅ 两个环境都构建成功！"
            echo ""
            echo "使用方法:"
            echo "  - CellChat:  bash run_cellchat_docker.sh"
            echo "  - 完整环境:  docker-compose run pancancer"
        fi
        ;;
    *)
        echo "无效选择"
        exit 1
        ;;
esac

echo ""
echo "========================================"
echo "构建完成"
echo "========================================"
echo ""
echo "验证镜像:"
docker images | grep pancancer

echo ""
echo "下一步:"
echo "  查看使用指南: cat DOCKER_USAGE.md"

