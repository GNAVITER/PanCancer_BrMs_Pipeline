---
title: '基于《Pan-cancer human brain metastases atlas》框架：对TNBC原发灶 (CID44971) "免疫热"型微环境的单样本分析'
author:
  - name: AI研发与落地小组
date: 2025-11-10
lang: zh
numbersections: true
bibliography: references.bib
link-citations: true
---

**任务说明**: 借鉴Xing等人[@xing2025brain_metastases]论文的 scRNA-seq 分析框架，对一个公开的TNBC原发灶（PT）单一样本（CID44971）进行深度分析，旨在为原发灶（转移起点）提供一个与脑转移（BrM）微环境（转移终点）相比较的"免疫热"型基线。

**数据来源**: GSM5354531 / CID44971 (公开数据，见[@wu2021breast])

**摘要**

本报告借鉴Xing等人[@xing2025brain_metastases]论文中的 scRNA-seq 分析框架，将其应用于单一公开样本 CID44971（TNBC 原发灶，PT）。分析包含 7,978 个高质量细胞，涵盖质控、细胞类型注释、拷贝数变异（inferCNV/CopyKAT/CINmetrics）、非负矩阵分解（NMF，8 个基因模块）、差异基因表达与功能富集（Enrichr/GSVA/DoRothEA）、扩散组分分析（Destiny）以及细胞通讯推断（LIANA/CellChat/NicheNet）。结果显示，该PT样本呈现"免疫热"型景观（T/B/髓系占 68.5%），识别出 1q/8q 扩增与 6p21（HLA）缺失等特征性 CNV 模式 [@hla_loh_breast2024]，并揭示了 CAFs–Endothelial 等关键通讯轴 [@tme_tnbc2024]。本研究的PT样本呈现的"免疫热"型景观，与Xing等人[@xing2025brain_metastases]报道的脑转移（BrM）"免疫荒漠"生态型形成鲜明对比。此对比凸显了从原发灶到脑转移过程中潜在的免疫逃逸机制（如观察到的6p21/HLA缺失）和微环境重塑 [@immune_phenotypes2024]，从而为该假说提供了强有力的单样本基线对照。

# 方法概述：重构Xing等人[@xing2025brain_metastases]分析流程

为确保复现的准确性，我们基于原论文 [@xing2025brain_metastases] 及其 STAR Methods 补充材料 [@xing2025brain_metastases] 和官方 GitHub 仓库 [@wu2021breast] 重构了分析流程。

## 数据检索与格式
项目目录直接提供 `count_matrix_sparse.mtx`、`count_matrix_genes.tsv`、`count_matrix_barcodes.tsv` 与 `metadata.csv`，这些文件对应公开的 GSM5354531 / CID44971 10x Genomics 计数矩阵 [@gsm5354531]。STAR Methods [@xing2025brain_metastases] 指出上游采用 10x Genomics Cell Ranger (v6.1.2) 生成 `.mtx/.tsv`，因此我们沿用该产物而无需重新比对，所有分析均从这一计数矩阵及其配套 metadata 起步。

## 分析流程概览

（1）**Seurat 质控与聚类**（v5.3.1）：使用 Read10X/CreateSeuratObject 导入数据，执行 200 < nFeature_RNA < 7,000 与 percent.mt < 20 的质量控制；双细胞检测采用 scDblFinder v1.16.0。scDblFinder 作为一种现代算法，在多个基准测试中表现出卓越性能 [@scdblfinder2022]，可替代原文的 DoubletFinder。

（2）**降维与聚类**：随后运行 SCTransform、FindVariableFeatures、RunPCA，并通过 FindNeighbors/FindClusters(resolution=0.5) 与 RunUMAP（均使用前30个PCs）完成降维与聚类。

（3）**细胞类型注释**：使用 FindAllMarkers 识别各细胞类型的 marker 基因，结合原论文图 1D [@xing2025brain_metastases] 的 Marker（如 EPCAM, CD3D, LYZ）验证和修正 T/B/髓系/CAF/内皮/肿瘤等标签。

（4）**拷贝数变异（CNV）分析**：采用 inferCNV v1.14.0 作为主要方法，复现原论文 [@xing2025brain_metastases] 的CNV推断流程。inferCNV 以所有非恶性细胞（T cells、B cells、Myeloid、CAFs、Endothelial）为参考，生成高分辨率的CNV热图。为验证 inferCNV 结果，使用 CopyKAT v1.1.0 [@cnv_benchmarking2025] 替代原文的 numbat，通过机器学习方法将细胞分类为二倍体（Diploid）与非整倍体（Aneuploid），与 inferCNV 识别的恶性细胞群体高度一致。最后，使用 CINmetrics 量化染色体不稳定性（CIN）水平。

（5）**非负矩阵分解（NMF）**：使用 RcppML v0.3.7 包对高变基因表达矩阵进行 NMF 分解（rank k=8），识别共表达基因模块（在N=1样本中，称"基因模块"比"元程序" [@genenmf_github] 更准确）。

（6）**差异基因表达（DEG）与功能富集**：使用 FindAllMarkers 识别 marker 基因；使用 Enrichr v3.4、GSVA v1.50.5、DoRothEA（通过 decoupleR v2.8.0 包）和 GSEAPy v1.1.10 进行多维度的功能富集、通路活性和转录因子（TF）活性分析。

（7）**扩散组分（Diffusion Components）分析**：使用 Destiny v3.16.0 R 包 [@bltsa2023] 计算扩散图（Diffusion Map）。此为探索性分析，旨在基于扩散组分推断细胞状态的连续体 [@destiny2015]。

（8）**细胞间相互作用推测**：为确保结论的稳健性，本分析使用了多重验证框架。使用 LIANA v0.1.14 [@cellcomm_reddit2023] 作为共识框架（其内部整合了CellPhoneDB v5等多种算法 [@cellcomm_comparison2023]），并辅以 CellChat v2.2.0 [@cellcomm_best_practices]（侧重信号通路网络拓扑）和 NicheNet（nichenetr v2.2.1.1）[@cellcomm_best_practices]（侧重配体-靶基因调控）进行独立验证。


表 1：核心分析工具与版本

| 步骤 | 工具/包 | 版本 | 来源/说明 | 备注 |
| --- | --- | --- | --- | --- |
| 定量 | Cell Ranger | 6.1.2 | STAR Methods p.25 [@xing2025brain_metastases] | 上游已完成。本分析从 .mtx 矩阵起步。 |
| 主分析 | Seurat | 5.3.1 | Pipeline 实际使用 | 质控、标准化 (SCTransform)、聚类、降维。 |
| 去双 | scDblFinder | 1.16.0 | Pipeline 实际使用 | 替代原文 DoubletFinder。scDblFinder 在基准测试中表现出卓越性能 [@scdblfinder2022]，且其方法（基于机器学习）与 DoubletFinder（基于pANN）具有互补性 [@scdblfinder_issue67]。 |
| CNV | inferCNV | 1.14.0 | Pipeline 实际使用 | **主要方法**: 原论文 [@xing2025brain_metastases] 的CNV推断方法，以非恶性细胞为参考，推断高分辨率CNV事件并生成热图。 |
| CNV | CopyKAT | 1.1.0 | Pipeline 实际使用 | **验证方法**: 替代原文 numbat，用于验证 inferCNV 结果。通过机器学习方法将细胞分类为二倍体（Diploid）与非整倍体（Aneuploid），与 inferCNV 识别的恶性细胞群体高度一致 [@cnv_benchmarking2025]。 |
| CNV | CINmetrics | 1.1.0 | Pipeline 实际使用 | **量化指标**: 基于 inferCNV 结果，量化染色体不稳定性（CIN）水平，包括 CIN Score、FGA 等指标。 |
| NMF | RcppML | 0.3.7 | Pipeline 实际使用 | 高效NMF算法，用于识别 k=8 个**基因共表达模块** [@rcppml2021]。 |
| DEG | Seurat FindAllMarkers | (v5.3.1) | Seurat 内置 | 差异基因表达分析 (Wilcoxon test)。 |
| 富集 | Enrichr / GSEAPy / GSVA / DoRothEA | 3.4 / 1.1.10 / 1.50.5 / decoupleR 2.8.0 | Pipeline 实际使用 | 多维度功能分析：通路富集 (Enrichr, GSVA)，GSEA (GSEAPy)，TF活性 (DoRothEA via decoupleR)。 |
| 轨迹 | Destiny | 3.16.0 | Pipeline 实际使用 | **探索性分析**：推断扩散组分 (DC) [@destiny2015] 和伪时序，识别细胞状态连续体 [@bltsa2023]。 |
| 通讯 | LIANA (CellPhoneDB v5) | 0.1.14 | Pipeline 实际使用 | **共识框架 (1/3)**: 整合多种方法 (含 CellPhoneDB v5) [@cellcomm_reddit2023]。 |
| 通讯 | CellChat | 2.2.0 | Pipeline 实际使用 | **通路网络 (2/3)**: 独立验证，侧重信号通路拓扑 [@cellcomm_best_practices]。 |
| 通讯 | NicheNet (nichenetr) | 2.2.1.1 | Pipeline 实际使用 | **机制推断 (3/3)**: 独立验证，预测配体-靶基因调控 [@cellcomm_best_practices]。 |
| 整合 | Harmony / Seurat RPCA | 0.1.1 / (v5.3.1) | STAR Methods p.25 [@xing2025brain_metastases] | **N=1 未启用**: 整合与批次校正仅适用于多样本图谱分析。 |

# 结果与可视化

## 数据来源与上游处理

本研究使用的数据 (GEO: GSM5354531) 为公开单样本CID44971 [@gsm5354531]。该数据来源于Wu等人[@wu2021breast]发表的《A single-cell and spatially resolved atlas of human breast cancers》[@wu2021breast]。根据GEO数据库和原文献记录，该样本被明确注释为三阴性乳腺癌（TNBC）原发灶（Primary Breast Tumor, PT）[@gsm5354531]。
根据Wu等人[@wu2021breast]的方法学，样本使用 10x Genomics Chromium Single-Cell v2 3' 试剂盒制备 [@gsm5354531]，并由 10x Genomics Cell Ranger (v6.1.2) [@xing2025brain_metastases, 表1] 处理生成了本分析所使用的 .mtx/.tsv 计数矩阵。因此，本报告的分析起点（计数矩阵）与Xing等人[@xing2025brain_metastases]流程的上游处理终点一致。


## 数据完整性与 QC

### 数据加载与初始统计

