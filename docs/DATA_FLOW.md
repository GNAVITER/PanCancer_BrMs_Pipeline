# 数据流转详细说明

## 完整数据流程图

```
┌─────────────────────────────────────────────────────────────────┐
│                    原始输入数据                                   │
│  CID44971/                                                      │
│  ├── count_matrix_sparse.mtx    (基因表达计数)                  │
│  ├── count_matrix_barcodes.tsv  (细胞barcode)                   │
│  ├── count_matrix_genes.tsv     (基因名称)                      │
│  └── metadata.csv                (细胞注释)                      │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│  STEP 1: Seurat QC (R)                                          │
│  - 读取10x格式矩阵                                               │
│  - 质控过滤（低质量细胞/基因）                                    │
│  - 标准化：SCTransform                                           │
│  - 降维：PCA (50 PCs) → UMAP                                    │
│  - 聚类：Leiden/Louvain                                         │
│                                                                 │
│  输出：CID44971_seurat.rds                                      │
│  └── @assays$RNA                                                │
│      ├── counts    (原始计数)                                    │
│      ├── data      (log-normalized)                             │
│      └── scale.data (scaled)                                    │
│  └── @reductions                                                │
│      ├── pca                                                    │
│      └── umap                                                   │
│  └── @meta.data                                                 │
│      ├── nCount_RNA, nFeature_RNA                               │
│      ├── percent.mt                                             │
│      └── celltype_major (来自metadata)                          │
└─────────────────────────────────────────────────────────────────┘
                              ↓
                    ┌─────────┴─────────┐
                    ↓                   ↓
    ┌───────────────────────┐   ┌───────────────────────┐
    │   R 分析通道          │   │   Python 分析通道      │
    │   (并行执行)          │   │   (串行执行)          │
    └───────────────────────┘   └───────────────────────┘
                    │                   │
                    │                   ↓
                    │         ┌──────────────────────┐
                    │         │ 格式转换 (R)         │
                    │         │ convert_rds_to_h5ad  │
                    │         │                      │
                    │         │ 转换内容：           │
                    │         │ - counts → .X       │
                    │         │ - metadata → .obs   │
                    │         │ - gene info → .var  │
                    │         │ - UMAP → .obsm      │
                    │         │                      │
                    │         │ 输出：CID44971.h5ad │
                    │         └──────────────────────┘
                    │                   │
    ┌───────────────┴────────┐         ↓
    ↓                        ↓   ┌──────────────────────┐
┌─────────┐          ┌─────────┐│ STEP 2: scVI (Python)│
│ LIANA   │          │CellChat ││ - 训练VAE模型        │
│         │          │         ││ - 学习潜在表示        │
│输入：RDS│          │输入：RDS││ - 去噪表达矩阵        │
│         │          │         ││                      │
│过程：   │          │过程：   ││ 输出：               │
│14种方法 │          │CellChatDB│ - .obsm['X_scvi']   │
│共识打分 │          │概率计算  │ - .layers['scvi_...']│
│         │          │网络分析  │ - .uns['scvi']      │
│输出：   │          │         │└──────────────────────┘
│CSV+RDS  │          │输出：   │          │
└─────────┘          │RDS+PDF  │          ↓
    ↓                └─────────┘  ┌──────────────────────┐
┌─────────┐          ┌─────────┐ │ STEP 3: pySCENIC     │
│NicheNet │          │InferCNV │ │ - GRNBoost2共表达   │
│         │          │         │ │ - Regulon构建       │
│输入：RDS│          │输入：RDS│ │ - AUCell活性打分    │
│         │          │         │ │                      │
│过程：   │          │过程：   │ │ 输出：               │
│配体活性 │          │CNV推断  │ │ - adjacencies.csv   │
│靶基因预测│          │HMM平滑 │ │ - regulons.csv      │
│网络构建 │          │热图生成 │ │ - .obsm['regulon_'] │
│         │          │         │ └──────────────────────┘
│输出：   │          │输出：   │          │
│CSV+RDS  │          │TXT+PNG  │          ↓
└─────────┘          └─────────┘  ┌──────────────────────┐
    ↓                        ↓   │ 格式转换 (Python)    │
┌─────────┐                  │   │ convert_h5ad_to_rds  │
│DoRothEA │                  │   │                      │
│         │                  │   │ 转换内容：           │
│输入：RDS│                  │   │ - .X → counts       │
│         │                  │   │ - .obs → metadata   │
│过程：   │                  │   │ - .obsm → reductions│
│TF-target│                  │   │                      │
│VIPER算法│                  │   │ 输出：               │
│活性推断 │                  │   │ CID44971_integrated.│
│         │                  │   │ rds                 │
│输出：   │                  │   └──────────────────────┘
│CSV+RDS  │                  │            │
└─────────┘                  │            │
    │                        │            │
    └────────────────────────┴────────────┘
                    ↓
    ┌───────────────────────────────────┐
    │       所有结果整合                 │
    │                                   │
    │ results/CID44971/                │
    │ ├── 01_seurat/                    │
    │ ├── 02_scvi/                      │
    │ ├── 03_liana/                     │
    │ ├── 04_cellchat/                  │
    │ ├── 05_nichenet/                  │
    │ ├── 06_infercnv/                  │
    │ ├── 07_dorothea/                  │
    │ ├── 08_pyscenic/                  │
    │ └── conversions/                  │
    └───────────────────────────────────┘
```

