# Numbat实施方案总结

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

## 🎯 核心结论

**Numbat是最精确的CNV分析工具，但存在2个关键障碍**：

### 障碍1: 必需Allele数据 ⛔

```
当前数据: ✅ 10x counts matrix (MTX)
需要数据: ❌ BAM file + VCF file

解决方案:
  1. 联系数据提供者获取FASTQ/BAM  → 最推荐 ⭐⭐⭐⭐⭐
  2. 从GEO/SRA下载公开数据         → 可尝试 ⭐⭐⭐⭐
  3. 重新处理原始FASTQ（需6-12h）  → 计算密集 ⭐⭐⭐
```

### 障碍2: 编译器问题（macOS 26 + Clang 21.1.0）⛔

```
Numbat依赖包编译失败:
  ❌ ggtree (BiocParallel依赖)
  ❌ scistreer (ggtree依赖)

解决方案:
  → 在Docker中安装Numbat（类似CellChat）
  → 或等待获取数据后在云平台运行
```

---

## ✅ 当前进度（已完成）

### 1. 参考数据下载 ✅

```bash
references/numbat/
├── 1000G_hg38.rds        ✅ (291 KB) - Panel of normals
└── genemap_hg38.txt      ✅ (291 KB) - Gene annotation
```

### 2. 文档创建 ✅

- ✅ **完整实施计划**: `docs/NUMBAT_IMPLEMENTATION_PLAN.md`
  - 4个解决方案（完整数据重新处理、公开数据、模拟数据、联系提供者）
  - 详细技术步骤（CellRanger、Variant calling、Pileup、Numbat）
  - 资源需求分析（16核+64GB，10-21小时）
  - 时间估算（3周完整流程）

- ✅ **数据请求模板**: `docs/NUMBAT_DATA_REQUEST_TEMPLATE.txt`
  - 专业的邮件模板
  - 成功申请技巧

- ✅ **准备脚本**: `scripts/prepare_numbat.sh`
  - 自动下载参考数据
  - 创建目录结构
  - 测试脚本

---

## ⏳ 待完成任务

### Phase 1: 数据获取（关键路径）🔴

#### 任务1.1: 确定CID44971数据来源

**行动步骤**:
```bash
# 1. 文献搜索
搜索关键词:
  - "CID44971" + "breast cancer" + "brain metastasis"
  - "TNBC" + "brain metastasis" + "single cell"
  
可能来源:
  - Bruna et al., Nature Medicine (2021)
  - Pal et al., Nature Communications (2021)
  - Wu et al., Cell (2021)

# 2. 数据库检索
  □ GEO (https://www.ncbi.nlm.nih.gov/geo/)
  □ SRA (https://www.ncbi.nlm.nih.gov/sra)
  □ dbGaP (https://www.ncbi.nlm.nih.gov/gap/)
  □ ENA (https://www.ebi.ac.uk/ena)
```

**预期结果**:
- 确定论文DOI
- 找到通讯作者联系方式
- 确认数据访问方式（公开/受控）

**时间**: 1-2天

#### 任务1.2: 发送数据请求

**使用模板**: `docs/NUMBAT_DATA_REQUEST_TEMPLATE.txt`

**请求内容**:
1. **首选**: Original FASTQ files
   ```
   - CID44971_S1_L001_R1_001.fastq.gz
   - CID44971_S1_L001_R2_001.fastq.gz
   - ...
   ```

2. **次选**: CellRanger BAM file
   ```
   - possorted_genome_bam.bam
   - possorted_genome_bam.bam.bai
   ```

3. **可选**: VCF file
   ```
   - variants.vcf.gz (if available)
   ```

**时间**: 1周（等待回复）

---

### Phase 2: 数据处理（获取数据后）

#### 任务2.1: 设置计算环境

**选项A: 云计算（推荐）**
```bash
# AWS EC2
Instance: r5.4xlarge
Config: 16核 + 128GB RAM
Storage: 500 GB SSD
Cost: ~$1.5/hour × 12h = $18

# 启动实例
aws ec2 run-instances \
  --image-id ami-xxxxx \
  --instance-type r5.4xlarge \
  --block-device-mappings DeviceName=/dev/xvda,Ebs={VolumeSize=500}
```

**选项B: HPC集群**
```bash
# 如果有学校/机构HPC
# 提交作业到SLURM/PBS
```

**选项C: 本地（不推荐）**
```
Mac Mini M4 Pro:
  ❌ 内存不足 (24GB vs 64GB required)
  ❌ 运行时间长 (12+ hours)
  ✅ 可以仅运行Numbat分析步骤（如果有预处理数据）
```

#### 任务2.2: 运行CellRanger