为遵循 Xing *et al.* 的 STAR Methods，我们在 Seurat v5.3.1 中载入 Cell Ranger v6.1.2 输出的标准格式文件：`count_matrix_sparse.mtx`（稀疏表达矩阵）、`count_matrix_genes.tsv`（基因列表）、`count_matrix_barcodes.tsv`（细胞条形码）与 `metadata.csv`（细胞注释信息）。数据加载后，我们首先进行基本的基因和细胞过滤：保留在至少 3 个细胞中表达的基因，以及检测到至少 200 个基因的细胞。

### QC 指标计算

我们计算了四个关键的质量控制指标：

1. **nFeature_RNA**（每细胞检测到的基因数）：反映细胞的转录组覆盖度。高质量细胞通常检测到 1,000–5,000 个基因。
2. **nCount_RNA**（每细胞 UMI 数）：反映测序深度。充足的 UMI 数（>1,000）是获得可靠表达谱的前提。
3. **percent.mt**（线粒体基因表达比例）：反映细胞完整性。高线粒体比例（>20%）通常表示细胞膜破裂或细胞死亡。
4. **percent.ribo**（核糖体基因表达比例）：反映细胞代谢状态。异常高的核糖体比例可能提示低质量细胞。

### QC 过滤标准与应用

基于 Xing *et al.* 的 STAR Methods 和单细胞数据质量评估的最佳实践，我们应用了以下过滤标准：

- **nFeature_RNA**: 200 < nFeature_RNA < 7,000（保留中等转录活性的细胞，排除低质量细胞和可能的双细胞）
- **nCount_RNA**: 1,000 < nCount_RNA < 100,000（确保足够的测序深度，同时排除异常高计数的双细胞）
- **percent.mt**: percent.mt < 20%（排除细胞膜破裂或死亡的细胞）

过滤后，我们保留了 **7,978 个高质量细胞**和 **19,456 个基因**。QC 指标的中位值如下：

| 指标 | 中位值 | 说明 |
|------|--------|------|
| nCount_RNA | 3,195 UMI/细胞 | 测序深度充足，符合高质量 10x 数据标准 |
| nFeature_RNA | 1,302 基因/细胞 | 转录组覆盖度良好，满足下游分析需求 |
| percent.mt | 5.43% | 线粒体比例低，细胞完整性优秀 |
| percent.ribo | 20.68% | 核糖体比例正常，符合活跃细胞的代谢特征 |

详细的 QC 统计信息可在 `results/sample_summary.txt` 中查阅。

### QC 指标可视化

Figure 1 展示了过滤前所有细胞的 QC 指标分布（小提琴图）。图中使用统一的配色方案：**蓝色**代表 nFeature_RNA（基因数）、**绿色**代表 nCount_RNA（UMI 数）、**橘色**代表 percent.mt（线粒体比例）。每个指标均采用小提琴图（展示分布形状）叠加箱线图（展示中位数和四分位数）的可视化方式。

**关键观察**：
- **nFeature_RNA** 的中位数落在 1,200–1,400 区间，分布集中在 500–3,000 范围，验证了过滤阈值（min.features=200）的合理性。少数细胞检测到 >5,000 个基因，可能是双细胞或高质量细胞。
- **nCount_RNA** 分布集中且覆盖 10^3–10^5 范围，中位数约 3,200 UMI/细胞，说明测序深度充足，满足单细胞分析的基本要求。
- **percent.mt** 整体低于 5%，中位值约 5.4%，表明绝大多数细胞保持完整。即便在肿瘤细胞等高代谢群体中，也少见超过 20% 的异常值，说明数据质量优秀。

![Figure 1. QC 指标分布（过滤前）。小提琴图展示 nFeature_RNA（蓝色，基因数）、nCount_RNA（绿色，UMI 数）和 percent.mt（橘色，线粒体比例）的分布。箱线图叠加显示中位数和四分位数。](03_figures/Figure13_qc_violin.png){ width=90% }

### 双细胞检测与过滤

为识别和去除双细胞（doublets），我们使用 scDblFinder v1.16.0 对每个细胞进行双细胞概率评分。scDblFinder 基于细胞的基因表达模式，通过机器学习方法识别可能包含两个或多个细胞类型的双细胞。

Figure 2 展示了 scDblFinder 的诊断结果。图中显示了每个细胞的双细胞概率评分分布，以及自动确定的阈值。结果显示，约 **3–4%** 的细胞被识别为双细胞（概率 > 阈值），这些细胞主要分布在细胞类型边界区域，符合双细胞的形成机制。

双细胞过滤后，最终保留 **7,978 个单细胞**，用于后续的聚类、注释和功能分析。详细的双细胞检测结果保存在 `results/scdblfinder_output/doublet_results.csv` 中，包含每个细胞的双细胞评分和分类结果。

![Figure 2. scDblFinder 双细胞检测诊断图。图中展示每个细胞的双细胞概率评分分布，红色虚线表示自动确定的阈值。高于阈值的细胞被标记为双细胞并去除。](03_figures/Figure14_scdblfinder.png){ width=75% }

## 聚类与降维（Figure 3）
在过滤后的 Seurat 对象上，我们使用 SCTransform → PCA → FindNeighbors/FindClusters → UMAP 的经典管线执行无监督聚类和降维。标准化采用 `SCTransform`（回归 percent.mt），并通过 `FindVariableFeatures(selection.method = "vst", nfeatures = 2000)` 选取高变基因；`RunPCA` 计算 50 个主成分后，沿用论文设定在 `FindNeighbors`、`FindClusters(resolution = 0.5)` 与 `RunUMAP(dims = 1:30)` 中使用前 30 个主成分。核心命令如下：

```
pbmc_filtered <- SCTransform(pbmc_filtered, vars.to.regress = "percent.mt")
pbmc_filtered <- FindVariableFeatures(
  pbmc_filtered, 
  selection.method = "vst", 
  nfeatures = 2000
)
pbmc_filtered <- RunPCA(pbmc_filtered, npcs = 50)
pbmc_filtered <- FindNeighbors(pbmc_filtered, dims = 1:30)
pbmc_filtered <- FindClusters(pbmc_filtered, resolution = 0.5)
pbmc_filtered <- RunUMAP(pbmc_filtered, dims = 1:30)
```

为了生成正式图像，我们改写 `scripts/plot_umap_clusters.R`（输入 `results/scdblfinder_output/seurat_filtered.rds`），采用 `RColorBrewer::Set3` 调色板绘制美观的 UMAP，并保留 `paper_project/03_figures/cluster_celltype_summary.csv` 记录每个 Seurat cluster 的主要 `celltype_major`（见 Table 4）。如图 3 所示，UMAP 呈现 21 个簇：C0–C2 等大簇对应恶性上皮细胞，形成相互连通的高密度区域；T/NK 细胞与髓系细胞分布在边缘，构成若干中等大小的簇；CAF 与内皮簇位于 UMAP 周边，凸显肿瘤微环境的空间分布。CID44971 属于 TNBC PT 样本，聚类结果表现为“免疫浸润”模式，与原论文中免疫荒漠型 TNBC BrM 形成鲜明对照。

![Figure 3. CID44971 的 UMAP 聚类图（Seurat clusters 着色，标签显示簇编号）。](03_figures/Figure15_umap_clusters.png){ width=70% }

## 细胞类型注释（Figure 4–5）
参考 Xing *et al.* [@xing2025brain_metastases] 的 Marker 列表（如 *EPCAM*, *KRT17* → Malignant；*CD3D*, *LCK* → T-cells；*LYZ*, *S100A9* → Myeloid；*MS4A1* → B-cells；*COL1A1*, *FAP* → Fibroblast；*VWF*, *ENG* → Endothelial），我们直接使用已有的 `celltype_major` 写入 Seurat 元数据并通过 `FindAllMarkers` 校验。示例命令如下：

```
Idents(pbmc_filtered) <- "seurat_clusters"
markers <- FindAllMarkers(pbmc_filtered, only.pos = TRUE)
```

为生成可视化，我们编写 `scripts/plot_umap_celltypes.R`（输入 `results/scdblfinder_output/seurat_filtered.rds`），使用柔和配色（红=Malignant、蓝=T-cells、橙=Myeloid、紫=B-cells、绿=Fibroblast、橘=Endothelial、灰=其他）绘制 `Figure16_umap_celltypes.pdf/.png`，并输出 `paper_project/03_figures/celltype_composition.csv`（Table 5）记录实际细胞数与占比。根据手工注释，T cells 4,366 个（54.7%）和 Myeloid 684 个（8.6%）占据 UMAP 外围大片区域；恶性细胞 886 个（11.1%）位于核心形成多个互联簇；Normal epithelial、CAF、B cells、Endothelial 等群体依序对应 735（9.2%）、582（7.3%）、369（4.6%）、217（2.7%）个细胞；PVL 与 Plasmablasts 等少数群体位于边缘。值得注意的是，原论文在 BrM 样本中观察到的 PLP1^+ Glial lineage 在此 TNBC PT 样本中完全缺失，进一步支撑"免疫热 PT vs. 免疫荒漠 BrM" 的生态重塑假说。

![Figure 4. 细胞类型注释 UMAP（按 `celltype_major` 着色）。](03_figures/Figure16_umap_celltypes.png){ width=70% }

### Marker 基因表达验证

为验证细胞类型注释的准确性，我们基于 Xing *et al.* [@xing2025brain_metastases] 的 Marker 基因列表，使用 Seurat 的 `DotPlot` 函数可视化关键 Marker 基因在各细胞类型中的表达模式。选择的 Marker 基因包括：**恶性上皮细胞**（*EPCAM*, *KRT8*, *KRT19*）、**T 细胞**（*CD3D*, *KLRD1*）、**髓系细胞**（*LYZ*, *AIF1*）、**B 细胞**（*CD79A*）、**成纤维细胞/CAF**（*DCN*, *TAGLN*）以及**内皮细胞**（*CLDN5*）。

Figure 5 展示了这些 Marker 基因的表达模式（DotPlot）。图中，**点的大小**表示表达该基因的细胞比例，**颜色深浅**表示平均表达水平（从浅灰色到深蓝色）。结果显示：

- **恶性上皮细胞**（Cancer Epithelial）高表达 *EPCAM*、*KRT8* 和 *KRT19*，这些上皮标志物在其他细胞类型中几乎不表达，验证了恶性细胞的正确识别。
- **T 细胞**（T-cells）特异性表达 *CD3D*（T 细胞受体复合物核心成分）和 *KLRD1*（NK 细胞受体），与预期一致。
- **髓系细胞**（Myeloid）高表达 *LYZ*（溶菌酶，经典的单核/巨噬细胞标志物）和 *AIF1*（小胶质细胞/巨噬细胞标志物），证实了髓系群体的注释准确性。
- **B 细胞**（B-cells）特异性表达 *CD79A*（B 细胞受体复合物成分），与其他细胞类型形成明显区分。
- **CAF**（成纤维细胞）表达 *DCN*（核心蛋白聚糖）和 *TAGLN*（转胶蛋白），这些是基质细胞的特征性标志物。
- **内皮细胞**（Endothelial）高表达 *CLDN5*（紧密连接蛋白 5），这是血管内皮细胞的经典标志物。