---

## 关键数据格式说明

### 1. RDS格式（Seurat对象）

```r
# 结构
seurat_obj
├── @assays
│   └── $RNA
│       ├── counts       # sparse matrix (genes × cells)
│       ├── data         # log-normalized
│       └── scale.data   # scaled for PCA
├── @reductions
│   ├── $pca
│   └── $umap
├── @meta.data           # data.frame (cells × features)
│   ├── nCount_RNA
│   ├── nFeature_RNA
│   ├── percent.mt
│   ├── celltype_major
│   └── seurat_clusters
└── @graphs              # nearest neighbor graphs
```

**读取方式**:
```r
seurat_obj <- readRDS("CID44971_seurat.rds")
expr_matrix <- GetAssayData(seurat_obj, layer = "data")
metadata <- seurat_obj@meta.data
```

---

### 2. H5AD格式（AnnData对象）

```python
# 结构
adata
├── .X                   # matrix (cells × genes) - 主表达矩阵
├── .obs                 # DataFrame (cells × metadata)
│   ├── celltype_major
│   ├── nCount_RNA
│   └── ...
├── .var                 # DataFrame (genes × gene_info)
│   ├── gene_ids
│   └── highly_variable
├── .layers              # 额外的矩阵
│   ├── ['counts']       # 原始counts
│   └── ['scvi_normalized']
├── .obsm                # 降维/嵌入
│   ├── ['X_pca']
│   ├── ['X_umap']
│   ├── ['X_scvi']       # scVI潜在表示
│   └── ['regulon_activity']  # pySCENIC
└── .uns                 # 非结构化数据
    ├── ['scvi']         # scVI参数
    └── ...
```

**读取方式**:
```python
import scanpy as sc
adata = sc.read_h5ad("CID44971_scvi.h5ad")
expr_matrix = adata.X
metadata = adata.obs
scvi_latent = adata.obsm['X_scvi']
```

---

## 格式转换细节

### RDS → H5AD 转换

**脚本**: `bin/utils/convert_rds_to_h5ad.R`

**映射关系**:
| Seurat (RDS) | AnnData (H5AD) | 说明 |
|--------------|----------------|------|
| `@assays$RNA@counts` | `.layers['counts']` | 原始counts |
| `@assays$RNA@data` | `.X` | log-normalized |
| `@meta.data` | `.obs` | 细胞元数据 |
| `rownames(counts)` | `.var_names` | 基因名 |
| `@reductions$pca` | `.obsm['X_pca']` | PCA坐标 |
| `@reductions$umap` | `.obsm['X_umap']` | UMAP坐标 |

**依赖包**:
- R: `sceasy`, `anndata2ri`, `reticulate`
- Python: `anndata`, `scanpy`

**注意事项**:
- ⚠️ Sparse矩阵在转换时会保持稀疏性
- ⚠️ 因子类型（factor）需转为字符串
- ⚠️ 大文件（>2GB）转换时间较长

---

### H5AD → RDS 转换

**脚本**: `bin/utils/convert_h5ad_to_rds.py`

**映射关系**:
| AnnData (H5AD) | Seurat (RDS) | 说明 |
|----------------|--------------|------|
| `.X` | `@assays$RNA@data` | 主表达矩阵 |
| `.layers['counts']` | `@assays$RNA@counts` | 原始counts |
| `.obs` | `@meta.data` | 元数据 |
| `.obsm['X_scvi']` | `@reductions$scvi` | scVI嵌入 |

**依赖包**:
- Python: `anndata2ri`, `rpy2`
- R: `Seurat`, `SeuratObject`

**常见问题**:
- 如果`.X`不是counts，需明确指定counts位置
- 某些obsm可能无法直接转为Seurat reduction

---

## 并行执行策略

### Nextflow并行化