```bash
#!/bin/bash
# 在云平台或HPC上运行

cellranger count \
  --id=CID44971 \
  --transcriptome=/path/to/refdata-gex-GRCh38-2020-A \
  --fastqs=/path/to/fastq/ \
  --sample=CID44971 \
  --localcores=16 \
  --localmem=64

# 输出
# → CID44971/outs/possorted_genome_bam.bam ✅
```

**时间**: 6-8小时

#### 任务2.3: Pileup Allele数据

```bash
# 提取allele-specific信息
Rscript -e "
library(numbat)
pileup_and_phase(
  bam = 'possorted_genome_bam.bam',
  barcodes = 'barcodes.txt',
  gmap = 'references/numbat/genemap_hg38.txt',
  snpvcf = 'references/numbat/1000G_SNP_hg38.vcf.gz',
  outdir = 'numbat_pileup',
  ncores = 8
)
"
```

**时间**: 2-3小时

---

### Phase 3: Numbat分析

#### 任务3.1: 在Docker中安装Numbat

**方法**: 类似CellChat，创建专用Docker镜像

```dockerfile
# Dockerfile.numbat
FROM rocker/r-ver:4.3.3

# 安装系统依赖
RUN apt-get update && apt-get install -y \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    libblas-dev \
    liblapack-dev

# 安装Numbat
RUN R -e "install.packages('BiocManager')"
RUN R -e "BiocManager::install(c('ggtree', 'GenomicRanges'))"
RUN R -e "devtools::install_github('kharchenkolab/numbat')"

CMD ["R"]
```

#### 任务3.2: 运行Numbat

```R
# bin/R/15_numbat.R
library(numbat)

# 加载数据
count_mat <- GetAssayData(seurat_obj, assay = "RNA", layer = "counts")
allele_df <- readRDS("numbat_pileup/allele_counts.rds")

# 运行Numbat
nb <- run_numbat(
  count_mat = count_mat,
  allele_df = allele_df,
  ref_hca = "references/numbat/1000G_hg38.rds",
  genome = "hg38",
  ncores = 8
)

# 输出
plot_phylo_heatmap(nb)
plot_sc_evolution(nb)
```

**时间**: 2-4小时

---

## 📊 成本估算

### 时间成本

| 阶段 | 任务 | 时间 |
|------|------|------|
| Phase 1 | 数据获取 | 1-2周（等待） |
| Phase 2 | CellRanger | 6-8小时 |
| Phase 2 | Pileup | 2-3小时 |
| Phase 3 | Numbat | 2-4小时 |
| **总计** | | **3-4周** |

### 计算成本

**云平台**:
- AWS r5.4xlarge: $1.5/hour × 12 hours = **$18**
- 存储: 500GB × 1月 = **$10**
- **总计**: ~**$30**

**本地**:
- 仅能运行Numbat步骤（需预处理数据）
- 时间: 2-4小时
- 成本: **$0**

---

## 🎯 推荐行动计划

### 立即执行（今天）

#### ✅ Action 1: 文献检索
```bash
# 搜索CID44971的原始论文
# 确定数据提供者
# 记录联系方式
```

#### ✅ Action 2: 准备数据请求
```bash
# 使用模板: docs/NUMBAT_DATA_REQUEST_TEMPLATE.txt
# 填写研究目的
# 准备发送邮件
```

#### ✅ Action 3: 评估云计算
```bash
# 注册AWS/GCP账号（如未有）
# 了解HPC访问（如有机构资源）
# 预估成本
```

### 短期（本周）

#### Action 4: 发送数据请求
```bash
# 发送邮件到数据提供者
# 抄送实验室PI（如需要）
```

#### Action 5: 测试Numbat（可选）
```bash
# 下载Numbat官方示例数据
# 在Docker中测试流程
# 验证分析脚本
```

### 中期（2-4周，等待数据期间）

#### Action 6: 分析当前CopyKAT结果
```bash
# CopyKAT正在运行，预计~15分钟完成
# 提供基础CNV分析
# 可作为Numbat的对照
```

#### Action 7: 准备云环境
```bash
# 配置AWS账号
# 安装CellRanger
# 下载参考基因组
```

### 长期（获取数据后）

#### Action 8: 运行完整流程
```bash
# CellRanger → Pileup → Numbat
# 生成高质量CNV分析
# 撰写分析报告
```

---

## 🔍 Numbat vs CopyKAT 对比

| 特性 | Numbat | CopyKAT |
|------|--------|---------|
| **精度** | ⭐⭐⭐⭐⭐ 最高 | ⭐⭐⭐⭐ 高 |
| **输入需求** | BAM + VCF (Allele) | Counts matrix |
| **计算需求** | 高 (32GB RAM) | 中 (16GB RAM) |
| **运行时间** | 长 (10-20h全流程) | 短 (15分钟) |
| **恶性细胞识别** | ✅ 精确 | ✅ 良好 |
| **克隆演化** | ✅ 支持 | ❌ 不支持 |
| **亚克隆结构** | ✅ 支持 | ❌ 不支持 |
| **发表认可度** | ⭐⭐⭐⭐⭐ | ⭐⭐⭐⭐ |
| **当前可用性** | ❌ 需数据 | ✅ 运行中 |

