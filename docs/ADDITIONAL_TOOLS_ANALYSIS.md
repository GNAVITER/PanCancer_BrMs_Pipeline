# 额外工具安装状态与可行性分析

## 📋 当前安装状态总览

### ✅ 已安装（3个）

| 工具 | 版本 | 环境 | 用途 |
|------|------|------|------|
| **harmony** | 1.2.4 | R | 批次整合 |
| **NMF** | 0.28 | R | 非负矩阵分解 |
| **RcppML** | 0.3.7 | R | 快速NMF |

### ❌ 未安装（13个）

需要进一步分析可安装性

---

## 🔍 详细工具分析

### 1. NMF 系列 ⭐⭐⭐⭐⭐

#### 状态
- ✅ **NMF** (R) - 已安装 0.28
- ✅ **RcppML** (R) - 已安装 0.3.7
- ✅ **sklearn.decomposition.NMF** (Python) - 已安装 (scikit-learn 1.7.2)
- ❌ **nimfa** (Python) - 未安装

#### 可安装性
```
NMF (R):          ✅ 已安装
RcppML (R):       ✅ 已安装
sklearn NMF:      ✅ 已安装
nimfa (Python):   ✅ 可安装 (pip install nimfa)
```

#### 推荐方案
```r
# R 中使用 (已安装)
library(NMF)
res <- nmf(data, rank=5)

# 或使用更快的版本
library(RcppML)
res <- nmf(data, k=5)

# Python 中使用 (已安装)
from sklearn.decomposition import NMF
model = NMF(n_components=5)
```

#### 优先级
⭐⭐⭐⭐⭐ 已满足，无需安装其他包

---

### 2. Harmony (批次整合) ⭐⭐⭐⭐⭐

#### 状态
- ✅ **harmony** - 已安装 1.2.4

#### 功能
- 批次效应矫正
- 与 Seurat 无缝集成
- 适用于大规模单细胞数据

#### 使用示例
```r
library(Seurat)
library(harmony)

# 整合多批次数据
seurat_obj <- RunHarmony(
  seurat_obj,
  group.by.vars = "batch",
  reduction = "pca"
)
```

#### 替代方案
- Seurat Integration (已安装)
- scVI (Python, 已安装)
- batchelor::fastMNN (需要安装，有编译器问题)

#### 优先级
⭐⭐⭐⭐⭐ 已满足

---

### 3. GSEApy (富集分析) ⭐⭐⭐⭐

#### 状态
- ❌ **gseapy** (Python) - 未安装

#### 可安装性
```bash
✅ 可以安装
conda activate pancancer_python
pip install gseapy

预计时间: 2-5 分钟
依赖: numpy, pandas, matplotlib (已安装)
```

#### 功能
- GSEA 分析
- 富集分析
- 通路分析
- 支持多种数据库 (GO, KEGG, Reactome等)

#### 使用示例
```python
import gseapy as gp

# GSEA 分析
res = gp.gsea(
    data=expr_df,
    gene_sets='KEGG_2021_Human',
    cls='phenotype.cls',
    outdir='gsea_results'
)

# 预排序 GSEA
res = gp.prerank(
    rnk=ranked_genes,
    gene_sets='GO_Biological_Process_2021'
)
```

#### 替代方案（R）
- fgsea (未安装，可安装)
- clusterProfiler (Bioconductor，可能有编译器问题)
- DOSE (Bioconductor，可能有编译器问题)

#### 推荐
✅ **安装 gseapy (Python)**
- 安装简单
- 功能强大
- 文档完善

#### 优先级
⭐⭐⭐⭐ 推荐安装

---

### 4. DoubletFinder (双联体检测) ⭐⭐⭐⭐

#### 状态
- ❌ **DoubletFinder** - 未安装

#### 可安装性
```r
✅ 可以安装
# GitHub 安装
devtools::install_github('chris-mcginnis-ucsf/DoubletFinder')

预计时间: 5-10 分钟
依赖: Seurat (已安装)
编译器要求: 无 C++ 编译
```