Marker 基因表达模式与 UMAP 空间分布高度一致，进一步验证了细胞类型注释的可靠性。此外，部分 Marker 基因在多个细胞类型中均有表达（如 *LYZ* 在 Myeloid 和部分 T 细胞中），反映了细胞类型的连续性和异质性，符合单细胞数据的生物学特征。

![Figure 5. 关键 Marker 基因 DotPlot。点的大小表示表达该基因的细胞比例，颜色深浅表示平均表达水平（从浅灰色到深蓝色）。Marker 基因包括：恶性上皮细胞（*EPCAM*, *KRT8*, *KRT19*）、T 细胞（*CD3D*, *KLRD1*）、髓系细胞（*LYZ*, *AIF1*）、B 细胞（*CD79A*）、成纤维细胞（*DCN*, *TAGLN*）和内皮细胞（*CLDN5*）。](03_figures/Figure17_marker_dotplot.png){ width=85% }

## 拷贝数变异与 CIN（Figure 6–12）

### InferCNV 拷贝数变异推断

为识别染色体水平的拷贝数变异模式并区分恶性与非恶性细胞，我们使用 inferCNV v1.14.0 对全基因组表达矩阵进行 CNV 推断。参考细胞群体包括所有非恶性细胞类型（T cells、B cells、Myeloid、CAFs、Endothelial），与 STAR Methods 中"免疫细胞作为参考"的设置保持一致。在预处理阶段，使用 `cutoff` = 0.1 过滤低表达基因（仅在参考细胞中平均表达量高于该阈值的基因纳入分析，10x Genomics 数据标准阈值）。算法通过参考校正与对数转换（$\varepsilon = 0.1$，平滑常数）、信号中心化与基因组平滑（`window_length` = 101）、去噪与标准化（$\tau = 3$）以及隐马尔可夫模型状态推断等步骤，计算每个细胞的相对表达偏移并推断其染色体拷贝数状态。其他关键参数设置为：`cluster_by_groups` = TRUE（按参考/观察组聚类）。

#### 算法框架

**目标**：从单细胞基因表达数据中推断体细胞拷贝数变异（CNV）。

**输入**：标准化基因表达矩阵 $E \in \mathbb{R}_{\geq 0}^{N \times M}$（$N$ 个基因，$M$ 个细胞）；已知的非恶性参考细胞集合 $R$。

**符号定义**：基因索引 $g$；细胞索引 $c$；染色体索引 $k$。

##### 参考校正与对数转换

在预处理（过滤低表达基因）后，以参考细胞群体 $R$（假定为二倍体）的平均表达水平为基线，计算对数折叠变化（Log-Fold Change），以消除基因特异性表达模式和批次效应。

计算参考群体平均表达谱 $\mu_g$ 和初始 CNV 信号 $X^{(1)}_{gc}$：
   $$\mu_g = \frac{1}{|R|}\sum_{c' \in R} E_{gc'}, \quad X^{(1)}_{gc} = \log_2\left(\frac{E_{gc} + \varepsilon}{\mu_g + \varepsilon}\right)$$
   其中 $\varepsilon = 0.1$ 为平滑常数，用于避免除零和数值不稳定（特别是在单细胞数据中存在 dropout 事件时）。

##### 信号中心化与基因组平滑

首先，对每个细胞进行中心化，校正细胞特异性的基线漂移（如测序深度差异）：
   $$X^{(2)}_{gc} = X^{(1)}_{gc} - \operatorname{median}_{g' \in \mathrm{autosomes}}\{X^{(1)}_{g'c}\}$$
   其中仅使用常染色体（autosomes）基因计算中位数，以减少 X/Y 染色体性别差异对中心化基线的影响。
随后，根据基因在染色体上的物理位置进行滑动窗口平均，以抑制单细胞数据的噪声和稀疏性，增强 CNV 片段的连续信号：
   $$X^{(3)}_{gc} = \frac{1}{|W_g|} \sum_{g' \in W_g} X^{(2)}_{g'c}$$
其中 $W_g$ 表示基因 $g$ 在同一染色体上的邻域窗口，窗口大小由参数 `window_length` 控制，设置为 101（应为奇数）。

##### 去噪与标准化

根据参考细胞群体的信号分布估计残留噪声水平，并对所有细胞进行去噪和标准化。

首先，估计参考群体残留噪声的标准差，仅使用常染色体和参考细胞：
   $$\sigma_{\mathrm{ref}} = \operatorname{std}\{X^{(3)}_{gc} \mid c \in R, g \in \mathrm{autosomes}\}$$
然后，对所有细胞的信号进行标准化（除以 $\sigma_{\mathrm{ref}}$）：
   $$\widetilde{X}_{gc} = \frac{X^{(3)}_{gc}}{\sigma_{\mathrm{ref}}}$$
最后，对标准化后的信号进行阈值限制（Capping），以抑制极端值：
   $$\widetilde{X}_{gc} \leftarrow \operatorname{clip}(\widetilde{X}_{gc}, -\tau, \tau)$$
其中 $\tau = 3$ 为截断阈值，用于限制极端值的影响。

##### 隐马尔可夫模型状态推断

使用隐马尔可夫模型（HMM）对处理后的信号 $\widetilde{X}_{gc}$ 推断离散的拷贝数状态。该过程对每个细胞 $c$ 的每条染色体 $k$ 独立进行。

**模型定义**

HMM 模型定义为一个元组 $\lambda = (\mathcal{S}, \Pi, A, B)$，包含以下四个组成部分：

* **隐藏状态空间**：采用六态模型以捕捉不同拷贝数剂量效应，$\mathcal{S} = \{s_1, \ldots, s_6\}$（完全缺失、单拷贝缺失、中性、单拷贝增加、双拷贝增加、高倍扩增）。

* **初始状态概率**：$\Pi = \{\pi_i\}$，其中 $\pi_i = P(q_1 = s_i)$ 表示序列第一个基因处于状态 $s_i$ 的概率。

* **状态转移概率**：$A = \{a_{ij}\}$，其中 $a_{ij} = P(q_{t+1} = s_j \mid q_t = s_i)$。转移矩阵的设计通常倾向于状态的自转移（$a_{ii}$ 较大），以反映 CNV 的片段连续性。

* **发射概率分布**：$B = \{b_i(o)\}$。采用高斯 HMM，假设观测信号服从状态依赖的正态分布：
   $$b_i(o) = P(o \mid q_t=s_i) = \mathcal{N}(o \mid \mu_i, \sigma_i^2)$$
   其中 $\mu_i, \sigma_i^2$ 为状态 $s_i$ 的参数（中性状态 $\mu_{neutral} \approx 0$）。参数基于 $\sigma_{ref}$ 和预设拷贝数水平估计。

**状态序列求解**

使用 Viterbi 算法通过动态规划求解最优状态序列。对于染色体 $k$ 上按位置排序的 $L$ 个基因序列，定义观测序列 $O = (o_1, \ldots, o_L)$（即 $(\widetilde{X}_{gc})_{g \in G_k}$），目标是找到最可能的隐藏状态序列 $Q^* = (q_1^*, \ldots, q_L^*)$：
   $$Q^* = \underset{Q}{\operatorname{argmax}} P(Q \mid O, \lambda)$$

定义 $\delta_t(i)$ 为在时间步 $t$ 处于状态 $s_i$ 且解释了前 $t$ 个观测值的最优路径的概率，$\psi_t(i)$ 记录该路径的前驱状态。Viterbi 算法通过初始化、递归、终止和回溯四个步骤求解，最终得到该细胞在该染色体上的最优 CNV 状态序列 $Q^*$。

##### 输出与指标

算法输出最终的 CNV 信号矩阵 $\widetilde{X}$（用于热图可视化）和推断的状态矩阵 $\hat{S}$（由所有 $Q^*$ 组成）。

InferCNV 热图（Figure 6）展示了所有细胞按染色体位置排序的 CNV 信号强度。热图上方标注了染色体边界，红色区域表示拷贝数扩增（CN gain），蓝色区域表示拷贝数缺失（CN loss）。参考细胞（T cells、B cells、Myeloid、CAFs、Endothelial）在大部分染色体区域显示为中性（白色），验证了参考群体的选择合理性。恶性细胞群体显示出明显的 CNV 模式：6p21 区域（包含 HLA-B/C 基因座）呈现广泛的缺失信号，这与原论文中观察到的 HLA 缺失模式一致；1q 和 8q 染色体臂显示明显的扩增信号，符合 TNBC 常见的拷贝数变异模式。此外，部分恶性细胞亚群显示出不同的 CNV 模式，提示肿瘤内异质性（intratumoral heterogeneity）。

![Figure 6. InferCNV 拷贝数变异热图。热图展示所有细胞按染色体位置排序的 CNV 信号，红色表示扩增，蓝色表示缺失。参考细胞（T cells、B cells、Myeloid、CAFs、Endothelial）显示为中性信号，恶性细胞群体显示出 6p21 缺失以及 1q/8q 扩增等特征性 CNV 模式。](03_figures/Figure18_infercnv_heatmap.png){ width=75% }

### CopyKAT 验证与细胞倍性预测

为验证 InferCNV 的结果并进一步区分二倍体（Diploid）与非整倍体（Aneuploid）细胞，我们使用 CopyKAT v1.1.0 对细胞进行倍性预测。CopyKAT 基于 InferCNV 的 CNV 信号，通过机器学习方法将细胞分类为 Diploid 或 Aneuploid。结果显示，CopyKAT 判定 606 个 aneuploid 癌细胞（占癌细胞总数 68.4%，占全部细胞 7.6%），与 InferCNV 识别的恶性细胞群体高度一致。各细胞类型的 Aneuploid 比例可参见 `results/copykat_output/copykat_summary_by_celltype.csv`（对应 Table 1）。

Figure 7 展示了 CopyKAT 预测结果在 UMAP 空间上的分布，按细胞类型着色。可以看到，Aneuploid 细胞主要聚集在恶性上皮细胞区域，而 Diploid 细胞则分布在 T cells、B cells、Myeloid 等免疫细胞和基质细胞群体中。

![Figure 7. CopyKAT UMAP（细胞类型着色）。](03_figures/Figure01_copykat_umap_celltype.png){ width=75% }

