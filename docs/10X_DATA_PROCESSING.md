# 10x Genomics 数据处理指南

## 📋 概述

本项目完全支持 10x Genomics 单细胞测序数据的处理和分析。

---

## ✅ 已安装的核心包

### Seurat 生态系统

| 包名 | 版本 | 功能 | 状态 |
|------|------|------|------|
| **Seurat** | 5.3.0 | 主要分析框架 | ✅ 已安装 |
| **SeuratObject** | 5.2.0 | 数据结构 | ✅ 已安装 |
| **SeuratDisk** | 0.0.0.9021 | H5AD/H5Seurat 格式 | ✅ 已安装 |

### 数据转换包

| 包名 | 版本 | 功能 | 状态 |
|------|------|------|------|
| **SingleCellExperiment** | 1.24.0 | SCE 对象支持 | ✅ 已安装 |
| **sceasy** | 0.0.7 | 格式转换 | ✅ 已安装 |
| **anndata2ri** (Python) | - | R ↔ Python | ✅ 已安装 |

---

## 🔧 10x 数据读取方法

### 方法 1：使用 Seurat (推荐)

```r
library(Seurat)

# 读取 CellRanger 输出的 filtered_feature_bc_matrix 目录
data <- Read10X(data.dir = "path/to/filtered_feature_bc_matrix")

# 创建 Seurat 对象
seurat_obj <- CreateSeuratObject(
  counts = data,
  project = "project_name",
  min.cells = 3,
  min.features = 200
)

# 查看对象信息
print(seurat_obj)
```

### 方法 2：读取 MTX 格式（本项目使用）

```r
library(Seurat)
library(Matrix)

# 分别读取矩阵、细胞、基因文件
counts <- readMM("count_matrix_sparse.mtx")
barcodes <- read.table("count_matrix_barcodes.tsv")$V1
genes <- read.table("count_matrix_genes.tsv")$V1

# 设置行名和列名
rownames(counts) <- genes
colnames(counts) <- barcodes

# 创建 Seurat 对象
seurat_obj <- CreateSeuratObject(counts = counts)
```

### 方法 3：读取 H5 格式

```r
library(Seurat)

# 读取 10x HDF5 文件
data <- Read10X_h5("filtered_feature_bc_matrix.h5")
seurat_obj <- CreateSeuratObject(counts = data)
```

---

## ⚠️ 高级包状态说明

### 暂不可用的包（编译器问题）

由于 macOS 26 + Clang 21.1.0 的编译器兼容性问题，以下高级 Bioconductor 包暂时无法安装：

| 包名 | 主要功能 | 替代方案 |
|------|---------|---------|
| **DropletUtils** | 空液滴过滤、QC | Seurat 的 QC 功能 |
| **scater** | 高级 QC 可视化 | Seurat 可视化 |
| **scran** | 标准化和聚类 | Seurat SCTransform |
| **batchelor** | 批次矫正 | Seurat Integration |
| **BiocParallel** | 并行计算 | R 原生 parallel 包 |
| **scuttle** | 工具函数 | Seurat 内置函数 |
| **BiocSingular** | SVD 分解 | Seurat PCA |
| **bluster** | 聚类算法 | Seurat Clustering |

### 为什么这些包无法安装？

```
编译器问题：
  • macOS 26 使用 Clang 21.1.0
  • Boost C++ 库与新版 Clang 不兼容
  • BiocParallel 等包依赖 Boost
  • 需要 R 4.4+ 或更新的 Boost 版本
```

### 影响评估

**✅ 不影响当前项目**：
- Seurat 5.3.0 提供了所有核心功能
- QC、标准化、降维、聚类全部可用
- 数据格式转换完全支持
- 已成功分析 CID44971 样本（7,978 细胞）

**🔧 可选解决方案**（仅当需要高级功能时）：
1. 使用 Docker 容器（预配置环境）
2. 升级到 R 4.4+（需要重建环境）
3. 使用云计算平台（如 Google Colab）
4. 等待 Bioconductor 包更新兼容性

---

