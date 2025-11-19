# Numbat Implementation Plan
## 完整的Allele数据获取与处理方案

---

## 📋 目录

1. [Numbat核心需求分析](#numbat核心需求分析)
2. [当前数据状态](#当前数据状态)
3. [解决方案设计](#解决方案设计)
4. [实施步骤](#实施步骤)
5. [技术细节](#技术细节)
6. [资源需求](#资源需求)
7. [时间估算](#时间估算)

---

## 📊 Numbat核心需求分析

### 必需输入数据

| 数据类型 | 当前状态 | 获取方式 | 大小 | 重要性 |
|---------|---------|---------|------|--------|
| **scRNA-seq counts** | ✅ 已有 | MTX format | ~300 MB | 必需 |
| **BAM文件** | ❌ 缺失 | 需重新处理FASTQ | ~50-100 GB | **关键** |
| **VCF文件** | ❌ 缺失 | 从BAM calling | ~500 MB | **关键** |
| **参考基因组 (hg38)** | ❌ 未下载 | GENCODE/Ensembl | ~3 GB | 必需 |
| **Panel of normals** | ❌ 未下载 | Numbat官方 | ~500 MB | 必需 |
| **SNP panel (1000G)** | ❌ 未下载 | 1000 Genomes | ~2 GB | 推荐 |

### Numbat工作流程

```
FASTQ files (原始数据)
    ↓
CellRanger count (比对 + 定量)
    ↓
BAM file + Count matrix
    ↓
Pileup (提取allele信息)
    ↓
Numbat (CNV + 恶性细胞推断)
```

---

## 🔍 当前数据状态

### CID44971数据清单

```bash
/Users/khugjil-devstation/Downloads/google-chrome/CID44971/
├── barcodes.tsv.gz      # ✅ 细胞条形码
├── features.tsv.gz      # ✅ 基因信息
├── matrix.mtx.gz        # ✅ 表达矩阵
└── metadata.csv         # ✅ 细胞注释
```

### 缺失的关键数据

1. **FASTQ文件** (原始测序数据)
   - R1: cDNA序列
   - R2: UMI + 细胞条形码
   - 预估大小: 50-100 GB

2. **BAM文件** (比对结果)
   - 包含read位置信息
   - 包含SNP/变异信息
   - 预估大小: 50-100 GB

3. **VCF文件** (变异calling结果)
   - SNP位点信息
   - Allele频率
   - 预估大小: 500 MB - 2 GB

---

## 💡 解决方案设计

### 方案A: 完整数据重新处理（推荐）⭐⭐⭐⭐⭐

**适用场景**: 有原始FASTQ文件或能联系数据提供者

#### 步骤概览

```mermaid
graph LR
    A[获取FASTQ] --> B[CellRanger count]
    B --> C[生成BAM + VCF]
    C --> D[Pileup allele data]
    D --> E[Numbat analysis]
```

#### 详细流程

1. **获取原始数据**
   ```bash
   # 从数据提供者获取
   # - CID44971_S1_L001_R1_001.fastq.gz
   # - CID44971_S1_L001_R2_001.fastq.gz
   # - CID44971_S1_L002_R1_001.fastq.gz
   # - CID44971_S1_L002_R2_001.fastq.gz
   ```

2. **运行CellRanger (v7.2+)**
   ```bash
   cellranger count \
     --id=CID44971 \
     --transcriptome=/path/to/refdata-gex-GRCh38-2020-A \
     --fastqs=/path/to/fastq/ \
     --sample=CID44971 \
     --localcores=16 \
     --localmem=64
   ```
   
   **输出**:
   - `possorted_genome_bam.bam` ✅ (Numbat需要)
   - `filtered_feature_bc_matrix/` ✅
   - `molecule_info.h5`

3. **提取Allele信息**
   ```bash
   # 使用Numbat内置pileup工具
   numbat_pileup \
     --bam possorted_genome_bam.bam \
     --barcodes filtered_barcodes.txt \
     --gmap genemap_hg38.txt \
     --snpvcf 1000G_SNP_hg38.vcf.gz \
     --outdir pileup_output \
     --ncores 8
   ```

4. **运行Numbat**
   ```R
   library(numbat)
   
   # 加载数据
   count_mat <- readRDS("results/test_output/seurat_qc.rds")
   allele_df <- read_tsv("pileup_output/allele_counts.tsv.gz")
   
   # 运行Numbat
   nb <- run_numbat(
     count_mat = count_mat,
     allele_df = allele_df,
     ref_hca = "/path/to/panel_of_normals.rds",
     genome = "hg38",
     ncores = 8
   )
   
   # 输出结果
   plot_phylo_heatmap(nb)
   plot_sc_evolution(nb)
   ```

#### 优点
- ✅ 最准确的CNV calling
- ✅ 可区分恶性vs正常细胞
- ✅ 克隆演化推断
- ✅ 亚克隆结构分析

#### 缺点
- ❌ 需要原始FASTQ（50-100 GB）
- ❌ 计算密集（~6-12小时）
- ❌ 存储需求高（>100 GB）

#### 成本估算
- **时间**: 8-16小时（CellRanger 6h + Pileup 2h + Numbat 2h）
- **计算**: 16核 + 64 GB RAM
- **存储**: ~150 GB

---

### 方案B: 从公共数据库获取 ⭐⭐⭐⭐

**适用场景**: CID44971数据已发表，有公开的BAM/VCF文件

#### 数据源

1. **GEO (Gene Expression Omnibus)**
   ```bash
   # 搜索CID44971
   https://www.ncbi.nlm.nih.gov/geo/query/acc.cgi?acc=GSEXXXXXX
   ```

2. **SRA (Sequence Read Archive)**
   ```bash
   # 下载FASTQ
   prefetch SRRXXXXXXX
   fastq-dump --split-files SRRXXXXXXX
   ```

3. **dbGaP (controlled access)**
   ```bash
   # 需要申请访问权限
   # 包含患者级别数据
   ```

4. **专门的癌症数据库**
   - **TCGA**: The Cancer Genome Atlas
   - **ICGC**: International Cancer Genome Consortium
   - **HCA**: Human Cell Atlas
   - **Cancer Cell Line Encyclopedia**

#### 搜索策略

```bash
# 1. 根据样本ID搜索
CID44971 + "single cell" + "brain metastasis"

# 2. 根据研究搜索
"triple negative breast cancer" + "brain metastasis" + "single cell RNA-seq"

# 3. 根据作者/机构搜索
# 如果知道数据来源
```

#### 优点
- ✅ 免费获取
- ✅ 数据已验证
- ✅ 可能包含完整的分析流程

#### 缺点
- ❌ 不一定有公开数据
- ❌ 可能需要访问权限
- ❌ 下载时间长

---

### 方案C: 使用模拟Allele数据（测试用）⭐⭐⭐

**适用场景**: 流程开发和测试

#### 实施方法

1. **基于现有counts模拟**
   ```R
   # 使用已有的expression data
   # 添加模拟的allele信息
   simulate_allele_counts <- function(count_mat, 
                                      het_snp_rate = 0.001,
                                      ref_bias = 0.5) {
     # 为每个基因添加模拟SNP
     # ...
   }
   ```

2. **使用Numbat测试数据**
   ```bash
   # 下载Numbat官方示例数据
   git clone https://github.com/kharchenkolab/numbat
   cd numbat/data
   # 使用示例数据测试流程
   ```

#### 优点
- ✅ 快速测试流程
- ✅ 无需大规模计算
- ✅ 验证安装和配置

#### 缺点
- ❌ 结果不准确
- ❌ 不适合最终分析
- ❌ 仅用于测试

---

### 方案D: 联系数据提供者 ⭐⭐⭐⭐⭐

**适用场景**: 科研合作项目

#### 联系步骤

1. **确定数据来源**
   ```
   CID44971 通常来自:
   - Bruna et al., 2021 (Nature Medicine)
   - Pal et al., 2021 (Nature Communications)
   - 其他乳腺癌脑转移研究
   ```

2. **联系方式**
   - 通过论文通讯作者
   - 通过机构数据管理员
   - 通过合作关系

3. **请求内容**
   ```
   Dear Dr. [Name],
   
   We are interested in performing Numbat analysis on sample CID44971.
   Could you please share:
   1. Original FASTQ files
   2. CellRanger BAM file (possorted_genome_bam.bam)
   3. VCF file with SNPs
   
   Purpose: [Research purpose]
   Timeline: [Expected timeline]
   
   Best regards,
   [Your name]
   ```

#### 优点
- ✅ 获取完整数据
- ✅ 可能建立合作
- ✅ 数据质量保证

#### 缺点
- ❌ 可能需要时间
- ❌ 可能需要DUA (Data Use Agreement)
- ❌ 不一定成功

---

## 🚀 实施步骤（推荐方案A）

### Phase 1: 数据获取 (Week 1)

#### 1.1 联系数据提供者
```bash
# 确定CID44971数据来源
# 发送数据请求邮件
# 等待回复和数据传输
```

#### 1.2 准备计算环境
```bash
# 安装CellRanger
curl -o cellranger-7.2.0.tar.gz \
  "https://cf.10xgenomics.com/releases/cell-exp/cellranger-7.2.0.tar.gz"
tar -xzvf cellranger-7.2.0.tar.gz
export PATH=/path/to/cellranger-7.2.0:$PATH

# 下载参考基因组
wget https://cf.10xgenomics.com/supp/cell-exp/refdata-gex-GRCh38-2020-A.tar.gz
tar -xzvf refdata-gex-GRCh38-2020-A.tar.gz
```

#### 1.3 下载Numbat参考数据
```bash
# Panel of normals
wget https://raw.githubusercontent.com/kharchenkolab/numbat/master/data/1000G_hg38.rds

# 1000 Genomes SNP panel
wget http://hgdownload.soe.ucsc.edu/gbdb/hg38/1000Genomes/ALL.wgs.phase3_shapeit2_mvncall_integrated_v5b.20130502.sites.vcf.gz

# Gene annotation
wget https://github.com/kharchenkolab/numbat/raw/master/data/genemap_hg38.txt
```

### Phase 2: 数据处理 (Week 2)

#### 2.1 运行CellRanger
```bash
#!/bin/bash
# run_cellranger.sh

SAMPLE_ID="CID44971"
FASTQ_DIR="/path/to/fastq"
TRANSCRIPTOME="/path/to/refdata-gex-GRCh38-2020-A"
OUTPUT_DIR="/path/to/output"

cellranger count \
  --id=${SAMPLE_ID} \
  --transcriptome=${TRANSCRIPTOME} \
  --fastqs=${FASTQ_DIR} \
  --sample=${SAMPLE_ID} \
  --localcores=16 \
  --localmem=64 \
  --chemistry=auto

# 预计运行时间: 4-8小时
# 输出: CID44971/outs/possorted_genome_bam.bam
```

#### 2.2 BAM文件预处理
```bash
#!/bin/bash
# process_bam.sh

BAM="CID44971/outs/possorted_genome_bam.bam"
SORTED_BAM="CID44971_sorted.bam"

# 1. 排序BAM (如果需要)
samtools sort -@ 8 -o ${SORTED_BAM} ${BAM}

# 2. 建立索引
samtools index ${SORTED_BAM}

# 3. 过滤低质量reads
samtools view -b -q 30 ${SORTED_BAM} > CID44971_filtered.bam

# 4. 检查BAM统计
samtools flagstat CID44971_filtered.bam
```

#### 2.3 Variant Calling
```bash
#!/bin/bash
# variant_calling.sh

BAM="CID44971_filtered.bam"
REF_GENOME="/path/to/hg38.fa"
VCF_OUT="CID44971_variants.vcf.gz"

# 使用GATK或bcftools
bcftools mpileup \
  -f ${REF_GENOME} \
  -q 30 -Q 20 \
  -a AD,DP \
  ${BAM} | \
bcftools call \
  -mv \
  -Oz \
  -o ${VCF_OUT}

# 建立索引
bcftools index ${VCF_OUT}

# 预计运行时间: 2-4小时
```

#### 2.4 Pileup Allele信息
```bash
#!/bin/bash
# numbat_pileup.sh

BAM="CID44971_filtered.bam"
BARCODES="CID44971/outs/filtered_feature_bc_matrix/barcodes.tsv.gz"
SNP_VCF="/path/to/1000G_SNP_hg38.vcf.gz"
GENEMAP="/path/to/genemap_hg38.txt"
OUTPUT_DIR="numbat_pileup_output"

# 提取条形码列表
zcat ${BARCODES} > barcodes.txt

# 运行pileup
Rscript - <<'EOF'
library(numbat)

pileup_and_phase(
  bam = "CID44971_filtered.bam",
  barcodes = "barcodes.txt",
  gmap = "genemap_hg38.txt",
  snpvcf = "1000G_SNP_hg38.vcf.gz",
  outdir = "numbat_pileup_output",
  ncores = 8,
  UMItag = "UB",
  cellTag = "CB"
)
EOF

# 预计运行时间: 1-3小时
# 输出: allele_counts.tsv.gz, phased_variants.vcf.gz
```

### Phase 3: Numbat分析 (Week 3)

#### 3.1 准备输入数据
```R
# prepare_numbat_input.R

library(Seurat)
library(numbat)
library(tidyverse)

# 加载Seurat对象
seurat_obj <- readRDS("results/test_output/seurat_qc.rds")

# 提取counts matrix
count_mat <- GetAssayData(seurat_obj, assay = "RNA", layer = "counts")

# 确保基因名格式正确
rownames(count_mat) <- gsub("_", "-", rownames(count_mat))

# 加载allele数据
allele_df <- read_tsv("numbat_pileup_output/allele_counts.tsv.gz")

# 保存
saveRDS(count_mat, "numbat_input/count_matrix.rds")
saveRDS(allele_df, "numbat_input/allele_counts.rds")
```

#### 3.2 创建Numbat分析脚本
```R
# bin/R/15_numbat.R

#!/usr/bin/env Rscript

library(numbat)
library(Seurat)
library(tidyverse)
library(ggplot2)
library(ComplexHeatmap)

# Configuration
INPUT_RDS <- "results/test_output/seurat_qc.rds"
ALLELE_DATA <- "numbat_input/allele_counts.rds"
PANEL_OF_NORMALS <- "references/1000G_hg38.rds"
GENEMAP <- "references/genemap_hg38.txt"
OUTPUT_DIR <- "results/numbat_output"

dir.create(OUTPUT_DIR, showWarnings = FALSE, recursive = TRUE)

cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("Numbat - Tumor/Normal Cell Classification & CNV Analysis\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")

# Step 1: Load data
cat("Step 1: Loading data...\n")
seurat_obj <- readRDS(INPUT_RDS)
allele_df <- readRDS(ALLELE_DATA)

# Extract count matrix
count_mat <- GetAssayData(seurat_obj, assay = "RNA", layer = "counts")

cat(sprintf("  Cells: %d\n", ncol(count_mat)))
cat(sprintf("  Genes: %d\n", nrow(count_mat)))
cat(sprintf("  Allele sites: %d\n", nrow(allele_df)))

# Step 2: Run Numbat
cat("\nStep 2: Running Numbat...\n")
cat("  This may take 2-4 hours...\n\n")

nb <- run_numbat(
  count_mat = count_mat,
  allele_df = allele_df,
  ref_hca = PANEL_OF_NORMALS,
  genome = "hg38",
  t = 1e-5,  # 敏感度阈值
  ncores = 8,
  plot = TRUE,
  out_dir = OUTPUT_DIR
)

# Step 3: Extract results
cat("\nStep 3: Extracting results...\n")

# 细胞分类
cell_class <- nb$joint_post %>%
  group_by(cell) %>%
  summarise(
    p_cnv = max(p_cnv),
    class = ifelse(p_cnv > 0.5, "tumor", "normal")
  )

tumor_cells <- sum(cell_class$class == "tumor")
normal_cells <- sum(cell_class$class == "normal")

cat(sprintf("  Tumor cells: %d (%.1f%%)\n", 
            tumor_cells, 100 * tumor_cells / nrow(cell_class)))
cat(sprintf("  Normal cells: %d (%.1f%%)\n", 
            normal_cells, 100 * normal_cells / nrow(cell_class)))

# 添加到Seurat对象
seurat_obj$numbat_class <- cell_class$class[match(colnames(seurat_obj), cell_class$cell)]
seurat_obj$numbat_p_cnv <- cell_class$p_cnv[match(colnames(seurat_obj), cell_class$cell)]

# Step 4: Visualization
cat("\nStep 4: Generating visualizations...\n")

# 4.1 Phylogenetic heatmap
pdf(file.path(OUTPUT_DIR, "numbat_phylo_heatmap.pdf"), width = 16, height = 10)
plot_phylo_heatmap(nb)
dev.off()

# 4.2 单细胞CNV图
pdf(file.path(OUTPUT_DIR, "numbat_sc_cnv.pdf"), width = 16, height = 10)
plot_sc_cnv(nb)
dev.off()

# 4.3 克隆演化树
pdf(file.path(OUTPUT_DIR, "numbat_evolution.pdf"), width = 12, height = 10)
plot_sc_evolution(nb)
dev.off()

# 4.4 UMAP着色
p1 <- DimPlot(seurat_obj, group.by = "numbat_class", 
              cols = c("tumor" = "#E41A1C", "normal" = "#377EB8")) +
  ggtitle("Numbat: Tumor vs Normal")

p2 <- FeaturePlot(seurat_obj, features = "numbat_p_cnv") +
  scale_color_viridis_c() +
  ggtitle("Numbat: CNV Probability")

pdf(file.path(OUTPUT_DIR, "numbat_umap.pdf"), width = 16, height = 7)
print(p1 + p2)
dev.off()

# 4.5 按细胞类型统计
summary_df <- seurat_obj@meta.data %>%
  group_by(celltype_major, numbat_class) %>%
  summarise(count = n(), .groups = "drop") %>%
  pivot_wider(names_from = numbat_class, values_from = count, values_fill = 0)

write.csv(summary_df, file.path(OUTPUT_DIR, "numbat_summary_by_celltype.csv"))

# Step 5: Save results
cat("\nStep 5: Saving results...\n")
saveRDS(nb, file.path(OUTPUT_DIR, "numbat_result.rds"))
saveRDS(seurat_obj, file.path(OUTPUT_DIR, "seurat_with_numbat.rds"))
write.csv(cell_class, file.path(OUTPUT_DIR, "numbat_cell_classification.csv"))

cat("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("✅ Numbat analysis complete!\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
```

#### 3.3 运行Numbat
```bash
#!/bin/bash
# run_numbat.sh

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🚀 Numbat Analysis"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# 在Docker中运行Numbat
docker run --rm \
  -v /Users/khugjil-devstation/Downloads/google-chrome/CID44971:/data \
  -v /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline:/workspace \
  -w /workspace \
  --memory=20g \
  --cpus=8 \
  pancancer_brms/full-r-env:latest \
  Rscript bin/R/15_numbat.R 2>&1 | tee results/numbat_run.log

echo ""
echo "✅ Numbat analysis complete!"
```

---

## 📊 资源需求

### 计算资源

| 步骤 | CPU核心 | 内存 | 时间 | 磁盘 |
|------|---------|------|------|------|
| CellRanger | 16 | 64 GB | 4-8h | 100 GB |
| BAM处理 | 8 | 16 GB | 1-2h | 100 GB |
| Variant calling | 8 | 32 GB | 2-4h | 50 GB |
| Pileup | 8 | 16 GB | 1-3h | 10 GB |
| Numbat | 8 | 32 GB | 2-4h | 5 GB |
| **总计** | **16** | **64 GB** | **10-21h** | **265 GB** |

### Mac Mini M4 Pro可行性

您的Mac Mini M4 Pro (24GB RAM) **不适合**完整流程：
- ❌ 内存不足（需要64 GB）
- ❌ CellRanger需要长时间运行
- ❌ 磁盘空间需求大（265 GB）

**推荐方案**:
1. 使用云计算平台（AWS, GCP, Azure）
2. 使用高性能计算集群（HPC）
3. 仅在Mac上运行Numbat分析步骤（假设有预处理数据）

---

## ⏱️ 时间估算

### 完整流程时间线

```
Week 1: 数据获取与环境准备
├── Day 1-2: 联系数据提供者，发送请求
├── Day 3-4: 下载参考数据，安装CellRanger
└── Day 5-7: 接收FASTQ文件，数据传输

Week 2: 数据处理
├── Day 1-2: 运行CellRanger (6-8小时)
├── Day 3: BAM处理与质控 (2小时)
├── Day 4: Variant calling (3-4小时)
└── Day 5: Pileup allele data (2-3小时)

Week 3: Numbat分析
├── Day 1: 准备输入数据，环境配置
├── Day 2-3: 运行Numbat分析 (2-4小时)
├── Day 4: 结果可视化与解读
└── Day 5: 撰写分析报告

Total: 3 weeks
```

---

## 🎯 推荐行动方案

### 立即行动（今天）

1. **确定数据来源**
   ```bash
   # 搜索CID44971的原始文献
   # 确定通讯作者和数据访问方式
   ```

2. **准备数据请求邮件**
   ```
   主题: Request for CID44971 BAM/FASTQ files for Numbat analysis
   
   内容: 
   - 说明研究目的
   - 列出需要的具体文件
   - 提供预期时间线
   ```

3. **下载Numbat参考数据** （可以现在就做）
   ```bash
   # 创建references目录
   mkdir -p references
   cd references
   
   # 下载Panel of normals
   wget https://github.com/kharchenkolab/numbat/raw/master/data/1000G_hg38.rds
   
   # 下载Gene map
   wget https://github.com/kharchenkolab/numbat/raw/master/data/genemap_hg38.txt
   
   # 下载SNP panel
   wget http://hgdownload.soe.ucsc.edu/gbdb/hg38/1000Genomes/\
   ALL.wgs.phase3_shapeit2_mvncall_integrated_v5b.20130502.sites.vcf.gz
   ```

### 短期（1周内）

1. **安装Numbat到Docker**
   ```bash
   # 更新Dockerfile添加Numbat
   # 测试Numbat安装
   ```

2. **使用Numbat示例数据测试**
   ```bash
   # 验证流程可行性
   # 熟悉Numbat工作流
   ```

3. **评估云计算选项**
   ```
   - AWS EC2: r5.4xlarge (16核, 128GB RAM)
   - Google Cloud: n1-highmem-16
   - Azure: Standard_E16s_v3
   
   预估成本: $2-5/小时 × 12小时 = $24-60
   ```

### 中期（2-4周）

1. **获取原始数据后运行CellRanger**
2. **完成Pileup步骤**
3. **运行完整Numbat分析**

---

## 📚 参考资源

### Numbat官方文档
- GitHub: https://github.com/kharchenkolab/numbat
- 教程: https://kharchenkolab.github.io/numbat/articles/numbat.html
- 论文: Gao et al., Nature Biotechnology, 2023

### CellRanger文档
- 官网: https://support.10xgenomics.com/single-cell-gene-expression/software/overview/welcome
- 下载: https://www.10xgenomics.com/support/software/cell-ranger/downloads

### 数据资源
- 1000 Genomes: http://www.internationalgenome.org/
- GENCODE: https://www.gencodegenes.org/
- Ensembl: http://www.ensembl.org/

---

## ✅ 检查清单

### 数据准备
- [ ] 确定CID44971数据来源
- [ ] 联系数据提供者
- [ ] 获取FASTQ文件
- [ ] 下载参考基因组
- [ ] 下载Panel of normals
- [ ] 下载SNP panel

### 软件安装
- [ ] 安装CellRanger
- [ ] 安装Numbat（Docker）
- [ ] 安装samtools
- [ ] 安装bcftools/GATK
- [ ] 测试Numbat示例数据

### 计算环境
- [ ] 评估本地计算能力
- [ ] 选择云计算平台（如需要）
- [ ] 配置存储空间（265 GB）
- [ ] 设置数据传输方式

### 分析流程
- [ ] 运行CellRanger
- [ ] 生成BAM文件
- [ ] Variant calling
- [ ] Pileup allele数据
- [ ] 运行Numbat分析
- [ ] 生成可视化
- [ ] 撰写分析报告

---

## 💬 总结

Numbat是最精确的CNV分析工具，但需要**allele-specific数据**（BAM/VCF）。

**关键路径**:
1. ✅ **立即**: 联系数据提供者获取FASTQ/BAM
2. ✅ **短期**: 下载参考数据，安装Numbat，测试流程
3. ✅ **中期**: 运行完整分析流程

**备选方案**:
- 如果无法获取原始数据 → CopyKAT（已在运行）提供基础CNV分析
- 如果有公开数据 → 从GEO/SRA下载
- 如果仅用于测试 → 使用Numbat示例数据

**成本vs收益**:
- **时间**: 3周
- **成本**: $50-100（云计算）
- **收益**: 
  - 精确区分tumor/normal细胞
  - 克隆演化分析
  - 亚克隆结构推断
  - 顶级期刊标准分析

---

**下一步行动**: 请确认是否要继续Numbat方案，或接受CopyKAT作为当前可行的解决方案。

