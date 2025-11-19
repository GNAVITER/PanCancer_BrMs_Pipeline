#!/bin/bash

################################################################################
# 运行完整 R 环境 Docker 容器
# 提供多种使用方式
################################################################################

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Docker 镜像信息
IMAGE_NAME="pancancer_brms/full-r-env:latest"

# 默认数据目录
DEFAULT_DATA_DIR="/Users/khugjil-devstation/Downloads/google-chrome/CID44971"
CURRENT_DIR=$(pwd)

print_header() {
    echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"
}

print_step() {
    echo -e "${GREEN}⏳ $1${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

show_help() {
    cat << EOF
完整 R 环境 Docker 容器运行脚本

用法:
    $0 [模式] [选项]

模式:
    interactive      交互式 R 会话 (默认)
    script <file>    运行 R 脚本
    bash             进入容器 bash shell
    rstudio          启动 RStudio Server

选项:
    -d, --data <dir>     数据目录 (默认: ${DEFAULT_DATA_DIR})
    -p, --port <port>    RStudio 端口 (默认: 8787)
    -h, --help           显示此帮助信息

示例:
    # 交互式 R 会话
    $0

    # 交互式 R 会话，挂载自定义数据目录
    $0 interactive --data /path/to/data

    # 运行 R 脚本
    $0 script analysis.R

    # 进入容器 bash
    $0 bash

    # 启动 RStudio Server
    $0 rstudio

EOF
    exit 0
}

# 检查 Docker
check_docker() {
    if ! docker info > /dev/null 2>&1; then
        print_error "Docker 未运行"
        echo "请启动 Docker Desktop"
        exit 1
    fi
}

# 检查镜像
check_image() {
    if ! docker images | grep -q "pancancer_brms/full-r-env"; then
        print_error "镜像未找到: ${IMAGE_NAME}"
        echo ""
        echo "请先构建镜像:"
        echo "  cd docker"
        echo "  bash build_full_r_env.sh"
        exit 1
    fi
}

# 解析参数
MODE="interactive"
DATA_DIR="${DEFAULT_DATA_DIR}"
SCRIPT_FILE=""
PORT="8787"

while [[ $# -gt 0 ]]; do
    case $1 in
        interactive|script|bash|rstudio)
            MODE="$1"
            if [[ "$MODE" == "script" && -n "$2" && ! "$2" =~ ^- ]]; then
                SCRIPT_FILE="$2"
                shift
            fi
            shift
            ;;
        -d|--data)
            DATA_DIR="$2"
            shift 2
            ;;
        -p|--port)
            PORT="$2"
            shift 2
            ;;
        -h|--help)
            show_help
            ;;
        *)
            echo "未知选项: $1"
            show_help
            ;;
    esac
done

# 检查环境
check_docker
check_image

print_header "启动完整 R 环境 Docker 容器"

echo "配置:"
echo "  模式: ${MODE}"
echo "  镜像: ${IMAGE_NAME}"
echo "  数据目录: ${DATA_DIR}"
if [[ "$MODE" == "script" ]]; then
    echo "  脚本: ${SCRIPT_FILE}"
fi
if [[ "$MODE" == "rstudio" ]]; then
    echo "  端口: ${PORT}"
fi
echo ""

# 根据模式运行容器
case $MODE in
    interactive)
        print_step "启动交互式 R 会话..."
        echo ""
        echo "数据目录已挂载到容器的 /data"
        echo "退出: 输入 q() 或按 Ctrl+D"
        echo ""
        docker run --rm -it \
            -v "${DATA_DIR}:/data" \
            -v "${CURRENT_DIR}:/workspace" \
            -w /workspace \
            "${IMAGE_NAME}"
        ;;
        
    script)
        if [[ -z "$SCRIPT_FILE" ]]; then
            print_error "请指定 R 脚本文件"
            echo "用法: $0 script <file.R>"
            exit 1
        fi
        if [[ ! -f "$SCRIPT_FILE" ]]; then
            print_error "脚本文件不存在: ${SCRIPT_FILE}"
            exit 1
        fi
        
        print_step "运行 R 脚本: ${SCRIPT_FILE}"
        echo ""
        
        SCRIPT_DIR=$(dirname "$(realpath "$SCRIPT_FILE")")
        SCRIPT_NAME=$(basename "$SCRIPT_FILE")
        
        docker run --rm \
            -v "${DATA_DIR}:/data" \
            -v "${SCRIPT_DIR}:/scripts" \
            -w /scripts \
            "${IMAGE_NAME}" \
            Rscript "${SCRIPT_NAME}"
        
        print_success "脚本执行完成"
        ;;
        
    bash)
        print_step "启动 bash shell..."
        echo ""
        echo "容器内部 shell，可以运行任何命令"
        echo "退出: 输入 exit 或按 Ctrl+D"
        echo ""
        docker run --rm -it \
            -v "${DATA_DIR}:/data" \
            -v "${CURRENT_DIR}:/workspace" \
            -w /workspace \
            "${IMAGE_NAME}" \
            /bin/bash
        ;;
        
    rstudio)
        print_step "启动 RStudio Server..."
        echo ""
        echo "RStudio Server 正在启动..."
        echo ""
        echo "访问地址: http://localhost:${PORT}"
        echo "用户名: rstudio"
        echo "密码: rstudio"
        echo ""
        echo "停止服务: 按 Ctrl+C"
        echo ""
        
        docker run --rm \
            -p "${PORT}:8787" \
            -e PASSWORD=rstudio \
            -v "${DATA_DIR}:/data" \
            -v "${CURRENT_DIR}:/workspace" \
            "${IMAGE_NAME}" \
            /init
        ;;
esac



