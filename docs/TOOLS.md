# 工具详细说明

## 核心分析工具配置指南

### 1. Seurat - 质控与聚类

**功能**: 单细胞数据质控、标准化、降维、聚类

**输入要求**:
- 10x格式count matrix（mtx + barcodes + genes）
- metadata.csv（包含细胞类型注释）

**关键参数**:
```bash
--min_genes 200        # 最少基因数
--max_genes 7000       # 最大基因数（去除双细胞）
--max_mito_pct 20      # 最大线粒体比例
```

**输出文件**:
- `{sample}_seurat.rds` - Seurat对象
- UMAP/t-SNE可视化

**典型运行时间**: 5-10分钟（8000细胞）

---

### 2. scVI - 批次校正与整合

**功能**: 深度学习驱动的批次效应校正和数据整合

**输入要求**:
- H5AD格式（从Seurat转换而来）
- 原始counts必须在`.layers['counts']`或`.X`

**关键参数**:
```bash
--scvi_n_latent 30     # 潜在空间维度（建议20-50）
```

**算法原理**:
- 变分自编码器（VAE）
- 负二项分布建模基因表达
- 学习低维潜在表示

**输出文件**:
- `{sample}_scvi.h5ad` - 包含scVI去噪数据
- `X_scvi` - 潜在表示
- `scvi_normalized` - 去噪表达矩阵

**典型运行时间**: 15-30分钟

---

### 3. LIANA - 多方法细胞通讯共识

**功能**: 整合14种方法推断细胞-细胞通讯

**包含方法**:
1. CellPhoneDB - 配体受体复合物
2. Connectome - 加权平均表达
3. log2FC - 差异表达导向
4. NATMI - 网络分析
5. SingleCellSignalR - 统计检验
6. CellChat - 信号通路分析

**输入要求**:
- Seurat RDS对象
- 明确的细胞类型注释（`--celltype_column`）

**关键参数**:
```bash
--celltype_column "celltype_major"  # 细胞类型列名
```

**输出文件**:
- `liana_results_full.csv` - 所有方法结果
- `liana_results_aggregated.csv` - 共识结果
- `liana_top_interactions.csv` - 高置信度交互（rank < 0.01）

**解读建议**:
- `aggregate_rank < 0.01` - 高置信度
- 关注多方法共同识别的交互

**典型运行时间**: 10-15分钟

---

### 4. CellChat - 细胞通讯网络分析

**功能**: 基于分泌信号、ECM-受体、细胞-细胞接触的通讯网络

**输入要求**:
- Seurat RDS对象（需要normalized data）

**数据库**:
- CellChatDB.human（内置人类配体-受体数据库）
- 包含分泌信号和膜结合蛋白

**关键参数**:
```bash
--celltype_column "celltype_major"
```

**输出文件**:
- `cellchat_object.rds` - 完整CellChat对象
- `cellchat_interactions.csv` - 交互列表
- 可视化：Circle plot, Heatmap, Bubble plot

**网络分析指标**:
- **Outgoing strength** - 发送信号能力
- **Incoming strength** - 接收信号能力
- **Mediator** - 中介作用
- **Influencer** - 影响力

**典型运行时间**: 15-25分钟

---

### 5. NicheNet - 配体-靶基因预测

**功能**: 预测发送细胞的配体如何调控接收细胞的基因表达

**输入要求**:
- Seurat RDS对象
- 明确的发送/接收细胞类型

**关键参数**:
```bash
--nichenet_sender "Fibroblasts"      # 发送细胞
--nichenet_receiver "Cancer cells"   # 接收细胞
```

**算法流程**:
1. 识别接收细胞的差异表达基因（DEGs）
2. 预测哪些配体能调控这些DEGs
3. 计算配体活性（Pearson相关）
4. 构建配体-靶基因网络

**输出文件**:
- `nichenet_ligand_activities.csv` - 配体活性排名
- `nichenet_ligand_target_links.csv` - 配体-靶基因关系
- 可视化：活性barplot, 靶基因热图

**解读建议**:
- Pearson相关 > 0.1 为显著配体
- 关注top 20配体

**典型运行时间**: 10-15分钟

---

### 6. InferCNV - 拷贝数变异推断

**功能**: 从scRNA-seq表达数据推断CNV，识别肿瘤克隆

**输入要求**:
- Seurat RDS对象
- 参考细胞类型（正常细胞）

**关键参数**:
```bash
--infercnv_ref_celltypes "Endothelial,T cells,Myeloid"
```

**参考细胞选择原则**:
- 必须是非肿瘤细胞
- 推荐：内皮细胞、免疫细胞
- 至少100个参考细胞

**算法参数**:
```r
cutoff = 0.1           # 表达过滤阈值
denoise = TRUE         # 去噪
HMM = FALSE            # HMM模式（更慢但更准确）
```

**输出文件**:
- `infercnv.png` - CNV热图
- `cnv_matrix.txt` - CNV矩阵
- `infercnv_obj.rds` - InferCNV对象

**解读**:
- 红色：扩增（gain）
- 蓝色：缺失（loss）
- 关注染色体臂水平的系统性改变

**典型运行时间**: 30-60分钟（最耗时）

---