```groovy
// R分析通道（可并行）
ch_seurat_rds
  .into { ch_liana; ch_cellchat; ch_nichenet; ch_infercnv; ch_dorothea }

// 并行执行
LIANA(ch_liana)       // 10-15 min
CELLCHAT(ch_cellchat) // 15-25 min (最慢)
NICHENET(ch_nichenet) // 10-15 min
INFERCNV(ch_infercnv) // 30-60 min (最慢)
DOROTHEA(ch_dorothea) // 5-10 min

// Python分析通道（串行，因为有依赖）
CONVERT_RDS_TO_H5AD → SCVI_INTEGRATION → PYSCENIC
```

**并行优势**:
- R分析可同时运行5个进程
- 总时间由最慢的InferCNV决定（~60分钟）
- 如果串行执行，总时间 = 所有工具之和（~2小时）

---

## 数据大小估算

### 单样本（8000细胞，20000基因）

| 文件类型 | 大小 | 说明 |
|---------|------|------|
| 原始MTX | ~50 MB | 稀疏矩阵压缩 |
| Seurat RDS | ~200-300 MB | 包含多个assay和reduction |
| H5AD (初始) | ~150-250 MB | 压缩存储 |
| H5AD (scVI后) | ~300-400 MB | 增加了latent和normalized层 |
| LIANA CSV | ~5-10 MB | 交互表格 |
| CellChat RDS | ~50-100 MB | 网络对象 |
| InferCNV matrix | ~100-200 MB | 密集矩阵 |
| pySCENIC results | ~200-300 MB | regulon + AUC |

**总存储需求**: ~2-3 GB/样本

---

## 检查点与恢复

### Nextflow缓存机制

```bash
# 首次运行
nextflow run main.nf -profile conda

# 如果中途失败，从失败点恢复
nextflow run main.nf -profile conda -resume
```

**缓存位置**: `work/` 目录

**工作原理**:
1. 每个process有唯一hash
2. 输入文件改变 → hash改变 → 重新运行
3. 输入未变 → 使用缓存结果

**清理缓存**:
```bash
# 清理所有缓存
rm -rf work/

# 清理特定样本缓存
rm -rf work/**/CID44971*
```

---

## 数据质量检查

### 关键检查点

#### 1. Seurat QC后
```r
seurat_obj <- readRDS("results/CID44971/01_seurat/CID44971_seurat.rds")

# 检查细胞数
ncol(seurat_obj)  # 应该 < 原始细胞数（已过滤）

# 检查QC分布
summary(seurat_obj$nCount_RNA)
summary(seurat_obj$percent.mt)

# 检查聚类
table(seurat_obj$seurat_clusters)
```

#### 2. scVI后
```python
adata = sc.read_h5ad("results/CID44971/02_scvi/CID44971_scvi.h5ad")

# 检查latent
adata.obsm['X_scvi'].shape  # (n_cells, n_latent)

# 检查UMAP
sc.pl.umap(adata, color='celltype_major')
```

#### 3. 细胞通讯结果
```r
liana_results <- read.csv("results/CID44971/03_liana/liana_top_interactions.csv")

# 检查高置信度交互数量
nrow(liana_results)  # 应该 > 0

# 检查是否有生物学意义
head(liana_results[, c("source", "target", "ligand_complex", "receptor_complex")])
```

---

## 结果导出与下游分析

### 导出为常见格式

#### 1. 导出表达矩阵
```r
# R
seurat_obj <- readRDS("CID44971_seurat.rds")
expr <- GetAssayData(seurat_obj, layer = "data")
write.csv(as.matrix(expr), "expression_matrix.csv")
```

```python
# Python
adata = sc.read_h5ad("CID44971_scvi.h5ad")
adata.to_df().to_csv("expression_matrix.csv")
```

#### 2. 导出元数据
```r
write.csv(seurat_obj@meta.data, "metadata.csv")
```

#### 3. 导出降维坐标
```r
write.csv(seurat_obj@reductions$umap@cell.embeddings, "umap_coords.csv")
```

### 整合所有结果

**示例R脚本**:
```r
# 整合所有分析结果
library(dplyr)

# 1. 加载基础对象
seurat_obj <- readRDS("results/CID44971/01_seurat/CID44971_seurat.rds")

# 2. 添加LIANA结果
liana_top <- read.csv("results/CID44971/03_liana/liana_top_interactions.csv")

# 3. 添加DoRothEA TF活性
tf_activity <- read.csv("results/CID44971/07_dorothea/tf_activity_by_celltype.csv", 
                        row.names = 1)

# 4. 添加pySCENIC regulon活性
adata <- sc$read_h5ad("results/CID44971/08_pyscenic/pyscenic_results.h5ad")
regulon_activity <- adata$obsm$regulon_activity

# 5. 创建综合报告
# ... 自定义分析代码
```

---

**更新日期**: 2025-11-05