#### 功能
- 检测技术性双联体（两个细胞在一个液滴中）
- 基于 PCA 和邻近细胞
- 适用于 10x 数据

#### 使用示例
```r
library(DoubletFinder)

# 预处理
seurat_obj <- NormalizeData(seurat_obj)
seurat_obj <- FindVariableFeatures(seurat_obj)
seurat_obj <- ScaleData(seurat_obj)
seurat_obj <- RunPCA(seurat_obj)
seurat_obj <- RunUMAP(seurat_obj, dims = 1:30)

# 检测双联体
seurat_obj <- doubletFinder_v3(
  seurat_obj,
  PCs = 1:30,
  pN = 0.25,
  pK = 0.09,
  nExp = 100
)
```

#### 替代方案
- **Scrublet** (Python) - 未安装，可安装
- **DoubletDetection** (Python) - 未安装，可安装
- **scDblFinder** (R/Bioconductor) - 未安装，可能有编译器问题

#### 推荐
✅ **DoubletFinder (R)** - 与 Seurat 无缝集成
或
✅ **Scrublet (Python)** - 更快，适合大数据

#### 优先级
⭐⭐⭐⭐ 推荐安装

---

### 5. Numbat (拷贝数变异分析) ⭐⭐⭐

#### 状态
- ❌ **numbat** - 未安装

#### 可安装性
```r
⚠️ 可能有困难
# GitHub 安装
devtools::install_github('kharchenkolab/numbat')

潜在问题:
  • 依赖 scistreer (需要 C++ 编译)
  • 依赖 ggtree (Bioconductor)
  • 需要参考基因组数据

预计时间: 15-30 分钟
成功率: 70%
```

#### 功能
- 从 scRNA-seq 推断拷贝数变异
- 区分肿瘤细胞和正常细胞
- 基于等位基因频率和表达

#### 替代方案
- ✅ **InferCNV** - 已安装，功能类似
- **CopyKAT** (R) - 未安装，可能可以安装
- **SCEVAN** (R) - 未安装，可能可以安装

#### 推荐
✅ **继续使用 InferCNV** - 已验证可用
可选: 尝试安装 numbat（如需额外功能）

#### 优先级
⭐⭐⭐ 可选（InferCNV 已满足需求）

---

### 6. CINmetrics (染色体不稳定性量化) ⭐⭐

#### 状态
- ❌ **CINmetrics** - 未安装

#### 可安装性
```r
⚠️ 安装困难
# 这是一个较新的包，可能在 GitHub 或 Bioconductor devel

查找中...
可能需要从源码安装

预计时间: 未知
成功率: 50%
```

#### 功能
- 量化染色体不稳定性
- 基于 CNV 数据计算指标

#### 替代方案
- **手动计算** - 基于 InferCNV 结果
- **copykit** (R) - 新工具，可能可以安装
- 使用 Python 自定义脚本

#### 推荐
📊 **基于 InferCNV 结果自定义计算**
```r
# 从 InferCNV 结果计算 CIN 指标
cnv_matrix <- infercnv_obj@expr.data
cin_score <- apply(cnv_matrix, 2, function(x) {
  sum(abs(x - 1) > 0.1) / length(x)
})
```

#### 优先级
⭐⭐ 可选（可以自己计算）

---

### 7. GSVA (基因集变异分析) ⭐⭐⭐⭐⭐

#### 状态
- ❌ **GSVA** - 未安装 (Bioconductor)

#### 可安装性
```r
⚠️ 可能有编译器问题
BiocManager::install("GSVA")

潜在问题:
  • 依赖 BiocParallel (编译器问题)
  • 需要 C++ 编译

预计时间: 10-20 分钟
成功率: 60% (原生), 95% (Docker)
```

#### 功能
- 基因集变异分析
- 单样本富集分析
- 通路活性评分