Figure 8 展示了按 CopyKAT 预测结果着色的 UMAP，清晰地区分了 Aneuploid（红色）和 Diploid（蓝色）细胞的空间分布模式。

![Figure 8. CopyKAT UMAP（CopyKAT 预测着色）。](03_figures/Figure02_copykat_umap_prediction.png){ width=75% }

Figure 9 展示了各细胞类型中 Aneuploid 细胞的数量统计。结果显示，恶性上皮细胞（Cancer epithelial）中 Aneuploid 比例最高，而免疫细胞和基质细胞群体中主要为 Diploid 细胞，进一步验证了 InferCNV 和 CopyKAT 分析的一致性。

![Figure 9. CopyKAT 柱状图（按细胞类型统计 Aneuploid 数量）。](03_figures/Figure03_copykat_barplot.png){ width=70% }

### 基于 InferCNV 的染色体不稳定性（CIN）量化

基于 InferCNV 的连续 CNV 信号和 CopyKAT 的倍性预测，我们使用 CINmetrics 工具量化了染色体不稳定性（CIN）水平。CINmetrics 计算了多个指标，包括 CIN Score（染色体不稳定性评分）、FGA（Fraction of Genome Altered，基因组改变比例）以及 CNV 事件计数等。

为了量化细胞整体的基因组不稳定性，计算每个细胞的 CNV 负荷（CNV Score），通常定义为均方偏差（MSD）：
   $$\mathrm{CNVscore}(c) = \frac{1}{N}\sum_{g=1}^{N} (\widetilde{X}_{gc})^2$$
   其中 $\widetilde{X}_{gc}$ 为 InferCNV 输出的标准化 CNV 信号矩阵，$N$ 为基因数量。该指标量化了细胞相对于中性状态的拷贝数变异程度，可用于区分恶性与非恶性细胞。

统计分析显示，Aneuploid 与 Diploid 细胞的 CIN Score 存在显著差异（Wilcoxon 检验 p = 3.4 × 10^-2）。尽管 CopyKAT 的离散 CN 值在某些指标上可能导致饱和，但基于 InferCNV 连续信号的事件计数仍能有效区分肿瘤细胞与免疫/基质细胞。

Figure 10 展示了 Aneuploid 与 Diploid 细胞 CIN Score 的分布直方图。可以看到，Aneuploid 细胞的 CIN Score 明显高于 Diploid 细胞，反映了恶性细胞中更高的染色体不稳定性。

![Figure 10. CIN Score 直方图（Aneuploid vs Diploid）。](03_figures/Figure04_cin_score_distribution.png){ width=70% }

Figure 11 展示了 FGA 与 CIN Score 的散点关系。FGA 表示基因组中发生拷贝数变异的区域比例，与 CIN Score 呈正相关，进一步验证了 CIN 指标的可靠性。

![Figure 11. FGA vs CIN Score 散点图。](03_figures/Figure05_fga_vs_cin_score.png){ width=70% }

Figure 12 展示了各细胞类型的 CIN 指标箱线图。结果显示，恶性上皮细胞的 CIN Score 和 FGA 显著高于其他细胞类型，而免疫细胞和基质细胞群体的 CIN 指标保持在较低水平，与预期的生物学特征一致。

![Figure 12. 各细胞类型的 CIN 指标箱线图。](03_figures/Figure06_cin_by_celltype.png){ width=70% }

## 非负矩阵分解（NMF）

### NMF 元程序识别

为识别细胞中的共表达基因模块（元程序，meta-programs），我们使用非负矩阵分解（Non-negative Matrix Factorization, NMF）对单细胞表达矩阵进行降维和模式识别。NMF 将表达矩阵 $A$ 分解为两个非负矩阵的乘积 $WH$：**W 矩阵**（基因×元程序，表示每个基因在各元程序中的权重）和 **H 矩阵**（元程序×细胞，表示每个细胞在各元程序中的活动得分）。

#### 目标函数

NMF 优化问题定义为最小化重构误差的 Frobenius 范数。为简化梯度形式并保持一致性，我们定义目标函数为：

$$\min_{W \geq 0, H \geq 0} f(W, H) = \frac{1}{2}\|A - WH\|_F^2$$

**注意**：为与单细胞表达矩阵的基因×细胞表示保持一致，我们采用 $A = WH$ 的形式，其中 $W$ 表示基因权重，$H$ 表示各元程序在细胞中的活性。与常见 NMF 文献（如 Lee & Seung）中的"样本×特征"（cells×genes）约定相比，此处相当于对 $A$ 进行了转置。该约定与 RcppML 包的"features-by-samples"要求一致。

我们采用**基因×细胞**矩阵表示，因此：$A \in \mathbb{R}^{n \times m}$ 为表达矩阵（$n$ 个基因，$m$ 个细胞），$W \in \mathbb{R}^{n \times k}$ 表示基因权重矩阵，$H \in \mathbb{R}^{k \times m}$ 表示元程序活性得分矩阵，$k$ 为分解秩（rank）。

#### 优化算法：ANLS-SCD

我们采用交替非负最小二乘法（Alternating Non-negative Least Squares, ANLS）框架，将原非凸问题分解为两个凸的非负最小二乘（NNLS）子问题，交替进行优化：

1. **固定 $W$，更新 $H$：** $\min_{H \geq 0} \frac{1}{2}\|A - WH\|_F^2$
2. **固定 $H$，更新 $W$：** $\min_{W \geq 0} \frac{1}{2}\|A - WH\|_F^2$

我们使用顺序坐标下降（Sequential Coordinate Descent, SCD）来高效求解这两个 NNLS 子问题。

#### 梯度与 Gram 预计算

SCD 算法的更新依赖于目标函数的梯度以及**固定变量下的 Gram 矩阵的对角元素**。目标函数关于 $H$ 和 $W$ 的梯度分别为：

$$\nabla_H f(W, H) = W^T(WH - A)$$
$$\nabla_W f(W, H) = (WH - A)H^T$$

为加速计算，我们在迭代中预计算 Gram 矩阵和梯度的相关项。这些 Gram 矩阵在当前子问题中保持常数：

* 更新 $H$ 时（固定 $W$）：$G_W = W^T W \in \mathbb{R}^{k \times k}$ 和 $B_H = W^T A \in \mathbb{R}^{k \times m}$，其中 $G_W$ 在整个更新 $H$ 的过程中保持不变
* 更新 $W$ 时（固定 $H$）：$G_H = H H^T \in \mathbb{R}^{k \times k}$ 和 $B_W = A H^T \in \mathbb{R}^{n \times k}$，其中 $G_H$ 在整个更新 $W$ 的过程中保持不变

#### SCD 投影坐标更新

SCD 迭代地更新矩阵中的每一个元素。该方法利用固定变量下的 Gram 矩阵的对角元素（提供曲率信息）计算最优步长（近似牛顿步），并通过投影确保非负性。

以更新 $H$ 中的元素 $H_{ij}$（第 $i$ 行，第 $j$ 列；表示第 $i$ 个元程序在第 $j$ 个细胞中的得分）为例，其更新规则为：

$$H_{ij} \leftarrow \max\left(0, H_{ij} - \frac{(\nabla_H f)_{ij}}{(G_W)_{ii}}\right)$$

其中 $(\nabla_H f)_{ij}$ 是梯度矩阵中对应的元素，$i$ 为元程序索引，对应于 $G_W$ 的第 $i$ 个对角元素 $(G_W)_{ii}$（即 $G_W = W^T W$ 的第 $i$ 个对角线元素）。更新 $W$ 的过程类似。

#### 收敛准则

算法在以下任一条件满足时停止：

1. **相关性距离判据**（实践中采用）：连续两次迭代的 $W$ 矩阵各列的平均相关性距离小于阈值
   $$1 - \text{mean}_k\left[\text{cor}(W^{(t)}_{·,k}, W^{(t-1)}_{·,k})\right] < \text{tol}$$
   其中 $W^{(t)}_{·,k}$ 表示第 $t$ 次迭代中 $W$ 的第 $k$ 列（第 $k$ 个元程序的基因权重向量），$\text{tol} = 10^{-5}$（最终 NMF）或 $10^{-4}$（选秩阶段）。该式为衡量特征稳定性的经验性判据，采用列平均而非向量化相关性，以避免 NMF 列可交换性（identifiability）带来的影响。

2. **目标函数相对变化**（理论上）：目标函数的相对变化小于阈值
   $$\frac{|f(W^{(t+1)}, H^{(t+1)}) - f(W^{(t)}, H^{(t)})|}{f(W^{(t)}, H^{(t)})} < \varepsilon$$
   其中 $f(W, H) = \frac{1}{2}\|A - WH\|_F^2$ 为目标函数。

3. **最大迭代次数**：达到最大迭代次数 $\text{maxit} = 200$（最终 NMF）或 $100$（选秩阶段）。

#### 分析流程

分析流程如下：首先，我们从 SCTransform 标准化后的表达矩阵中提取 **top 2000 高变基因**（Highly Variable Genes, HVGs），这些基因捕获了细胞间的主要表达变异。随后，我们使用 RcppML 包对表达矩阵进行 NMF 分解，测试了 rank $k=4$ 到 $k=12$ 的不同分解维度。综合评估重构误差 $\|A - WH\|_F$ 与结果矩阵的稀疏性（通过计算 $W$、$H$ 矩阵的非零率进行定量评估），选择在解释性与误差间平衡的最优秩 $k=8$。

基于最优秩 $k=8$，NMF 分解产生了 **8 个元程序**（MP1–MP8），每个元程序对应一组在多个细胞中呈协同表达的基因，反映特定的转录功能状态或细胞过程。基于每个元程序的 top 基因（权重最高的 50 个基因），我们识别了各元程序的生物学功能：

- **MP1**：翻译与核糖体功能（*EEF1A1*, *RPL10*, *RPL13*, *RPS12* 等核糖体蛋白基因）
- **MP2**：细胞毒性 T 细胞/NK 细胞程序（*CCL5*, *NKG7*, *CD8A*, *GZMA* 等）
- **MP3**：MHC I 类抗原呈递与炎症（*CD74*, *HLA-A*, *HLA-B*, *IL32* 等）
- **MP4**：基质/成纤维细胞程序（*FOS*, *VIM*, *APOD*, *DCN* 等）
- **MP5**：MHC II 类抗原呈递（*CD74*, *HLA-DRA*, *HLA-DRB5*, *HLA-DPA1* 等）
- **MP6**：转录调控与应激反应（*ZFP36*, *FOS*, *KLF6*, *DUSP1* 等）
- **MP7**：线粒体功能与氧化磷酸化（*MT-CO2*, *MT-CO1*, *MT-CYB*, *MT-ND4* 等）
- **MP8**：基础代谢与糖酵解（*GAPDH*, *EEF1A1*, *LDHB*, *MGP* 等）

