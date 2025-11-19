# Docker 完整 R 环境 - 5分钟快速开始

## 🎯 目标

使用 Docker 安装并运行所有需要的 R 包，特别是那些因编译器问题无法在本地安装的包。

---

## 📋 前提条件

✅ Docker Desktop 已安装并运行  
✅ 至少 15GB 可用磁盘空间  
✅ 至少 8GB RAM

检查 Docker:
```bash
docker --version
docker info
```

---

## 🚀 三步走

### 步骤 1: 构建镜像 (30-60分钟，只需一次)

```bash
cd /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline/docker
bash build_full_r_env.sh
```

构建过程会自动:
- ✅ 安装所有编译器问题包 (BiocParallel, UCell, fgsea, GSVA, CellChat, etc.)
- ✅ 安装所有核心分析工具 (Seurat, LIANA, InferCNV, etc.)
- ✅ 安装新增工具 (enrichR, DoubletFinder, presto, destiny)
- ✅ 验证所有包的安装

**喝杯咖啡，等待构建完成... ☕**

### 步骤 2: 测试环境

```bash
# 启动交互式 R 会话
bash run_full_r_env.sh
```

在 R 中测试:
```r
# 测试编译器问题包
library(CellChat)      # ✅ 现在可用！
library(UCell)         # ✅ 现在可用！
library(GSVA)          # ✅ 现在可用！
library(fgsea)         # ✅ 现在可用！
library(scater)        # ✅ 现在可用！
library(DropletUtils)  # ✅ 现在可用！

# 退出
q()
```

### 步骤 3: 运行你的分析

```bash
# 方法 A: 交互式分析
bash run_full_r_env.sh interactive

# 方法 B: 运行脚本
bash run_full_r_env.sh script ../bin/R/your_analysis.R

# 方法 C: RStudio Server (推荐!)
bash run_full_r_env.sh rstudio
# 然后访问 http://localhost:8787
# 用户名: rstudio, 密码: rstudio
```

---

## 📊 验证安装

创建测试脚本 `test_docker_env.R`:

```r
#!/usr/bin/env Rscript

cat("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("Docker 环境包验证\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")

packages <- list(
  "核心包" = c("Seurat", "BiocParallel", "BiocNeighbors"),
  "编译器问题包" = c("CellChat", "UCell", "GSVA", "fgsea", 
                      "scater", "scran", "DropletUtils"),
  "新增工具" = c("enrichR", "DoubletFinder", "presto", "destiny", "harmony"),
  "其他工具" = c("LIANA", "nichenetr", "infercnv", "dorothea")
)

success <- 0
total <- 0

for (category in names(packages)) {
  cat(sprintf("\n【%s】\n", category))
  for (pkg in packages[[category]]) {
    total <- total + 1
    if (requireNamespace(pkg, quietly = TRUE)) {
      version <- tryCatch(
        as.character(packageVersion(pkg)),
        error = function(e) "已安装"
      )
      cat(sprintf("  ✅ %-20s %s\n", pkg, version))
      success <- success + 1
    } else {
      cat(sprintf("  ❌ %-20s 未安装\n", pkg))
    }
  }
}

cat("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat(sprintf("成功率: %d/%d (%.1f%%)\n", success, total, 100*success/total))
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")

if (success == total) {
  cat("🎉 所有包都已成功安装！\n")
} else {
  cat("⚠️  部分包安装失败，但这可能不影响核心功能。\n")
}
```

运行测试:
```bash
bash run_full_r_env.sh script test_docker_env.R
```

---

## 💡 常用命令

### 交互式使用

```bash
# 启动 R（数据自动挂载）
bash run_full_r_env.sh

# 启动 bash shell（调试用）
bash run_full_r_env.sh bash
```

### 运行脚本

```bash
# 运行单个脚本
bash run_full_r_env.sh script analysis.R

# 挂载自定义数据目录
bash run_full_r_env.sh interactive --data /path/to/your/data
```

### RStudio Server

```bash
# 默认端口 8787
bash run_full_r_env.sh rstudio

# 自定义端口
bash run_full_r_env.sh rstudio --port 8888
```

### 直接使用 docker 命令

```bash
# 交互式 R
docker run --rm -it \
  -v $(pwd):/workspace \
  -w /workspace \
  pancancer_brms/full-r-env:latest

# 运行脚本
docker run --rm \
  -v $(pwd):/workspace \
  pancancer_brms/full-r-env:latest \
  Rscript /workspace/your_script.R

# 单次 R 命令
docker run --rm \
  pancancer_brms/full-r-env:latest \
  R -e "library(CellChat); cat('CellChat works!\n')"
```

---

## 🔥 实战示例

### 示例 1: CellChat 分析

创建 `cellchat_analysis.R`:

