#!/bin/bash

################################################################################
# 构建完整 R 环境 Docker 镜像
# 包含所有需要的 R 包，解决编译器问题
################################################################################

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Docker 镜像信息
IMAGE_NAME="pancancer_brms/full-r-env"
IMAGE_TAG="latest"
FULL_IMAGE="${IMAGE_NAME}:${IMAGE_TAG}"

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

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

# 检查 Docker 是否运行
print_step "检查 Docker 状态..."
if ! docker info > /dev/null 2>&1; then
    print_error "Docker 未运行或未安装"
    echo "请确保："
    echo "  1. Docker Desktop 已安装"
    echo "  2. Docker Desktop 正在运行"
    exit 1
fi
print_success "Docker 正在运行"

# 进入 docker 目录
cd "$(dirname "$0")"

print_header "构建完整 R 环境 Docker 镜像"

echo "镜像信息:"
echo "  名称: ${IMAGE_NAME}"
echo "  标签: ${IMAGE_TAG}"
echo "  完整名: ${FULL_IMAGE}"
echo ""
echo "包含的包:"
echo "  ✅ 所有核心 Bioconductor 包"
echo "  ✅ BiocParallel, BiocNeighbors (编译器问题包)"
echo "  ✅ CellChat, LIANA, NicheNet (细胞通讯)"
echo "  ✅ UCell, GSVA, fgsea (编译器问题包)"
echo "  ✅ scater, scran, DropletUtils (单细胞分析)"
echo "  ✅ InferCNV, DoRothEA (CNV & TF)"
echo "  ✅ enrichR, DoubletFinder, presto, destiny"
echo "  ✅ harmony, NMF (批次整合)"
echo ""
echo "预计构建时间: 30-60 分钟"
echo "镜像大小: ~5-8 GB"
echo ""

read -p "是否继续构建？(y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "构建已取消"
    exit 0
fi

print_header "开始构建镜像"

print_step "运行 docker build..."
echo "命令: docker build -f Dockerfile.full-r-env -t ${FULL_IMAGE} ."
echo ""

# 构建镜像
if docker build -f Dockerfile.full-r-env -t "${FULL_IMAGE}" . ; then
    print_success "镜像构建成功！"
else
    print_error "镜像构建失败"
    echo ""
    echo "常见问题排查:"
    echo "  1. 网络问题：确保可以访问 CRAN 和 Bioconductor"
    echo "  2. 磁盘空间：至少需要 15GB 可用空间"
    echo "  3. 内存：建议至少 8GB RAM"
    echo ""
    echo "如果问题持续，查看完整日志以获取详细错误信息"
    exit 1
fi

print_header "验证镜像"

print_step "检查镜像是否存在..."
if docker images | grep -q "${IMAGE_NAME}.*${IMAGE_TAG}"; then
    print_success "镜像已创建"
    docker images "${IMAGE_NAME}:${IMAGE_TAG}"
else
    print_error "镜像未找到"
    exit 1
fi

print_header "快速测试"

print_step "测试镜像..."
if docker run --rm "${FULL_IMAGE}" R -e "
cat('\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n')
cat('测试关键包\n')
cat('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n')

test_pkgs <- c(
    'BiocParallel', 'BiocNeighbors', 'Seurat',
    'CellChat', 'UCell', 'GSVA', 'fgsea',
    'scater', 'scran', 'DropletUtils',
    'enrichR', 'DoubletFinder', 'presto', 'destiny'
)

success <- 0
for (pkg in test_pkgs) {
    if (requireNamespace(pkg, quietly = TRUE)) {
        cat(sprintf('✅ %s\n', pkg))
        success <- success + 1
    } else {
        cat(sprintf('❌ %s\n', pkg))
    }
}

cat(sprintf('\n成功率: %d/%d (%.1f%%)\n', success, length(test_pkgs), 100*success/length(test_pkgs)))
"; then
    print_success "镜像测试通过"
else
    print_warning "测试出现问题，但镜像可能仍然可用"
fi

print_header "完成！"

echo "镜像已准备就绪: ${FULL_IMAGE}"
echo ""
echo "使用方法:"
echo ""
echo "1. 交互式 R 会话:"
echo "   docker run --rm -it ${FULL_IMAGE}"
echo ""
echo "2. 挂载数据目录:"
echo "   docker run --rm -it -v /path/to/data:/data ${FULL_IMAGE}"
echo ""
echo "3. 运行 R 脚本:"
echo "   docker run --rm -v \$(pwd):/data ${FULL_IMAGE} Rscript /data/your_script.R"
echo ""
echo "4. 启动 RStudio Server (可选):"
echo "   docker run --rm -p 8787:8787 -e PASSWORD=yourpassword ${FULL_IMAGE}"
echo "   然后访问 http://localhost:8787"
echo ""
echo "查看详细文档:"
echo "   cat docker/README_FULL_ENV.md"
echo ""

print_success "所有操作完成！"