#### 替代方案
- ✅ **ssGSEA** (via gseapy Python)
- ✅ **AUCell** (R/Bioconductor) - 可能可以安装
- ✅ **UCell** (R) - 轻量级，应该可以安装

#### 推荐
1. 尝试安装 **UCell** (轻量级，无编译问题)
```r
devtools::install_github("carmonalab/UCell")
```

2. 或使用 **gseapy** (Python) 的 ssGSEA
```python
import gseapy as gp
res = gp.ssgsea(data=expr, gene_sets='KEGG_2021')
```

3. 如失败，使用 Docker 安装 GSVA

#### 优先级
⭐⭐⭐⭐⭐ 重要，有多种替代方案

---

### 8. Enrichr (基因富集分析) ⭐⭐⭐⭐

#### 状态
- ❌ **enrichR** (R) - 未安装
- ❌ **enrichr** (Python) - 未安装

#### 可安装性
```r
✅ R 版本可以安装
install.packages("enrichR")

预计时间: 2-3 分钟
成功率: 95%
```

```python
✅ Python 版本可以安装
pip install enrichr

预计时间: 1-2 分钟  
成功率: 99%
```

#### 功能
- 在线富集分析工具
- 支持多种数据库
- 可视化结果

#### 使用示例
```r
# R 版本
library(enrichR)
dbs <- c("GO_Biological_Process_2021", "KEGG_2021_Human")
enriched <- enrichr(genes, dbs)

# Python 版本
import enrichr
result = enrichr.enrichr(genes, 'GO_Biological_Process_2021')
```

#### 推荐
✅ **安装两个版本** - 安装简单，功能互补

#### 优先级
⭐⭐⭐⭐ 推荐安装

---

### 9. miloR (差异丰度分析) ⭐⭐⭐

#### 状态
- ❌ **miloR** - 未安装 (Bioconductor)

#### 可安装性
```r
⚠️ 可能有编译器问题
BiocManager::install("miloR")

潜在问题:
  • 依赖 BiocParallel
  • 依赖 BiocNeighbors
  • 需要 C++ 编译

预计时间: 15-30 分钟
成功率: 50% (原生), 95% (Docker/R 4.4)
```

#### 功能
- 差异细胞丰度分析
- 检测条件间细胞组成变化
- 基于邻域的方法

#### 替代方案
- **手动比例检验** - 使用 R base 函数
```r
# 卡方检验
chisq.test(table(metadata$celltype, metadata$condition))

# Fisher精确检验
fisher.test(table(metadata$celltype, metadata$condition))
```

- **scCODA** (Python) - 未安装，可以安装
- **Milo-like 自定义分析**

#### 推荐
1. 如需频繁使用，考虑 **R 4.4 环境** 或 **Docker**
2. 简单分析可用 **统计检验**

#### 优先级
⭐⭐⭐ 可选（有简单替代方案）

---

### 10. Destiny (轨迹推断) ⭐⭐⭐

#### 状态
- ❌ **destiny** - 未安装 (Bioconductor)

#### 可安装性
```r
⚠️ 可能有编译器问题  
BiocManager::install("destiny")

潜在问题:
  • 需要 C++ 编译
  • 依赖 Rcpp

预计时间: 10-20 分钟
成功率: 70%
```

#### 功能
- Diffusion Map 降维
- 细胞轨迹推断
- 伪时序分析

#### 替代方案
- ✅ **Palantir** (Python) - 已安装
- ✅ **Monocle3** (R) - 可以尝试安装
- ✅ **Slingshot** (R/Bioconductor) - 可能可以安装
- ✅ **PAGA** (via Scanpy, Python) - 已安装

#### 推荐
✅ **使用 Palantir** (Python) - 已安装，功能强大
```python
import palantir
pr_res = palantir.core.run_palantir(data, start_cell)
```

#### 优先级
⭐⭐⭐ 可选（Palantir 已满足需求）