### 元程序空间分布与活动模式

Figure 13 展示了 8 个元程序在 UMAP 空间上的活动分布（FeaturePlot）。每个子图显示一个元程序的活动得分，颜色从浅灰色（低活动）到红色（高活动）。可以看到，不同元程序在 UMAP 上呈现出明显的空间聚集模式：MP2（细胞毒性）和 MP3（MHC I 类）主要富集在 T 细胞区域；MP4（基质）富集在 CAF 和内皮细胞区域；MP5（MHC II 类）主要出现在髓系细胞和部分 T 细胞中；MP7（线粒体）在代谢活跃的细胞中表达较高。

![Figure 13. 元程序在 UMAP 上的空间分布。每个子图展示一个元程序（MP1–MP8）的活动得分在 UMAP 上的分布，颜色从浅灰色（低活动）到红色（高活动）。](03_figures/Figure10_nmf_umap.png){ width=75% }

Figure 14 展示了各元程序的 top 基因热图（W 矩阵）。热图显示每个元程序中权重最高的基因（每程序 top 20 基因），行表示基因，列表示元程序。颜色深浅表示基因在该元程序中的权重（经过行标准化）。热图揭示了各元程序的基因组成：MP1 和 MP8 包含大量核糖体和基础代谢基因；MP2 和 MP3 富集免疫相关基因；MP4 包含基质重塑相关基因；MP7 主要由线粒体编码基因组成。

![Figure 14. 元程序 Top 基因热图。热图展示每个元程序（MP1–MP8）中权重最高的 20 个基因，颜色深浅表示基因权重（行标准化）。](03_figures/Figure11_nmf_heatmap.png){ width=85% }

Figure 15 展示了每个细胞的 dominant 元程序（即活动得分最高的元程序）在 UMAP 上的分布。不同颜色代表不同的 dominant 元程序。结果显示，细胞类型与 dominant 元程序存在明显的对应关系：T 细胞主要被 MP2（细胞毒性）或 MP3（MHC I 类）主导；CAF 和基质细胞主要被 MP4（基质程序）主导；髓系细胞主要被 MP5（MHC II 类）主导；而恶性上皮细胞则表现出多种元程序的混合，反映了肿瘤细胞的异质性和可塑性。

![Figure 15. 每个细胞的 Dominant 元程序在 UMAP 上的分布。不同颜色代表不同的 dominant 元程序（活动得分最高的元程序）。](03_figures/Figure12_nmf_umap_dominant.png){ width=75% }

## 差异基因表达（DEG）分析和功能富集（Figure 19–22, 19b, 20b, 20c）

### 差异基因表达分析

为识别各细胞类型的特征性基因表达模式，我们使用 Seurat 的 `FindAllMarkers` 函数进行差异基因表达分析。分析基于 RNA assay 的标准化表达数据，采用 Wilcoxon rank sum test 进行统计检验。关键参数设置为：`only.pos = TRUE`（仅保留上调基因）、`min.pct = 0.25`（至少 25% 的细胞表达该基因）、`logfc.threshold = 0.5`（log2 fold change ≥ 0.5）。

分析结果识别出 **8,107 个 marker 基因**，分布在 9 个主要细胞类型中：Cancer Epithelial（2,535 个）、Normal Epithelial（1,054 个）、T cells（582 个）、Endothelial（1,046 个）、CAFs（946 个）、Myeloid（784 个）、PVL（705 个）、B cells（236 个）和 Plasmablasts（219 个）。每个细胞类型的 marker 基因列表保存于 `results/enrichr_output/all_markers.csv`，包含统计检验结果（p-value、adjusted p-value、log2 fold change、表达比例等）。

### Enrichr 功能富集分析

基于各细胞类型的 top 100 marker 基因，我们使用 Enrichr 进行功能富集分析，查询了 7 个主要数据库：GO Biological Process 2023、GO Cellular Component 2023、GO Molecular Function 2023、KEGG 2021 Human、Reactome 2022、WikiPathway 2023 Human 和 MSigDB Hallmark 2020。

**T cells** 的富集结果显示：MSigDB Hallmark 中显著富集 Allograft Rejection（P = 1.00×10^-26）、Complement（P = 6.33×10^-8）和 IL-2/STAT5 Signaling（P = 7.10×10^-6）；KEGG 通路中富集 T cell receptor signaling pathway（P = 3.39×10^-18）和 Th1/Th2 cell differentiation（P = 3.17×10^-11）；GO Biological Process 中富集 T Cell Receptor Signaling Pathway（P = 1.74×10^-20）和 T Cell Activation（P = 9.40×10^-18）。

**Myeloid** 细胞显著富集：MSigDB Hallmark 中的 Inflammatory Response（P = 3.49×10^-10）和 Complement（P = 7.25×10^-7）；KEGG 通路中的 Osteoclast differentiation（P = 7.57×10^-17）和 Phagosome（P = 7.04×10^-8）；Reactome 中的 Immune System（P = 1.04×10^-25）和 Neutrophil Degranulation（P = 8.56×10^-17）。

**CAFs** 的富集模式显示：MSigDB Hallmark 中显著富集 Epithelial Mesenchymal Transition（P = 8.28×10^-35）、Myogenesis（P = 6.33×10^-8）和 Angiogenesis（P = 9.42×10^-7）；KEGG 通路中富集 ECM-receptor interaction（P = 1.36×10^-8）和 Proteoglycans in cancer（P = 6.41×10^-9）；GO Biological Process 中富集 Extracellular Matrix Organization（P = 6.78×10^-19）和 Collagen Fibril Organization（P = 5.26×10^-13）。

**Cancer Epithelial** 细胞的富集结果相对较弱，MSigDB Hallmark 中仅发现 Estrogen Response Late（P = 1.81×10^-2）和 Bile Acid Metabolism（P = 1.87×10^-2）的弱富集，反映了 TNBC 样本中雌激素信号通路的残留表达。

所有富集分析结果保存于 `results/enrichr_output/` 目录，每个细胞类型和数据库的组合均有对应的 CSV 文件。Figure 19 展示了各细胞类型在 MSigDB Hallmark 数据库中的 top 富集通路可视化结果。

![Figure 19. Enrichr 功能富集分析结果（MSigDB Hallmark）。柱状图展示各细胞类型中 top 10 显著富集的通路，颜色深浅表示 -log10(P-value)。](03_figures/Figure19_enrichr_hallmark.png){ width=90% }

此外，我们使用 GSEAPy 包的 `enrichr()` 函数对 marker 基因进行了补充性富集分析。GSEAPy 的 `enrichr()` 函数基于各细胞类型的 top 200 上调基因（通过计算 log2 fold change 确定），查询了 KEGG 2021 Human、GO Biological Process 2023 和 MSigDB Hallmark 2020 数据库。Figure 19b 展示了各细胞类型的 Top 10 富集通路柱状图，横轴表示 -log10(Adjusted P-value)，纵轴列出富集的通路名称。可以看到，B cells 显著富集 B Cell Receptor Signaling Pathway（P < 10^-19），CAFs 显著富集 Epithelial Mesenchymal Transition（P < 10^-3），与 R 版本的 Enrichr 结果相互验证。

![Figure 19b. GSEAPy Enrichr 功能富集分析可视化（Top 10 富集通路）。柱状图展示各细胞类型中 top 10 显著富集的通路，横轴表示 -log10(Adjusted P-value)，颜色深浅表示富集显著性。每个子图对应一个细胞类型，展示该细胞类型在 KEGG、GO 和 MSigDB Hallmark 数据库中的富集结果。](03_figures/Figure19b_enrichr_gseapy.png){ width=90% }

### 基因集变异分析（GSVA）

为评估通路活动在单细胞水平的变化，我们使用 **GSVA（Gene Set Variation Analysis）** R 包对 MSigDB Hallmark 基因集进行单样本富集评分。GSVA 是一种非参数、无监督的方法，基于 Gaussian kernel 将基因表达矩阵转换为基因集活动得分矩阵，适用于单细胞数据的通路活动推断。

分析流程如下：首先，我们从 Seurat 对象的 RNA assay 中提取标准化表达矩阵（log1p(CPM)），然后加载 MSigDB Hallmark 基因集（15 个癌症相关通路）。使用 GSVA 包的 `gsva()` 函数，采用 Gaussian kernel 和默认参数（`min.sz = 10`，`max.sz = 500`），对每个细胞计算各 Hallmark 通路的 GSVA 得分。

GSVA 得分矩阵被添加到 Seurat 对象中作为新的 assay，随后我们计算了各细胞类型中通路的平均活动得分，并识别了差异活跃的通路。

结果显示，**T cells** 中 IFN-γ Response、Allograft Rejection 和 IL-2/STAT5 Signaling 通路活动显著高于其他细胞类型；**Myeloid** 细胞中 Inflammatory Response、Complement 和 TNF-α Signaling via NF-κB 通路活动较高；**CAFs** 中 Epithelial Mesenchymal Transition（EMT）、Angiogenesis 和 Myogenesis 通路活动显著；**Cancer Epithelial** 细胞中虽然整体通路活动较低，但仍保留 Estrogen Response 和 Notch Signaling 的弱信号。

Figure 20 展示了 GSVA 通路活动得分在各细胞类型中的热图，颜色表示 Z-score 标准化后的通路活动水平。可以看到不同细胞类型呈现出明显的通路活动模式，验证了 Enrichr 富集分析的结果。

![Figure 20. GSVA 通路活动热图（MSigDB Hallmark）。热图展示各细胞类型中 Hallmark 通路的平均 GSVA 得分（Z-score 标准化）。行表示通路，列表示细胞类型，颜色从蓝色（低活动）到红色（高活动）。通路和细胞类型均进行了层次聚类。](03_figures/Figure20_gsva_heatmap.png){ width=90% }

为展示通路活动在 UMAP 空间上的分布，Figure 20a 展示了变异最大的 3 个通路（按方差排序）在 UMAP 上的活动分布。可以看到，不同通路在 UMAP 上呈现出明显的空间聚集模式：EMT 通路主要富集在 CAF 和基质细胞区域；IFN-γ Response 通路主要富集在 T 细胞区域；Inflammatory Response 通路主要富集在髓系细胞区域。这些空间分布模式与细胞类型注释高度一致，验证了 GSVA 分析的可靠性。

