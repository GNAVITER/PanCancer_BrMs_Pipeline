#!/bin/bash
# Docker 容器入口脚本

set -e

# 初始化 conda
source /opt/miniforge/bin/activate

echo "========================================="
echo "PanCancer BrMs 分析环境"
echo "========================================="
echo ""
echo "可用环境:"
echo "  - R 环境:      conda activate r_env"
echo "  - Python 环境: conda activate python_env"
echo ""
echo "快捷命令:"
echo "  - run-r        运行 R"
echo "  - run-python   运行 Python"
echo "  - nextflow     运行 Nextflow"
echo ""
echo "数据挂载:"
echo "  - /analysis    项目目录"
echo "  - /data        数据目录"
echo ""
echo "========================================="
echo ""

# 执行传入的命令
exec "$@"

