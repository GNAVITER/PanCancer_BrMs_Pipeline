# 环境设置指南

## 快速开始

### 一键安装

```bash
cd environments
bash setup_environments.sh
```

这将自动完成：
1. 创建 Python 环境 (pancancer_python)
2. 创建 R 环境 (pancancer_r)
3. 修复 R 编译器配置（CC17 支持）
4. 安装和配置 JAGS
5. 安装所有核心 R 包（包括 InferCNV）

预计时间：15-20 分钟

---

## 环境文件

### Python 环境
**文件**: `python_bioinfo.yml`

**包含**:
- scanpy (单细胞分析)
- scvi-tools (批次矫正)
- pySCENIC (基因调控网络)
- CellPhoneDB (细胞通讯)
- liana-py (多方法细胞通讯)
- 其他工具包

### R 环境
**文件**: `r_bioinfo.yml`

**包含**:
- Seurat v5 (单细胞分析，包含 10x Genomics 数据支持)
- BiocManager (Bioconductor 包管理)
- devtools/remotes (GitHub 包安装)
- 其他依赖

**10x Genomics 数据处理**:
- ✅ Seurat Read10X() - 读取 CellRanger 输出
- ✅ SeuratDisk - H5AD/H5Seurat 格式支持
- ✅ SingleCellExperiment - SCE 对象支持
- ⚠️ DropletUtils, scater, scran - 因编译器问题暂不可用（见下方说明）

**通过脚本额外安装**:
- InferCNV (拷贝数变异)
- edgeR (差异表达)
- NicheNet (细胞通讯)
- DoRothEA (转录因子)
- decoupleR (统计框架)
- SeuratDisk (数据转换)

---

## 环境激活

```bash
# R 环境
conda activate pancancer_r

# Python 环境
conda activate pancancer_python
```

---

## 特殊说明

### CellChat
CellChat 无法在 macOS 26 (ARM64) 原生环境中安装，需要使用 Docker：

```bash
# 从项目根目录运行
bash run_cellchat_docker.sh
```

### 已知问题
- **BiocParallel**: 无法在 macOS 26 + Clang 21 环境中编译
- **BiocNeighbors**: 依赖 BiocParallel
- **DESeq2**: 依赖 BiocParallel（使用 limma + edgeR 替代）
- **LIANA (R)**: 依赖 BiocParallel（使用 liana-py 替代）

---

## 故障排除

### 如果安装失败

1. **清理环境重新安装**:
```bash
conda env remove -n pancancer_r
conda env remove -n pancancer_python
bash setup_environments.sh
```

2. **手动检查 R 编译器**:
```bash
conda activate pancancer_r
R -e "system('R CMD config CC17')"
```

3. **检查 JAGS 模块**:
```bash
ls -la /opt/homebrew/lib/JAGS/modules-4/*.dylib
```

### 如果包加载失败

```r
# R 中验证
library(Seurat)
library(infercnv)
library(edgeR)
```

```python
# Python 中验证
import scanpy
import scvi
import cellphonedb
```

---

## 更新环境

### 更新单个包

```bash
# R 包
conda activate pancancer_r
R -e "BiocManager::install('infercnv', update=TRUE)"

# Python 包
conda activate pancancer_python
pip install --upgrade scanpy
```

### 完全重建环境

```bash
# 删除现有环境
conda env remove -n pancancer_r
conda env remove -n pancancer_python

# 重新运行设置脚本
bash setup_environments.sh
```

---

## 技术细节

### R 编译器修复
在 macOS 26 上，R 需要 CC17 编译器支持来编译某些包（如 locfit）。脚本会自动配置：

```makefile
CC17 = arm64-apple-darwin20.0.0-clang -std=gnu17
```

### JAGS 模块链接
JAGS 在 macOS 上编译为 `.so` 文件，但 R 包 rjags 期望 `.dylib` 文件。脚本会自动创建符号链接。

---

## ⚠️ 高级 10x 数据处理包说明

### 当前状态

由于 **macOS 26 + Clang 21.1.0** 编译器兼容性问题，以下 Bioconductor 包暂时无法安装：

- ❌ **DropletUtils** - 空液滴过滤
- ❌ **scater** - 高级 QC 可视化  
- ❌ **scran** - 标准化和聚类
- ❌ **batchelor** - 批次矫正
- ❌ **BiocParallel** - 并行计算（依赖 Boost C++）
- ❌ **scuttle**, **BiocSingular**, **bluster** - 工具包

### 为什么无法安装？

```
编译器冲突:
  Boost C++ (BiocParallel 依赖)
    +
  Clang 21.1.0 (macOS 26 默认编译器)
    ↓
  编译失败
```

### 影响评估

**✅ 不影响本项目**：
- Seurat 5.3.0 提供完整的 10x 数据处理功能
- 已成功分析 CID44971 样本（7,978 细胞）
- 所有核心分析（QC, 聚类, CNV, 细胞通讯）正常运行

**📖 详细说明**：
请查看 `docs/10X_DATA_PROCESSING.md` 获取：
- Seurat 替代方案
- Docker 解决方案
- 完整的功能对照表

---

## 已安装工具列表

### R 环境
- ✅ Seurat v5 - 单细胞 QC, 聚类, 降维
- ✅ InferCNV - 拷贝数变异推断
- ✅ edgeR - 差异表达分析
- ✅ limma - 差异表达分析
- ✅ NicheNet - 配体-受体-靶基因预测
- ✅ DoRothEA - 转录因子活性推断
- ✅ decoupleR - 统计框架
- ✅ SeuratDisk - RDS ↔ H5AD 转换
- ✅ ComplexHeatmap - 热图可视化
- ✅ ggplot2, dplyr, Matrix, igraph - 基础工具

### Python 环境
- ✅ scanpy - 单细胞分析
- ✅ scvi-tools - 批次矫正, scVI, scANVI
- ✅ pySCENIC - 基因调控网络推断
- ✅ CellPhoneDB - 细胞通讯分析
- ✅ liana-py - 多方法细胞通讯
- ✅ palantir - 伪时序分析
- ✅ anndata2ri - R/Python 互操作

---

**如有问题，请查看主项目 README.md 或 Docker 相关文档。**