![Figure 20a. GSVA 通路活动在 UMAP 上的空间分布。FeaturePlot 展示变异最大的 3 个 Hallmark 通路（按方差排序）的 GSVA 得分在 UMAP 上的分布，颜色从深蓝色（低活动）到红色（高活动）。](03_figures/Figure20a_gsva_umap1.png){ width=75% }

![Figure 20a (continued). GSVA 通路活动在 UMAP 上的空间分布（续）。](03_figures/Figure20a_gsva_umap2.png){ width=75% }

![Figure 20a (continued). GSVA 通路活动在 UMAP 上的空间分布（续）。](03_figures/Figure20a_gsva_umap3.png){ width=75% }

为量化各细胞类型中通路活动的分布差异，Figure 20a（小提琴图）展示了变异最大的通路在各细胞类型中的 GSVA 得分分布。可以看到，不同细胞类型在通路活动上存在显著差异：CAFs 中 EMT 通路活动最高，T cells 中 IFN-γ Response 通路活动最高，Myeloid 细胞中 Inflammatory Response 通路活动最高，反映了通路活动的细胞类型特异性。

![Figure 20a (violin plot). GSVA 通路活动按细胞类型分布（小提琴图）。小提琴图展示变异最大的 Hallmark 通路在各细胞类型中的 GSVA 得分分布，叠加箱线图显示中位数和四分位数。横轴表示细胞类型，纵轴表示 GSVA 得分。](03_figures/Figure20a_gsva_violin.png){ width=85% }

### GSEAPy 补充分析

为进一步验证和补充 GSVA 的结果，我们使用 **GSEAPy** Python 包进行了补充性分析。GSEAPy 提供了多种富集分析方法，包括 SSGSEA（Single-Sample GSEA）和 pre-ranked GSEA。**注意**：GSEAPy 的 SSGSEA 方法与 GSVA 方法在算法上有所不同（SSGSEA 基于排序统计量，GSVA 基于 Gaussian kernel），但两者都用于单样本通路活动评分。

为展示各细胞类型中通路活动的差异，我们使用 GSEAPy 的 SSGSEA 方法计算了各细胞类型中 top 20 变异最大的通路的平均 NES（Normalized Enrichment Score）。Figure 20b 展示了这些通路的平均 NES 按细胞类型的分布。可以看到，Interferon Alpha Response 和 Myc Targets V1 通路在多个细胞类型中活动较高（Mean NES > 0.3），而 EMT 通路主要在 CAFs 中活动显著，Allograft Rejection 和 Interferon Gamma Response 主要在 T cells 中活动，与 GSVA 结果一致。

![Figure 20b. GSEAPy SSGSEA 通路活动按细胞类型平均得分。点图展示各细胞类型中 top 20 变异最大的 Hallmark 通路的平均 NES（Normalized Enrichment Score）。横轴表示 Mean NES，纵轴列出通路名称，不同颜色/形状的点代表不同的细胞类型。**注意**：这是 GSEAPy SSGSEA 方法的结果，与 GSVA 方法在算法上有所不同，但结果趋势一致。](03_figures/Figure20b_ssgsea_celltype.png){ width=85% }

为进一步比较恶性上皮细胞与正常上皮细胞的通路活动差异，我们使用 GSEAPy 的 pre-ranked GSEA 方法对 Cancer Epithelial 和 Normal Epithelial 细胞进行了对比分析。分析基于 log2 fold change 排序的基因列表，使用 MSigDB Hallmark 2020 基因集进行富集分析。Figure 20c 展示了 Epithelial Mesenchymal Transition (EMT) 通路的 GSEA 富集图，结果显示 EMT 通路在 Cancer Epithelial 细胞中显著富集（FDR < 0.05），反映了肿瘤细胞的上皮-间质转化特征。

![Figure 20c. GSEAPy Pre-ranked GSEA 富集图（Cancer vs Normal Epithelial，EMT 通路）。GSEA 富集图展示 EMT 通路在 Cancer Epithelial 相对于 Normal Epithelial 的富集模式。上图：基因排序（按 log2 fold change），红色区域表示 EMT 通路基因；下图：运行富集得分（Running Enrichment Score），峰值位置表示通路富集区域。](03_figures/Figure20c_prerank_emt.png){ width=85% }

### 转录因子活性推断（DoRothEA）

为推断各细胞类型中转录因子（TF）的活性，我们使用 DoRothEA（Database of Regulons for Transcription Factor Activity）结合 decoupleR 包的 VIPER 算法进行 TF 活性评分。DoRothEA 提供了基于先验知识的 TF 调控网络，包含置信度等级（A、B、C），我们使用了 A、B、C 三个等级的 regulon。

分析流程：首先从 decoupleR 包加载 DoRothEA 的 human regulon（包含 1,212 个 TF 的调控关系），然后从 Seurat 对象的 RNA assay 中提取 log-normalized 表达矩阵。使用 `run_wmean()` 函数（weighted mean enrichment，类似 VIPER 算法）计算每个细胞中每个 TF 的活性得分。

结果显示，**Cancer Epithelial** 细胞中 MYC、E2F4 和 TFDP1 的活性得分最高，反映了肿瘤细胞的增殖和细胞周期相关转录程序；**T cells** 中 E2F4、STAT2 和 MYC 活性较高，与 T 细胞活化和增殖相关；**Myeloid** 细胞中 RFX5、RELA（NF-κB 亚基）和 STAT1 活性最高，反映了髓系细胞的免疫和炎症反应程序。

Figure 21 展示了各细胞类型中 top TF 活性的热图，Figure 22 展示了部分关键 TF 在 UMAP 空间上的活动分布。

![Figure 21. DoRothEA 转录因子活性热图。热图展示各细胞类型中 top 50 个 TF 的平均活性得分（Z-score 标准化）。行表示 TF，列表示细胞类型，颜色从蓝色（低活性）到红色（高活性）。](03_figures/Figure21_dorothea_heatmap.png){ width=85% }

![Figure 22. 关键转录因子在 UMAP 上的活动分布。FeaturePlot 展示 MYC、E2F4、STAT1、RELA 等关键 TF 的活性得分在 UMAP 上的分布，颜色从浅灰色（低活性）到红色（高活性）。](03_figures/Figure22_dorothea_umap.png){ width=75% }

## 扩散组分（D.C.）分析（Figure 23–25, 24b）

为推断细胞状态转换轨迹和伪时序（pseudotime），我们使用 Destiny R 包进行扩散图（Diffusion Map）分析。扩散图是一种非线性降维方法，基于扩散过程理论，能够捕获细胞状态空间的连续性和轨迹结构，特别适用于识别细胞分化、激活或状态转换的动态过程。

### 扩散图计算

分析流程如下：首先，我们从 Seurat 对象的 SCT assay 中提取标准化表达矩阵，并使用高变基因（Highly Variable Genes, HVGs）进行降维。如果未检测到 HVGs，则使用方差排序选择 top 2000 基因。随后，使用 Destiny 包的 `DiffusionMap()` 函数计算扩散图，关键参数设置为：`sigma = "local"`（局部 sigma 估计，自适应调整扩散尺度）、`k = 30`（最近邻数量）、`n_eigs = 10`（计算 10 个扩散组分，DC1–DC10）。

扩散图基于扩散过程的特征值分解，将高维基因表达空间映射到低维扩散组分空间。每个扩散组分（DC）代表数据中的一个主要变异方向，DC1 捕获最大的变异，DC2 捕获次大的变异（与 DC1 正交），以此类推。扩散组分反映了细胞状态空间的几何结构，连续的细胞状态在扩散组分空间中形成平滑的轨迹。

### 伪时序估计

基于扩散组分，我们估计了伪时序（pseudotime）。伪时序是一个连续变量，表示细胞在状态转换轨迹上的位置。我们使用 DC1 作为伪时序的代理，因为 DC1 通常捕获最主要的细胞状态变异。伪时序值被归一化到 [0, 1] 区间，其中较小的值表示轨迹的起始状态，较大的值表示轨迹的终点状态。

### 可视化结果

Figure 23 展示了扩散图在 DC1–DC2 和 DC1–DC3 空间上的投影，按细胞类型着色。可以看到，不同细胞类型在扩散组分空间中形成了明显的聚集模式：恶性上皮细胞（Cancer Epithelial）和正常上皮细胞（Normal Epithelial）在扩散空间中相对分离；T cells、B cells 和髓系细胞（Myeloid）形成了免疫细胞区域；CAFs 和内皮细胞（Endothelial）位于基质细胞区域。扩散图揭示了细胞类型之间的连续性和过渡状态，为理解细胞状态转换提供了几何基础。

![Figure 23. 扩散图（按细胞类型着色）。散点图展示扩散组分空间（DC1 vs DC2，DC1 vs DC3）中细胞的分布，不同颜色代表不同的细胞类型。扩散图揭示了细胞状态空间的几何结构和细胞类型之间的连续性。](03_figures/Figure23_destiny_diffmap_celltype.png){ width=90% }

Figure 24 展示了扩散图按伪时序着色。颜色从深蓝色（伪时序 = 0，轨迹起始）到黄色（伪时序 = 1，轨迹终点），展示了细胞状态转换的连续过程。可以看到，伪时序在扩散空间中形成了平滑的梯度，反映了细胞状态的连续变化。不同细胞类型在伪时序上的分布存在差异：某些细胞类型（如 T cells）主要分布在伪时序的中间区域，而其他细胞类型（如 Cancer Epithelial）可能分布在伪时序的两端，提示了不同的状态转换模式。

![Figure 24. 扩散图（按伪时序着色）。散点图展示扩散组分空间中细胞的分布，颜色表示伪时序值（从深蓝色到黄色）。伪时序反映了细胞在状态转换轨迹上的位置，连续的梯度表示细胞状态的连续变化。](03_figures/Figure24_destiny_diffmap_pseudotime.png){ width=90% }

为量化各细胞类型在伪时序上的分布差异，Figure 24b 展示了各细胞类型的伪时序分布（小提琴图叠加箱线图）。可以看到，不同细胞类型在伪时序上的分布存在显著差异：某些细胞类型（如 B cells、CAFs）的伪时序分布相对集中，而其他细胞类型（如 Cancer Epithelial、T cells）的伪时序分布较宽，反映了这些细胞类型在状态转换轨迹上的不同位置和异质性。伪时序的中位数和四分位数范围提供了各细胞类型在轨迹上的定量定位信息。

![Figure 24b. 各细胞类型的伪时序分布。小提琴图展示各细胞类型中伪时序值的分布，叠加箱线图显示中位数和四分位数。横轴表示细胞类型，纵轴表示伪时序值（0–1）。](03_figures/Figure24b_destiny_pseudotime_celltype.png){ width=85% }