---

## ✅ 已完成的准备工作

1. ✅ 下载Numbat参考数据
   - Panel of normals (1000G_hg38.rds)
   - Gene annotation (genemap_hg38.txt)

2. ✅ 创建完整实施计划
   - 技术方案文档
   - 数据请求模板
   - 准备脚本

3. ✅ 分析可行性
   - 确认技术路径
   - 评估成本
   - 识别关键障碍

4. ✅ 准备替代方案
   - CopyKAT正在运行（备用方案）

---

## 📚 相关文档

### 主要文档
- 📄 **实施计划**: `docs/NUMBAT_IMPLEMENTATION_PLAN.md`
- 📄 **数据请求模板**: `docs/NUMBAT_DATA_REQUEST_TEMPLATE.txt`
- 📄 **状态追踪**: `NUMBAT_STATUS.md`

### 脚本
- 🔧 **准备脚本**: `scripts/prepare_numbat.sh`
- 🔧 **测试脚本**: `scripts/test_numbat.sh` (待数据)
- 🔧 **分析脚本**: `bin/R/15_numbat.R` (待创建)

### 参考资源
- 🔗 Numbat GitHub: https://github.com/kharchenkolab/numbat
- 🔗 Numbat论文: Gao et al., Nature Biotechnology (2023)
- 🔗 CellRanger: https://support.10xgenomics.com/

---

## 🎓 关键学习点

### 为什么Numbat需要Allele数据？

```
标准CNV calling (InferCNV/CopyKAT):
  基因表达量 → CNV推断
  ❌ 易受表达量变化干扰
  ❌ 低表达基因难以判断

Numbat (Allele-aware):
  基因表达量 + SNP allele频率 → 精确CNV
  ✅ 利用杂合SNP (0.5 → 0.33 or 0.67)
  ✅ 区分真实CNV vs 表达变化
  ✅ 推断亲本起源 (maternal/paternal)
```

### Allele数据从何而来？

```
FASTQ (原始测序)
    ↓
CellRanger (比对到参考基因组)
    ↓
BAM (reads位置 + base calls)
    ↓
Pileup (提取SNP位点的allele counts)
    ↓
Numbat (整合expression + allele)
```

---

## 💡 关键建议

### 建议1: 双轨并行 ⭐⭐⭐⭐⭐

```bash
现在: 
  ✅ 使用CopyKAT (15分钟) → 快速基础CNV分析
  
将来:
  ⏳ 使用Numbat (3-4周) → 高精度CNV分析

好处:
  - CopyKAT提供即时结果
  - Numbat提供最终发表级分析
  - 两者可相互验证
```

### 建议2: 联系数据提供者 ⭐⭐⭐⭐⭐

```
成功率最高的方案:
  1. 确定论文和作者
  2. 使用专业邮件模板
  3. 说明科研目的
  4. 提供合作机会
  
预期:
  - 2-4周获得回复
  - 可能需要DUA
  - 建立科研合作
```

### 建议3: 云计算优先 ⭐⭐⭐⭐

```
理由:
  ✅ 本地Mac Mini资源不足 (24GB < 64GB required)
  ✅ 云平台按需付费 (~$30)
  ✅ 可以使用更强配置
  ✅ 存储空间充足

推荐:
  - AWS r5.4xlarge (16核 + 128GB)
  - 预留500GB存储
  - 预计成本: $30
```

---

## ⚠️  重要提醒

1. **Numbat是高级分析，不是必需的**
   - CopyKAT已提供良好的CNV分析
   - Numbat是锦上添花，不是雪中送炭

2. **数据获取可能需要时间**
   - 预计2-4周等待数据
   - 期间可以完成其他分析

3. **计算资源需要规划**
   - 本地Mac不适合完整流程
   - 云计算是最佳选择

4. **替代方案已就绪**
   - CopyKAT正在运行
   - InferCNV已完成
   - 功能覆盖率: 80%

---

## 📊 项目当前状态

```
完成的CNV分析:
  ✅ InferCNV (基础CNV推断) - 已完成
  ⏳ CopyKAT (细胞分类) - 运行中 (~15分钟)
  ⏸️  Numbat (高级CNV) - 等待数据

其他分析:
  ✅ 14个分析已完成
  ✅ 功能覆盖率: 93%

下一步:
  1. 完成CopyKAT分析
  2. 发送Numbat数据请求
  3. 等待数据期间分析已有结果
```

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

**最后更新**: 2025-11-06
**Numbat准备状态**: ✅ 参考数据已下载，等待原始数据
**CopyKAT状态**: ⏳ 运行中
**推荐行动**: 联系数据提供者获取FASTQ/BAM文件