---

### 11. DESeq2 (差异表达分析) ⭐⭐⭐⭐⭐

#### 状态
- ❌ **DESeq2** - 未安装

#### 可安装性
```r
⚠️ 可能有编译器问题
BiocManager::install("DESeq2")

潜在问题:
  • 依赖 Rcpp
  • 需要 C++ 编译

预计时间: 10-20 分钟
成功率: 70% (原生), 99% (Docker/R 4.4)
```

#### 功能
- Bulk RNA-seq 差异表达
- 单细胞伪 bulk 分析
- 标准化和统计检验

#### 替代方案
- ✅ **edgeR** - 已安装，功能类似
- ✅ **limma** - 已安装，功能类似
- **Wilcoxon test** (via Seurat) - 已可用

#### 使用现有工具
```r
# edgeR (已安装)
library(edgeR)
y <- DGEList(counts=counts)
y <- calcNormFactors(y)
# ... DEG 分析

# Seurat (已安装)
markers <- FindMarkers(seurat_obj, ident.1="cluster1", ident.2="cluster2")
```

#### 推荐
✅ **使用 edgeR/limma** - 已安装，功能相当
可选: 如需 DESeq2 特定功能，使用 Docker

#### 优先级
⭐⭐⭐⭐⭐ 已满足（edgeR/limma）

---

### 12. presto (快速差异表达) ⭐⭐⭐⭐

#### 状态
- ❌ **presto** - 未安装

#### 可安装性
```r
✅ 可以安装
devtools::install_github('immunogenomics/presto')

预计时间: 5-10 分钟
成功率: 85%
依赖: Rcpp (需要编译，但通常成功)
```

#### 功能
- 极快的 Wilcoxon 检验
- 适合大规模单细胞数据
- 比 Seurat FindMarkers 快 10-100x

#### 使用示例
```r
library(presto)

# 快速差异表达
markers <- wilcoxauc(seurat_obj, 'seurat_clusters')
```

#### 替代方案
- Seurat FindMarkers (已有，但较慢)
- MAST (更慢，更精确)

#### 推荐
✅ **尝试安装** - 如成功，可显著加速分析

#### 优先级
⭐⭐⭐⭐ 推荐尝试安装

---

### 13. fgsea (快速GSEA) ⭐⭐⭐⭐⭐

#### 状态
- ❌ **fgsea** - 未安装 (Bioconductor)

#### 可安装性
```r
⚠️ 可能有编译器问题
BiocManager::install("fgsea")

潜在问题:
  • 需要 Rcpp
  • 需要 C++ 编译

预计时间: 5-10 分钟
成功率: 75%
```

#### 功能
- 快速基因集富集分析
- 预排序 GSEA
- 多重假设检验

#### 替代方案
- ✅ **gseapy** (Python) - 可安装，推荐
- **clusterProfiler** (R) - 可能有编译器问题

#### 推荐
✅ **安装 gseapy (Python)** - 更简单可靠
```python
import gseapy as gp
res = gp.prerank(rnk=ranked_genes, gene_sets='GO_BP_2021')
```

#### 优先级
⭐⭐⭐⭐⭐ 重要，推荐 Python 版本

---

## 📊 安装优先级总结

### 立即安装（简单且重要）⭐⭐⭐⭐⭐

```bash
# Python 环境
conda activate pancancer_python
pip install gseapy enrichr

# R 环境
conda activate pancancer_r
R -e "install.packages('enrichR')"
R -e "devtools::install_github('chris-mcginnis-ucsf/DoubletFinder')"
R -e "devtools::install_github('immunogenomics/presto')"
R -e "devtools::install_github('carmonalab/UCell')"  # GSVA 替代
```

**预计时间**: 15-20 分钟
**成功率**: 95%+

### 尝试安装（可能成功）⭐⭐⭐⭐