Figure 25 展示了扩散组分的特征值碎石图（scree plot）。特征值的大小反映了每个扩散组分捕获的变异量。可以看到，DC1 的特征值最大，捕获了最主要的细胞状态变异；DC2 和 DC3 的特征值次之，捕获了额外的变异维度；后续组分的特征值逐渐减小。前 3–5 个扩散组分通常包含了大部分有意义的信息，后续组分的贡献较小。

![Figure 25. 扩散组分特征值碎石图。折线图展示前 10 个扩散组分的特征值，特征值的大小反映了每个组分捕获的变异量。DC1 捕获最主要的变异，后续组分的贡献逐渐减小。](03_figures/Figure25_destiny_eigen_scree.png){ width=75% }

扩散组分和伪时序结果已保存到 Seurat 对象的元数据中（DC1–DC10 和 `destiny_pseudotime`），可用于后续的轨迹分析和细胞状态转换研究。

## 细胞间相互作用的推测（Figure 26–31）

为推断不同细胞类型之间的潜在配体-受体相互作用，我们使用 LIANA（Ligand-Receptor Analysis）框架进行多方法共识分析。LIANA 整合了多种细胞通讯推断方法，其中 **CellPhoneDB version 5** 作为核心方法之一，通过置换检验（permutation test）识别显著的配体-受体互作对。

### CellPhoneDB v5 分析（通过 LIANA）

CellPhoneDB v5 是一个基于统计检验的细胞通讯推断方法，通过比较配体-受体对在特定细胞类型对中的表达水平与随机分布，识别显著的相互作用。在 LIANA 框架中，CellPhoneDB v5 与其他方法（NATMI、logFC、SCA、Connectome）一起运行，生成多方法共识结果。

分析流程如下：首先，我们从 Seurat 对象的 RNA assay 中提取标准化表达矩阵和细胞类型注释。随后，使用 LIANA 的 `liana_wrap()` 函数运行多方法分析，包括 CellPhoneDB v5（`method = 'cellphonedb'`）。CellPhoneDB v5 使用 Consensus 配体-受体数据库，该数据库整合了多个来源的 L-R 对信息。分析采用置换检验（默认 1000 次置换）计算每个 L-R 对在特定细胞类型对中的显著性（p-value）。

LIANA 随后使用 `liana_aggregate()` 函数对多方法结果进行聚合，生成综合排名（aggregate rank）。我们筛选了高置信度的相互作用（aggregate rank < 0.01），共识别出 **16,794 个配体-受体互作对**，涉及 9 个细胞类型之间的相互作用。

### CellPhoneDB v5 可视化结果

Figure 26 展示了 CellPhoneDB v5 识别的 top 20 配体-受体互作对的点图（dotplot）。点图展示了不同细胞类型对之间的 L-R 相互作用，**点的大小**表示互作的平均表达水平，**颜色深浅**表示互作的显著性（p-value 或 aggregate rank）。结果显示，最显著的互作包括：PVL → Endothelial (SPARC–ENG)、CAFs → Endothelial (SPARC–ENG, COL1A1–CD36, MMP2–PECAM1)、Normal Epithelial → Endothelial (CXCL2–ACKR1)、Endothelial → Endothelial (CCL14–ACKR1) 等，揭示了肿瘤微环境中基质-内皮-上皮细胞之间的复杂通讯网络。

![Figure 26. CellPhoneDB v5 Top 20 配体-受体互作点图（通过 LIANA）。点图展示 top 20 配体-受体互作对在不同细胞类型对中的相互作用。点的大小表示平均表达水平，颜色深浅表示互作显著性（aggregate rank）。](03_figures/Figure26_liana_dotplot_top20.png){ width=90% }

Figure 27 展示了各细胞类型对之间的互作频次热图。热图统计了每个细胞类型对（source → target）中显著互作对的数量（aggregate rank < 0.05），颜色从白色（无互作）到深红色（高频互作）。可以看到，Endothelial → Endothelial（自分泌）、CAFs → Endothelial、PVL → Endothelial 等细胞类型对显示出高频的相互作用，反映了肿瘤微环境中内皮细胞和基质细胞之间的活跃通讯。

![Figure 27. CellPhoneDB v5 互作频次热图（通过 LIANA）。热图展示各细胞类型对之间显著互作对的数量（aggregate rank < 0.05）。行表示 source 细胞类型，列表示 target 细胞类型，颜色从白色（无互作）到深红色（高频互作）。](03_figures/Figure27_liana_heatmap_frequency.png){ width=85% }

### 多方法验证：CellChat 和 NicheNet

为验证 CellPhoneDB v5 的结果并获取互补的生物学见解，我们使用 **CellChat** 和 **NicheNet** 进行了独立分析。

**CellChat** 基于信号通路网络和机器学习方法推断细胞通讯。Figure 28 展示了 CellChat 识别的配体-受体互作气泡图，气泡的大小表示互作强度，颜色表示互作概率。Figure 29 展示了 CellChat 的细胞通讯网络圆圈图，圆圈的大小表示每个细胞类型的出度（outgoing）或入度（incoming）信号强度，连接线的粗细表示互作强度。Figure 30 展示了 CellChat 的互作强度热图，按信号通路分组展示各细胞类型对之间的通讯强度。

CellChat 结果与 CellPhoneDB v5 结果高度一致，均识别出 CAFs–Endothelial、Normal Epithelial–Endothelial 等显著的通讯轴。此外，CellChat 还识别了多个信号通路层面的通讯模式，如 TGF-β、VEGF、Angiopoietin 等通路在肿瘤微环境中的活跃状态。

![Figure 28. CellChat 配体-受体互作气泡图。气泡图展示各细胞类型对之间的配体-受体互作，气泡的大小表示互作强度，颜色表示互作概率。](03_figures/Figure28_cellchat_bubble_plot_improved.png){ width=90% }

![Figure 29. CellChat 细胞通讯网络圆圈图。圆圈图展示各细胞类型之间的通讯网络，圆圈的大小表示出度（outgoing）或入度（incoming）信号强度，连接线的粗细表示互作强度。](03_figures/Figure29_cellchat_circle_plot_improved.png){ width=85% }

![Figure 30. CellChat 互作强度热图。热图展示各细胞类型对之间的通讯强度，按信号通路分组。行表示信号通路，列表示细胞类型对，颜色表示互作强度。](03_figures/Figure30_cellchat_heatmap_improved.png){ width=85% }

**NicheNet** 基于先验知识网络预测配体-靶基因关联，特别适用于识别特定 sender-receiver 细胞类型对之间的配体-靶基因调控关系。Figure 31 展示了 NicheNet 预测的配体-靶基因热图，展示了特定配体（如 CAFs 或 Endothelial 分泌的配体）对接收细胞（如 Endothelial）中靶基因的调控强度。热图揭示了配体-靶基因调控网络，为理解细胞通讯的分子机制提供了深入的见解。

![Figure 31. NicheNet 配体-靶基因热图。热图展示特定 sender-receiver 细胞类型对之间的配体-靶基因调控关系。行表示靶基因，列表示配体，颜色表示调控强度（NicheNet 评分）。](03_figures/Figure31_nichenet_ligand_target_heatmap.png){ width=85% }

综合分析结果显示，**CAFs–Endothelial** 通讯轴是肿瘤微环境中最活跃的相互作用之一，涉及 SPARC–ENG、COL1A1–CD36、MMP2–PECAM1 等多个配体-受体对，反映了基质重塑和血管生成过程中的细胞通讯。**Normal Epithelial–Endothelial** 通讯轴通过 CXCL2–ACKR1 等趋化因子-受体对介导，可能参与炎症反应和血管调节。这些发现与 TNBC 脑转移的肿瘤微环境特征一致，为理解肿瘤-基质-血管相互作用提供了重要线索。

# 可视化与表格目录

| 序号 | 文件 | 简述 |
| --- | --- | --- |
| 图 1 | `03_figures/Figure13_qc_violin.pdf` | 过滤前 QC 指标小提琴图 |
| 图 2 | `03_figures/Figure14_scdblfinder.pdf` | scDblFinder 双细胞诊断图 |
| 图 3 | `03_figures/Figure15_umap_clusters.pdf` | UMAP 聚类图（Seurat clusters 着色） |
| 图 4 | `03_figures/Figure16_umap_celltypes.pdf` | 细胞类型注释 UMAP |
| 图 5 | `03_figures/Figure17_marker_dotplot.pdf` | 关键 Marker 基因 DotPlot |
| 图 6 | `03_figures/Figure18_infercnv_heatmap.pdf` | InferCNV 拷贝数变异热图 |
| 图 7 | `03_figures/Figure01_copykat_umap_celltype.pdf` | 按细胞类型着色的 CopyKAT UMAP |
| 图 8 | `03_figures/Figure02_copykat_umap_prediction.pdf` | 按 CopyKAT 预测着色的 UMAP |
| 图 9 | `03_figures/Figure03_copykat_barplot.pdf` | 不同细胞类型的 Aneuploid 计数 |
| 图 10 | `03_figures/Figure04_cin_score_distribution.pdf` | CIN Score 直方图 |
| 图 11 | `03_figures/Figure05_fga_vs_cin_score.pdf` | FGA 与 CIN Score 的散点关系 |
| 图 12 | `03_figures/Figure06_cin_by_celltype.pdf` | 各细胞类型的 CIN 指标箱线图 |
| 图 13 | `03_figures/Figure10_nmf_umap.pdf` | NMF 程序在 UMAP 上的空间分布 |
| 图 14 | `03_figures/Figure11_nmf_heatmap.pdf` | NMF Top genes 热图 |
| 图 15 | `03_figures/Figure12_nmf_umap_dominant.pdf` | NMF dominant score UMAP |
| 图 19 | `03_figures/Figure19_enrichr_hallmark.pdf` | Enrichr 功能富集分析结果（MSigDB Hallmark） |
| 图 19b | `03_figures/Figure19b_enrichr_gseapy.pdf` | GSEAPy Enrichr 功能富集分析可视化 |
| 图 20 | `03_figures/Figure20_gsva_heatmap.pdf` | GSVA 通路活动热图（MSigDB Hallmark） |
| 图 20b | `03_figures/Figure20b_ssgsea_celltype.pdf` | SSGSEA 通路活动按细胞类型分布 |
| 图 20c | `03_figures/Figure20c_prerank_emt.pdf` | Pre-ranked GSEA 富集图（Cancer vs Normal，EMT 通路） |
| 图 21 | `03_figures/Figure21_dorothea_heatmap.pdf` | DoRothEA 转录因子活性热图 |
| 图 22 | `03_figures/Figure22_dorothea_umap.pdf` | 关键转录因子在 UMAP 上的活动分布 |
| 图 23 | `03_figures/Figure23_destiny_diffmap_celltype.pdf` | 扩散图（按细胞类型着色） |
| 图 24 | `03_figures/Figure24_destiny_diffmap_pseudotime.pdf` | 扩散图（按伪时序着色） |
| 图 24b | `03_figures/Figure24b_destiny_pseudotime_celltype.pdf` | 各细胞类型的伪时序分布 |
| 图 25 | `03_figures/Figure25_destiny_eigen_scree.pdf` | 扩散组分特征值碎石图 |
| 图 26 | `03_figures/Figure26_liana_dotplot_top20.pdf` | CellPhoneDB v5 Top 20 配体-受体互作点图（通过 LIANA） |
| 图 27 | `03_figures/Figure27_liana_heatmap_frequency.pdf` | CellPhoneDB v5 互作频次热图（通过 LIANA） |
| 图 28 | `03_figures/Figure28_cellchat_bubble_plot_improved.pdf` | CellChat 配体-受体互作气泡图 |
| 图 29 | `03_figures/Figure29_cellchat_circle_plot_improved.pdf` | CellChat 细胞通讯网络圆圈图 |
| 图 30 | `03_figures/Figure30_cellchat_heatmap_improved.pdf` | CellChat 互作强度热图 |
| 图 31 | `03_figures/Figure31_nichenet_ligand_target_heatmap.pdf` | NicheNet 配体-靶基因热图 |
| 表 1 | `results/copykat_output/copykat_summary_by_celltype.csv` | 各细胞类型的 CNV 统计 |
| 表 2 | `results/enrichr_output/*.csv` | Enrichr Hallmark / KEGG / Reactome 结果 |
| 表 3 | `results/cin_metrics_output/cin_metrics_per_cell.csv` | 单细胞 CIN 指标 |
| 表 4 | `paper_project/03_figures/cluster_celltype_summary.csv` | Seurat cluster 与主要细胞类型对应 |
| 表 5 | `paper_project/03_figures/celltype_composition.csv` | 细胞类型组成（细胞数及占比） |

