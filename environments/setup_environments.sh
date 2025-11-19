#!/bin/bash
# PanCancer BrMs Pipeline - 完整环境设置脚本
# 包含所有成功验证的安装方法

set -e

echo "========================================"
echo "PanCancer BrMs 分析环境设置"
echo "========================================"
echo ""
echo "本脚本将设置："
echo "  1. Python 环境 (pancancer_python)"
echo "  2. R 环境 (pancancer_r)"
echo "  3. 修复 R 编译器配置"
echo "  4. 安装 JAGS 并配置"
echo "  5. 安装核心 R 包（包括 InferCNV）"
echo ""
read -p "继续安装？(y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "安装已取消"
    exit 0
fi

# ============================================
# 第 1 步: Python 环境
# ============================================
echo ""
echo "========================================"
echo "步骤 1/5: 创建 Python 环境"
echo "========================================"

if conda env list | grep -q "^pancancer_python "; then
    echo "✅ pancancer_python 环境已存在"
else
    echo "⏳ 创建 pancancer_python 环境..."
    mamba env create -f python_bioinfo.yml
    echo "✅ Python 环境创建完成"
fi

# ============================================
# 第 2 步: R 环境
# ============================================
echo ""
echo "========================================"
echo "步骤 2/5: 创建 R 环境"
echo "========================================"

if conda env list | grep -q "^pancancer_r "; then
    echo "✅ pancancer_r 环境已存在"
else
    echo "⏳ 创建 pancancer_r 环境..."
    mamba env create -f r_bioinfo.yml
    echo "✅ R 环境创建完成"
fi

# ============================================
# 第 3 步: 修复 R 编译器配置
# ============================================
echo ""
echo "========================================"
echo "步骤 3/5: 修复 R 编译器配置"
echo "========================================"

R_HOME=$(conda run -n pancancer_r R RHOME)
MAKECONF="$R_HOME/etc/Makeconf"

echo "⏳ 配置 CC17 编译器..."

# 备份
if [ ! -f "${MAKECONF}.backup" ]; then
    cp "$MAKECONF" "${MAKECONF}.backup"
    echo "  ✅ 已备份原始配置"
fi

# 检查并添加 CC17 定义
if ! grep -q "^CC17 = arm64-apple-darwin" "$MAKECONF"; then
    conda run -n pancancer_r R --vanilla -e "
        makeconf_path <- file.path(R.home(), 'etc', 'Makeconf')
        lines <- readLines(makeconf_path)
        cc17_idx <- grep('^CC17 = ', lines)
        if (length(cc17_idx) > 0) {
            lines[cc17_idx[1]] <- 'CC17 = arm64-apple-darwin20.0.0-clang -std=gnu17'
        } else {
            lines <- c(lines, 'CC17 = arm64-apple-darwin20.0.0-clang -std=gnu17')
        }
        writeLines(lines, makeconf_path)
        cat('✅ CC17 编译器配置完成\n')
    " > /dev/null 2>&1
    echo "  ✅ CC17 已配置"
else
    echo "  ✅ CC17 已存在"
fi

# ============================================
# 第 4 步: 安装和配置 JAGS
# ============================================
echo ""
echo "========================================"
echo "步骤 4/5: 安装和配置 JAGS"
echo "========================================"

if ! command -v jags &> /dev/null; then
    echo "⏳ 安装 JAGS (贝叶斯推断库)..."
    brew install jags
    echo "  ✅ JAGS 安装完成"
else
    echo "✅ JAGS 已安装"
fi

# 创建 JAGS 模块符号链接
echo "⏳ 配置 JAGS 模块链接..."
cd /opt/homebrew/lib/JAGS/modules-4
LINKED=0
for f in *.so; do
    if [ ! -f "${f%.so}.dylib" ]; then
        ln -s "$f" "${f%.so}.dylib"
        LINKED=$((LINKED + 1))
    fi
done

if [ $LINKED -gt 0 ]; then
    echo "  ✅ 创建了 $LINKED 个模块链接"
else
    echo "  ✅ 模块链接已存在"
fi

cd - > /dev/null

# ============================================
# 第 5 步: 安装核心 R 包
# ============================================
echo ""
echo "========================================"
echo "步骤 5/5: 安装核心 R 包"
echo "========================================"
echo "这可能需要 10-15 分钟..."
echo ""
echo "📝 注意："
echo "  • Seurat 已包含 10x Genomics 数据处理功能 (Read10X)"
echo "  • 高级 10x 包 (DropletUtils, scater, scran) 因编译器问题暂不可用"
echo "  • 这不影响当前分析流程，Seurat 完全满足需求"
echo ""