```r
# R 环境
BiocManager::install("fgsea")
BiocManager::install("destiny")
devtools::install_github('kharchenkolab/numbat')
```

**预计时间**: 20-40 分钟
**成功率**: 60-75%

### 暂缓安装（需要 Docker/R 4.4）⭐⭐⭐

```r
# 这些包最好在 Docker 或 R 4.4 环境安装
BiocManager::install("GSVA")
BiocManager::install("miloR")
BiocManager::install("DESeq2")
```

**建议**: 使用现有替代方案或 Docker

---

## 🎯 推荐行动方案

### 方案 A: 最小必要集（推荐）

安装最重要且容易安装的工具：

```bash
#!/bin/bash
# 快速安装脚本

echo "安装 Python 包..."
conda activate pancancer_python
pip install gseapy

echo "安装 R 包..."
conda activate pancancer_r
Rscript -e "
  install.packages('enrichR')
  devtools::install_github('chris-mcginnis-ucsf/DoubletFinder')
  devtools::install_github('immunogenomics/presto')
  devtools::install_github('carmonalab/UCell')
"

echo "完成!"
```

**新增功能**：
- ✅ 富集分析 (gseapy + enrichR)
- ✅ 双联体检测 (DoubletFinder)
- ✅ 快速差异表达 (presto)
- ✅ 基因集评分 (UCell)

### 方案 B: 完整安装

包括所有可尝试的包，接受部分可能失败。

---

## 📋 功能覆盖检查

| 需求 | 已有方案 | 新增方案 | 状态 |
|------|---------|---------|------|
| **NMF** | NMF, RcppML, sklearn | - | ✅ 已满足 |
| **批次整合** | Harmony, Seurat | - | ✅ 已满足 |
| **富集分析** | - | gseapy, enrichR | ⭐ 推荐安装 |
| **双联体检测** | - | DoubletFinder | ⭐ 推荐安装 |
| **CNV分析** | InferCNV | Numbat (可选) | ✅ 已满足 |
| **CIN量化** | 自定义 | CINmetrics (困难) | ✅ 可自己算 |
| **基因集分析** | - | UCell, gseapy | ⭐ 推荐安装 |
| **差异丰度** | 统计检验 | miloR (困难) | ✅ 有替代 |
| **轨迹推断** | Palantir (Python) | Destiny (可选) | ✅ 已满足 |
| **差异表达** | edgeR, limma | DESeq2 (可选) | ✅ 已满足 |
| **快速 DE** | Seurat | presto | ⭐ 推荐安装 |
| **快速 GSEA** | - | fgsea, gseapy | ⭐ 推荐安装 |

---

## ✅ 总结与建议

### 当前状态

**已满足需求**（3/13）：
- ✅ NMF 分析
- ✅ 批次整合 (Harmony)
- ✅ 部分功能有替代方案

**推荐立即安装**（4个）：
1. gseapy (Python) - 富集分析
2. enrichR (R) - 富集分析
3. DoubletFinder (R) - 双联体检测
4. presto (R) - 快速差异表达

**可选安装**（3个）：
5. UCell (R) - 基因集评分（GSVA替代）
6. fgsea (R) - 快速GSEA
7. Numbat (R) - 额外CNV分析

**暂缓安装**（需要Docker/R 4.4）：
- GSVA
- miloR  
- DESeq2
- destiny

### 下一步行动

**立即执行**：
```bash
# 1. 安装 Python 包 (2 分钟)
conda activate pancancer_python
pip install gseapy

# 2. 安装简单 R 包 (10 分钟)
conda activate pancancer_r
R -e "install.packages('enrichR')"
R -e "devtools::install_github('chris-mcginnis-ucsf/DoubletFinder')"
R -e "devtools::install_github('immunogenomics/presto')"
```

**总时间**: 15 分钟
**收益**: 新增 4 个重要功能

---

*最后更新: 2025-11-05*
*环境: macOS 26, R 4.3.3, Python 3.10*