```r
library(Seurat)
library(CellChat)

# 读取数据
data_dir <- "/data"
counts <- Read10X(data.dir = data_dir)
seurat_obj <- CreateSeuratObject(counts = counts)

# 标准处理
seurat_obj <- NormalizeData(seurat_obj)
seurat_obj <- FindVariableFeatures(seurat_obj)
seurat_obj <- ScaleData(seurat_obj)
seurat_obj <- RunPCA(seurat_obj)
seurat_obj <- RunUMAP(seurat_obj, dims = 1:30)
seurat_obj <- FindNeighbors(seurat_obj)
seurat_obj <- FindClusters(seurat_obj)

# CellChat 分析
cellchat <- createCellChat(object = seurat_obj)
cellchat <- addMeta(cellchat, meta = seurat_obj@meta.data)
cellchat <- setIdent(cellchat, ident.use = "seurat_clusters")

# ... 继续 CellChat 分析

saveRDS(cellchat, "/data/cellchat_result.rds")
cat("✅ CellChat 分析完成！\n")
```

运行:
```bash
bash run_full_r_env.sh script cellchat_analysis.R
```

### 示例 2: UCell 基因集评分

```r
library(Seurat)
library(UCell)

# 读取 Seurat 对象
seurat_obj <- readRDS("/data/seurat_processed.rds")

# 定义基因集
gene_sets <- list(
  HypoxiaSignature = c("VEGFA", "HIF1A", "LDHA", "PDK1"),
  ProliferationSignature = c("MKI67", "PCNA", "TOP2A", "CDK1"),
  ApoptosisSignature = c("BAX", "BCL2", "CASP3", "CASP9")
)

# 计算 UCell 评分
seurat_obj <- AddModuleScore_UCell(
  seurat_obj,
  features = gene_sets,
  name = NULL
)

# 可视化
library(ggplot2)
FeaturePlot(seurat_obj, features = names(gene_sets))

saveRDS(seurat_obj, "/data/seurat_with_ucell_scores.rds")
cat("✅ UCell 评分完成！\n")
```

### 示例 3: 综合分析（所有新工具）

```r
library(Seurat)
library(DoubletFinder)
library(harmony)
library(presto)
library(enrichR)
library(destiny)

# 1. 读取和QC
seurat_obj <- Read10X("/data") %>% CreateSeuratObject()

# 2. 双联体检测
seurat_obj <- NormalizeData(seurat_obj)
seurat_obj <- FindVariableFeatures(seurat_obj)
seurat_obj <- ScaleData(seurat_obj)
seurat_obj <- RunPCA(seurat_obj)
seurat_obj <- doubletFinder_v3(seurat_obj, PCs = 1:30)

# 3. Harmony 批次整合
seurat_obj <- RunHarmony(seurat_obj, group.by.vars = "sample")
seurat_obj <- RunUMAP(seurat_obj, reduction = "harmony", dims = 1:30)
seurat_obj <- FindNeighbors(seurat_obj, reduction = "harmony")
seurat_obj <- FindClusters(seurat_obj)

# 4. Presto 快速差异表达
markers <- wilcoxauc(seurat_obj, 'seurat_clusters')

# 5. enrichR 富集分析
top_genes <- markers %>% filter(padj < 0.05) %>% pull(feature) %>% head(100)
enrich_results <- enrichr(top_genes, databases = c("GO_Biological_Process_2021"))

# 6. Destiny 轨迹推断
dm <- DiffusionMap(as.SingleCellExperiment(seurat_obj))

# 保存结果
saveRDS(list(
  seurat = seurat_obj,
  markers = markers,
  enrichment = enrich_results,
  diffusion_map = dm
), "/data/comprehensive_results.rds")

cat("✅ 综合分析完成！\n")
```

---

## 🆘 遇到问题？

### 问题: Docker 未运行

```bash
# 启动 Docker Desktop
open -a Docker
# 等待几秒
docker info
```

### 问题: 镜像未找到

```bash
# 检查镜像
docker images | grep full-r-env

# 如果没有，重新构建
cd docker
bash build_full_r_env.sh
```

### 问题: 数据目录挂载失败

```bash
# 使用绝对路径
bash run_full_r_env.sh interactive \
  --data /Users/khugjil-devstation/Downloads/google-chrome/CID44971
```

### 问题: 权限被拒绝

```bash
# 使用当前用户权限
docker run --rm -it \
  --user $(id -u):$(id -g) \
  -v $(pwd):/workspace \
  pancancer_brms/full-r-env:latest
```

---

## 📚 下一步

- [完整文档](README_FULL_ENV.md) - 详细使用指南
- [性能对比](README_FULL_ENV.md#-性能对比) - Docker vs 本地
- [最佳实践](README_FULL_ENV.md#-最佳实践) - 混合使用策略
- [Nextflow 集成](../docs/NEXTFLOW_DOCKER_IMPACT.md) - 在 pipeline 中使用

---

## ✅ 检查清单

在开始分析前，确认:

- [ ] Docker Desktop 正在运行
- [ ] 镜像已成功构建 (`docker images | grep full-r-env`)
- [ ] 测试脚本运行成功 (所有关键包可加载)
- [ ] 数据目录正确挂载 (容器内可以访问 `/data`)
- [ ] 有足够磁盘空间保存结果

**一切就绪！开始你的分析吧！** 🚀