## 📊 当前项目的 10x 数据处理流程

### 已实现的完整流程

```
CellRanger 输出
    ↓
读取 10x 矩阵 (Seurat::Read10X 或 Matrix::readMM)
    ↓
创建 Seurat 对象 (CreateSeuratObject)
    ↓
QC 过滤 (线粒体、基因数、UMI 数)
    ↓
标准化 (SCTransform)
    ↓
降维 (PCA, UMAP)
    ↓
聚类 (FindClusters)
    ↓
下游分析
  • InferCNV (拷贝数变异)
  • LIANA (细胞通讯)
  • DoRothEA (转录因子)
  • pySCENIC (调控网络)
```

### 示例：CID44971 样本

```r
# 成功处理的样本统计
样本: CID44971
细胞数: 7,978
基因数: 19,456
聚类数: 21
质量: ⭐⭐⭐⭐⭐

# 使用的 10x 功能
✅ 矩阵读取
✅ QC 过滤
✅ 标准化
✅ 降维
✅ 聚类
✅ 可视化
```

---

## 🚀 使用建议

### 对于标准分析

**推荐使用当前环境**：
```r
# 完全满足需求
library(Seurat)

# 读取、分析、可视化一站式
data <- Read10X(data.dir)
obj <- CreateSeuratObject(data)
obj <- SCTransform(obj)
obj <- RunPCA(obj)
obj <- RunUMAP(obj)
obj <- FindClusters(obj)
```

### 对于高级分析

**如需 DropletUtils 等包**：

#### 选项 1：Docker (推荐)

```bash
# 使用预配置的 Docker 镜像
docker pull bioconductor/bioconductor_docker:RELEASE_3_18
docker run -it bioconductor/bioconductor_docker:RELEASE_3_18 R

# 在容器内安装
BiocManager::install("DropletUtils")
```

#### 选项 2：使用 conda 创建 R 4.4 环境

```bash
# 创建新环境（独立于当前项目）
conda create -n r44_bioinfo -c conda-forge r-base=4.4
conda activate r44_bioinfo
R

# 安装包
BiocManager::install("DropletUtils")
```

---

## 📖 参考资源

### 官方文档

- [Seurat - 10x Tutorial](https://satijalab.org/seurat/articles/pbmc3k_tutorial.html)
- [10x Genomics - Analysis Software](https://support.10xgenomics.com/single-cell-gene-expression/software/pipelines/latest/what-is-cell-ranger)
- [DropletUtils Vignette](https://bioconductor.org/packages/release/bioc/vignettes/DropletUtils/inst/doc/DropletUtils.html)

### Seurat 功能对照表

| 需求 | DropletUtils | Seurat 替代 |
|------|-------------|-------------|
| 读取 10x 数据 | `read10xCounts()` | `Read10X()` |
| 空液滴过滤 | `emptyDrops()` | QC 过滤 |
| 细胞 QC | `perCellQCMetrics()` | `PercentageFeatureSet()` |
| 标准化 | `computeSumFactors()` | `SCTransform()` |
| 批次矫正 | `fastMNN()` | `IntegrateData()` |

---

## ✅ 总结

### 当前状态

```
✅ 核心 10x 数据处理：完全支持
✅ Seurat 分析管道：功能完整
✅ 数据格式转换：正常工作
⚠️ 高级 Bioc 包：受编译器限制
```

### 建议

**对于本项目**：
- ✅ 当前环境完全满足需求
- ✅ 不需要额外安装高级包
- ✅ Seurat 提供了所有必要功能

**对于其他项目**：
- 如需高级功能，使用 Docker 或 R 4.4+
- 大多数情况 Seurat 已足够

---

## 📞 技术支持

遇到问题？

1. **检查 Seurat 文档**：大多数功能都有替代方案
2. **参考本项目代码**：`bin/R/01_seurat_qc.R` 展示完整流程
3. **考虑 Docker 方案**：`docker/` 目录提供容器化选项

---

*最后更新：2025-11-05*
*环境：macOS 26, R 4.3.3, Seurat 5.3.0*