### 7. DoRothEA - 转录因子活性推断

**功能**: 基于已知TF-靶基因关系推断TF活性

**输入要求**:
- Seurat RDS对象
- log-normalized表达数据

**置信度等级**:
- **A级** - 高置信度（实验验证）
- **B级** - 中置信度
- **C级** - 低置信度

**默认使用**: A+B+C级（平衡覆盖度和准确度）

**算法**:
- VIPER算法（Virtual Inference of Protein-activity by Enriched Regulon）
- 加权均值富集分析

**输出文件**:
- `tf_activity_matrix.csv` - TF活性矩阵
- `tf_activity_by_celltype.csv` - 每个细胞类型的TF活性
- `top_tfs_per_celltype.csv` - 每种细胞类型的top TF

**解读**:
- 正值：TF激活
- 负值：TF抑制
- 关注细胞类型特异性TF

**典型运行时间**: 5-10分钟

---

### 8. pySCENIC - 基因调控网络推断

**功能**: 从头推断转录因子调控网络（regulon）

**三步法**:
1. **GRNBoost2** - 基于共表达推断TF-基因关联
2. **Motif enrichment** - 基于DNA motif剪枝假阳性
3. **AUCell** - 计算regulon活性

**输入要求**:
- H5AD格式
- 原始counts
- 推荐 ≥10,000 细胞（本例8000可运行但略少）

**关键参数**:
```bash
--celltype_column "celltype_major"
```

**注意事项**:
⚠️ 完整pySCENIC需要cisTarget数据库（~10GB）
- 本实现使用简化版（不含motif enrichment）
- 生产环境建议下载完整数据库

**完整数据库下载**:
```bash
# 人类数据库
wget https://resources.aertslab.org/cistarget/databases/homo_sapiens/hg38/...
```

**输出文件**:
- `adjacencies.csv` - TF-基因共表达关系
- `regulons.csv` - Regulon定义
- `auc_matrix.csv` - Regulon活性矩阵
- `pyscenic_results.h5ad` - 完整结果

**典型运行时间**: 45-90分钟

---

## 工具组合策略

### 策略1: 细胞通讯全景分析

```
LIANA（共识） → CellChat（网络） → NicheNet（机制）
```

**推荐流程**:
1. LIANA识别稳健的细胞对交互
2. CellChat可视化通讯网络和信号通路
3. NicheNet预测配体的下游靶基因

### 策略2: 肿瘤克隆与调控分析

```
InferCNV（克隆） → DoRothEA/pySCENIC（调控）
```

**推荐流程**:
1. InferCNV识别肿瘤亚克隆
2. DoRothEA快速筛选关键TF
3. pySCENIC深入分析调控网络

### 策略3: 批次校正验证

```
Seurat → scVI → 比较两种方法
```

**验证指标**:
- 批次混合程度（silhouette score）
- 细胞类型分离度
- 生物学变异保留

---

## 参数优化建议

### 内存优化

| 工具 | 内存需求 | 优化建议 |
|------|---------|---------|
| Seurat | 4-8 GB | 减少特征数（`nfeatures = 2000`） |
| scVI | 8-12 GB | 降低batch size |
| InferCNV | 12-20 GB | 减少参考细胞数 |
| pySCENIC | 10-15 GB | 限制基因数（`n_top_genes = 10000`） |

### 速度优化

| 工具 | 加速方法 |
|------|---------|
| Seurat | 使用`SCTransform`替代`NormalizeData + ScaleData` |
| scVI | 减少`max_epochs`（默认400可降至200） |
| CellChat | 减少permutation次数 |
| pySCENIC | 跳过motif enrichment（本例已跳过） |

---

## 故障排除

### Seurat相关

**问题**: `Error in CreateSeuratObject: Feature names cannot have underscores`
**解决**: 基因名包含`_`，替换为`-`

### scVI相关

**问题**: `CUDA out of memory`
**解决**: 
```python
# 禁用GPU（Mac不适用CUDA）
scvi.settings.dl_num_workers = 0
```

### LIANA相关

**问题**: `Could not find function "liana_wrap"`
**解决**: 
```r
# 重新安装
devtools::install_github("saezlab/liana")
```

### InferCNV相关

**问题**: `Not enough reference cells`
**解决**: 减少参考细胞类型数量，或合并稀有细胞类型

### pySCENIC相关

**问题**: `Module 'arboreto' not found`
**解决**:
```bash
conda install -c bioconda arboreto
```

---

## 最佳实践

### 1. 数据预处理

- 始终检查metadata中的细胞类型注释
- 确认没有缺失值
- 验证barcode匹配

### 2. QC阈值

根据数据集调整：
```bash
# 严格QC（高质量数据）
--min_genes 500
--max_mito_pct 10

# 宽松QC（降解样本）
--min_genes 200
--max_mito_pct 25
```

### 3. 细胞类型注释

优先级：
1. 使用已发表的marker基因
2. 自动注释（SingleR, CellTypist）
3. 手动标注（基于marker表达）

### 4. 结果验证

- 交叉验证：比较LIANA和CellChat结果
- 文献验证：查找已知的配体-受体对
- 生物学验证：湿实验验证关键发现

---

**更新日期**: 2025-11-05