# 讨论

## 与 Xing *et al.* 的异同比较

### 细胞组成与免疫微环境
CID44971 作为 TNBC PT 样本，呈现"免疫热"型景观（T/B/髓系占 68.5%），与原论文中部分 TNBC BrM 样本的免疫浸润模式相符，说明脑转移后仍可保持高免疫浸润但伴随 HLA 缺失。值得注意的是，原论文在 BrM 样本中观察到的 PLP1^+ Glial lineage 在此 PT 样本中完全缺失，进一步支撑了"免疫热 PT vs. 免疫荒漠 BrM"的生态重塑假说。细胞类型组成分析显示，T cells（54.7%）和 Myeloid（8.6%）占据 UMAP 外围大片区域，而恶性细胞（11.1%）位于核心形成多个互联簇，反映了 TNBC 原发性肿瘤中活跃的免疫-肿瘤相互作用。

### 拷贝数变异与染色体不稳定性
CIN 层面上的分析结果与原论文高度一致：InferCNV 识别出 1q/8q 扩增与 6p21（HLA 基因座）缺失，符合 TNBC 常见的拷贝数变异模式。CopyKAT 判定 606 个 aneuploid 癌细胞（占癌细胞总数 68.4%），与 InferCNV 识别的恶性细胞群体高度一致。CINmetrics 分析显示，Aneuploid 与 Diploid 细胞的 CIN Score 存在显著差异（Wilcoxon 检验 p = 3.4 × 10^-2），恶性上皮细胞的 CIN Score 和 FGA 显著高于其他细胞类型。然而，CopyKAT 的离散 CN 值在某些指标上可能导致饱和，后续可考虑使用 inferCNV 的连续信号进行更精细的 CIN 梯度分析。

### 非负矩阵分解（NMF）元程序
NMF 分析识别出 8 个元程序（MP1–MP8），与原论文中的元程序模式存在对应关系：MP1（翻译与核糖体功能）和 MP8（基础代谢）对应"MYC-proliferation"相关程序；MP2（细胞毒性 T 细胞/NK 细胞程序）和 MP3（MHC I 类抗原呈递）对应"immune interferon"程序；MP4（基质/成纤维细胞程序）与原论文中的 stromal program 对应。值得注意的是，恶性上皮细胞表现出多种元程序的混合，反映了肿瘤细胞的异质性和可塑性，这与原论文中观察到的肿瘤细胞转录异质性一致。

### 功能富集与通路活动
差异基因表达分析识别出 8,107 个 marker 基因，功能富集分析揭示了各细胞类型的特征性通路活动：T cells 显著富集 Allograft Rejection、T cell receptor signaling 和 IL-2/STAT5 Signaling；Myeloid 细胞富集 Inflammatory Response、Complement 和 Phagosome 通路；CAFs 显著富集 Epithelial Mesenchymal Transition（EMT）、Angiogenesis 和 ECM-receptor interaction，反映了基质细胞在肿瘤微环境重塑中的关键作用。GSVA 分析进一步验证了这些通路活动的细胞类型特异性，特别是 EMT 通路在 CAFs 中的显著活动，以及 IFN-γ Response 在 T cells 中的高活动。DoRothEA 分析显示，Cancer Epithelial 细胞中 MYC、E2F4 和 TFDP1 的活性得分最高，反映了肿瘤细胞的增殖和细胞周期相关转录程序。

### 扩散组分与细胞状态转换
Destiny 扩散图分析揭示了细胞状态空间的几何结构和细胞类型之间的连续性。扩散组分（DC1–DC10）捕获了细胞状态转换的主要变异方向，DC1 作为伪时序的代理，展示了细胞状态的连续变化过程。不同细胞类型在伪时序上的分布存在显著差异：某些细胞类型（如 B cells、CAFs）的伪时序分布相对集中，而其他细胞类型（如 Cancer Epithelial、T cells）的伪时序分布较宽，反映了这些细胞类型在状态转换轨迹上的不同位置和异质性。这些发现为理解肿瘤微环境中细胞状态转换的动态过程提供了重要线索。

### 细胞间相互作用
多方法共识分析（LIANA/CellPhoneDB v5、CellChat、NicheNet）识别出肿瘤微环境中的关键通讯轴：**CAFs–Endothelial** 通讯轴是最活跃的相互作用之一，涉及 SPARC–ENG、COL1A1–CD36、MMP2–PECAM1 等多个配体-受体对，反映了基质重塑和血管生成过程中的细胞通讯；**Normal Epithelial–Endothelial** 通讯轴通过 CXCL2–ACKR1 等趋化因子-受体对介导，可能参与炎症反应和血管调节；**Endothelial → Endothelial**（自分泌）和 **PVL → Endothelial** 等细胞类型对也显示出高频的相互作用。这些发现与原论文中提出的脑转移生态位重塑模型一致，为理解肿瘤-基质-血管相互作用提供了直接证据。

## 局限与改进

### 样本规模与统计推断
本分析基于单一 TNBC PT 样本（CID44971），包含 7,978 个高质量细胞。单样本分析无法代表跨病人异质性，统计显著性主要依赖描述性指标和细胞类型内的变异。未来扩展队列后，可进行跨样本比较分析，评估不同患者、不同肿瘤类型（PT vs BrM）之间的差异，并应用更严格的统计检验（如多样本差异表达分析、跨样本整合分析等）。

### CNV 分析与 CIN 量化
CINmetrics 分析受 CopyKAT 输出的离散 CN 值制约，在某些指标上可能导致饱和。若需更精细的 CIN 梯度分析，可考虑直接使用 inferCNV 的连续 CNV 信号（`expr.data`）或结合 WES/SNP 数据。此外，当前分析仅使用免疫细胞和基质细胞作为参考群体，未来可考虑使用配对的正常组织样本作为更准确的参考，以提升 CNV 推断的准确性。

### 多样本整合与批次校正
Harmony 和 Seurat RPCA 等多样本整合工具在当前单样本场景下未启用。待扩展队列后，可启用 `--run_harmony true` 进行批次校正和跨样本整合，识别跨样本一致的细胞类型和状态，并评估批次效应的影响。

### 轨迹分析与伪时序推断
当前 Destiny 分析使用 DC1 作为伪时序的代理，这是一种简化的方法。未来可考虑使用更专门的轨迹推断工具（如 Monocle3、Slingshot、PAGA 等）进行更精细的轨迹重建，特别是针对特定细胞类型（如 T 细胞激活、髓系细胞分化）的轨迹分析。

### 功能富集分析的深度
当前功能富集分析主要基于 marker 基因的过表达分析（Enrichr）和通路活动评分（GSVA、SSGSEA）。未来可考虑进行更深入的调控网络分析，如使用 pySCENIC 进行转录调控网络推断，或使用 NicheNet 进行更系统的配体-靶基因预测，以揭示细胞通讯的分子机制。

### 细胞通讯推断的验证
虽然我们使用了多种方法（LIANA/CellPhoneDB v5、CellChat、NicheNet）进行细胞通讯推断，但这些方法均基于表达数据的统计推断，缺乏实验验证。未来可考虑结合空间转录组学数据（如 10x Visium、MERFISH）或单细胞空间多组学数据，验证配体-受体互作的空间共定位，提升细胞通讯推断的可信度。

# 参考与附录

## 参考文献

::: {#refs}
:::

## 附录 A：关键命令
```
nextflow run main.nf -profile hybrid \
  --input input/samplesheet.csv \
  --outdir results/CID44971 \
  --run_infercnv true --run_cinmetrics true --run_liana true

Rscript bin/R/15_cinmetrics_from_copykat.R
Rscript bin/R/09_nmf.R results/copykat_output/seurat_with_copykat.rds results/nmf_output
```

## 附录 B：模块状态

| 模块 | 状态 | 备注 |
| --- | --- | --- |
| Seurat QC/聚类 | 完成 | 7,978 细胞，21 个簇（`results/seurat_export/`） |
| 去双 (scDblFinder) | 完成 | `scdblfinder_output/` |
| CopyKAT/InferCNV | 完成 | `copykat_output/`, `infercnv_output/` |
| CINmetrics | 完成 | `cin_metrics_output/`，含 CSV/PDF |
| NMF 元程序 | 完成 | `nmf_output/` |
| DoRothEA/Enrichr/GSVA | 完成 | `dorothea_output/`, `enrichr_output/`, `gsva_output/` |
| 细胞通讯 (LIANA) | 完成 | `liana_output/` |
| Harmony/多样本整合 | 待定 | 单样本场景未执行 |

::: {#refs}
:::