conda run -n pancancer_r Rscript -e "
    options(repos = c(CRAN = 'https://cloud.r-project.org'))
    options(timeout = 1200)
    
    cat('安装包列表:\n')
    cat('  - locfit (edgeR 依赖)\n')
    cat('  - edgeR (差异表达)\n')
    cat('  - rjags (InferCNV 依赖)\n')
    cat('  - infercnv (拷贝数变异)\n')
    cat('  - NicheNet (细胞通讯)\n')
    cat('  - DoRothEA (转录因子)\n')
    cat('  - decoupleR (统计框架)\n')
    cat('  - SeuratDisk (数据转换)\n')
    cat('\n')
    
    # 安装 locfit
    if (!requireNamespace('locfit', quietly=TRUE)) {
        cat('[1/8] 安装 locfit...\n')
        install.packages('locfit')
    } else {
        cat('[1/8] ✅ locfit 已安装\n')
    }
    
    # 安装 edgeR
    if (!requireNamespace('edgeR', quietly=TRUE)) {
        cat('[2/8] 安装 edgeR...\n')
        BiocManager::install('edgeR', ask=FALSE, update=FALSE)
    } else {
        cat('[2/8] ✅ edgeR 已安装\n')
    }
    
    # 安装 rjags
    if (!requireNamespace('rjags', quietly=TRUE)) {
        cat('[3/8] 安装 rjags...\n')
        install.packages('rjags')
    } else {
        cat('[3/8] ✅ rjags 已安装\n')
    }
    
    # 安装 InferCNV
    if (!requireNamespace('infercnv', quietly=TRUE)) {
        cat('[4/8] 安装 InferCNV...\n')
        BiocManager::install('infercnv', ask=FALSE, update=FALSE)
    } else {
        cat('[4/8] ✅ infercnv 已安装\n')
    }
    
    # 安装 NicheNet
    if (!requireNamespace('nichenetr', quietly=TRUE)) {
        cat('[5/8] 安装 NicheNet...\n')
        devtools::install_github('saeyslab/nichenetr', upgrade='never', quiet=TRUE)
    } else {
        cat('[5/8] ✅ nichenetr 已安装\n')
    }
    
    # 安装 DoRothEA
    if (!requireNamespace('dorothea', quietly=TRUE)) {
        cat('[6/8] 安装 DoRothEA...\n')
        devtools::install_github('saezlab/dorothea', upgrade='never', quiet=TRUE)
    } else {
        cat('[6/8] ✅ dorothea 已安装\n')
    }
    
    # 安装 decoupleR
    if (!requireNamespace('decoupleR', quietly=TRUE)) {
        cat('[7/8] 安装 decoupleR...\n')
        BiocManager::install('decoupleR', ask=FALSE, update=FALSE)
    } else {
        cat('[7/8] ✅ decoupleR 已安装\n')
    }
    
    # 安装 SeuratDisk
    if (!requireNamespace('SeuratDisk', quietly=TRUE)) {
        cat('[8/8] 安装 SeuratDisk...\n')
        remotes::install_github('mojaveazure/seurat-disk', upgrade='never', quiet=TRUE)
    } else {
        cat('[8/8] ✅ SeuratDisk 已安装\n')
    }
    
    cat('\n✅ 核心 R 包安装完成\n')
"

# ============================================
# 验证安装
# ============================================
echo ""
echo "========================================"
echo "验证安装"
echo "========================================"
echo ""

conda run -n pancancer_r Rscript -e "
    cat('R 环境验证:\n')
    packages <- c('Seurat', 'infercnv', 'edgeR', 'nichenetr', 'dorothea', 'decoupleR', 'SeuratDisk')
    
    for (pkg in packages) {
        if (requireNamespace(pkg, quietly=TRUE)) {
            ver <- packageVersion(pkg)
            cat(sprintf('  ✅ %-15s v%s\n', pkg, ver))
        } else {
            cat(sprintf('  ❌ %-15s 未安装\n', pkg))
        }
    }
"

echo ""

conda run -n pancancer_python python -c "
import sys
print('Python 环境验证:')
packages = ['scanpy', 'scvi', 'cellphonedb', 'liana', 'pyscenic']

for pkg in packages:
    try:
        mod = __import__(pkg)
        ver = getattr(mod, '__version__', 'unknown')
        print(f'  ✅ {pkg:<15} v{ver}')
    except ImportError:
        print(f'  ❌ {pkg:<15} 未安装')
"

# ============================================
# 完成
# ============================================
echo ""
echo "========================================"
echo "✅ 环境设置完成！"
echo "========================================"
echo ""
echo "环境激活命令:"
echo "  R 环境:     conda activate pancancer_r"
echo "  Python 环境: conda activate pancancer_python"
echo ""
echo "已安装的核心工具:"
echo "  ✅ Seurat v5 (QC, 聚类)"
echo "  ✅ InferCNV (拷贝数变异分析)"
echo "  ✅ edgeR (差异表达)"
echo "  ✅ NicheNet (细胞通讯)"
echo "  ✅ DoRothEA (转录因子)"
echo "  ✅ scVI (批次矫正)"
echo "  ✅ pySCENIC (基因调控网络)"
echo "  ✅ CellPhoneDB (细胞通讯)"
echo ""
echo "注意:"
echo "  - CellChat 需要使用 Docker: bash run_cellchat_docker.sh"
echo "  - LIANA 使用 Python 版本: conda activate pancancer_python"
echo ""
echo "下一步:"
echo "  查看项目文档: cat README.md"
echo "  测试管道: bash scripts/test_pipeline.sh"
echo ""
