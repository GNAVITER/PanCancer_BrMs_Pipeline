# miloR 差异丰度分析可行性报告

**分析时间**: 2025-11-06  
**数据**: CID44971 (TNBC BrMs, 单样本)  
**miloR版本**: 1.10.0 (已在Docker中安装)

---

## 📊 执行状态

```
miloR包安装状态: ✅ 已在Docker环境安装 (v1.10.0)
miloR分析执行状态: ❌ 未执行
原因: 当前数据不满足miloR的核心应用场景
```

---

## 🔍 miloR 输入要求分析

### 官方API要求

```r
# miloR标准工作流程
library(miloR)

# 1. 创建Milo对象（SingleCellExperiment格式）
milo_obj <- Milo(sce)

# 2. 构建KNN图
milo_obj <- buildGraph(milo_obj, k = 10, d = 30)

# 3. 定义细胞邻域
milo_obj <- makeNhoods(milo_obj, prop = 0.1, k = 10, d = 30)

# 4. 计算邻域内细胞数量
milo_obj <- countCells(milo_obj, 
                       meta.data = metadata, 
                       sample = "sample_id")

# 5. 差异丰度检测 ⚠️ 核心步骤
da_results <- testNhoods(milo_obj, 
                         design = ~ condition,  # ❌ 需要条件变量
                         design.df = metadata)
```

### 必需的3项输入

| 输入 | 描述 | 您的数据状态 | 结果 |
|------|------|------------|------|
| **1. 表达矩阵** | 基因×细胞的counts矩阵 | ✅ 有（7978细胞×19456基因） | ✅ |
| **2. 降维结果** | PCA/UMAP嵌入向量 | ✅ 有（50个PCA维度，UMAP） | ✅ |
| **3. 实验设计** | 不同条件/样本的分组 | ❌ **只有1个样本** | ❌ |

---

## 📁 当前数据情况

### 样本信息

```
样本数量: 1个
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
样本ID: CID44971
细胞数: 7978
类型: TNBC Brain Metastasis (单样本)

问题: miloR设计用于比较≥2个条件/样本
现状: 无法进行条件间比较
```

### 可用的分组变量

```
元数据列名:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
1. orig.ident         → CID44971 (单一值) ❌
2. celltype_major     → 9种细胞类型 ⚠️
3. seurat_clusters    → 多个聚类 ⚠️
4. subtype            → 未检查
5. celltype_minor     → 细分类型 ⚠️
6. copykat.pred       → aneuploid/diploid ⚠️ (如果已添加)

细胞类型分布:
  - T-cells: 4366 (54.7%)
  - Cancer Epithelial: 886 (11.1%)
  - Normal Epithelial: 735 (9.2%)
  - Myeloid: 684 (8.6%)
  - CAFs: 582 (7.3%)
  - B-cells: 369 (4.6%)
  - Endothelial: 217 (2.7%)
  - PVL: 91 (1.1%)
  - Plasmablasts: 48 (0.6%)
```

---

## ⚠️ 不可行性分析

### 为什么当前数据无法标准使用miloR？

#### 1. 缺乏生物学条件对比 ❌

```
miloR的核心目的:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
检测"不同条件"下细胞群体丰度的变化

典型应用场景:
  ✅ 治疗 vs 对照（2个条件）
  ✅ 疾病 vs 健康（2个条件）
  ✅ 时间点1 vs 时间点2（2个条件）
  ✅ 患者A vs 患者B vs 患者C（3+个样本）

您的数据:
  ❌ 单一样本（CID44971）
  ❌ 无实验条件分组
  ❌ 无对照样本
  ❌ 无时间序列
```

#### 2. 统计检验要求不满足 ❌

```
差异丰度统计模型:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
miloR使用负二项广义线性模型 (GLM):

  count ~ condition + covariates

需要:
  1. 每个条件至少1个样本（最好≥3个生物学重复）
  2. 条件间的细胞数量对比
  3. 足够的统计功效（power）

当前数据:
  ❌ 只有1个条件（CID44971）
  ❌ 无重复样本
  ❌ 无法拟合GLM
  ❌ p值无意义
```

#### 3. 生物学问题不匹配 ❌

```
miloR回答的问题:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
"哪些细胞邻域在不同条件下丰度显著改变？"

例如:
  • 治疗后T细胞浸润增加的区域
  • 疾病进展中CAFs富集的邻域
  • 不同患者间免疫微环境的差异

您的数据可回答的问题:
  • 不同细胞类型的空间分布（用Seurat即可）
  • 细胞类型比例（简单统计）
  • CNV异常细胞的分布（CopyKAT已做）

→ miloR的优势无法发挥
```

---

## 🔄 变通方案（技术可行但意义有限）

### 方案1: 使用细胞类型作为"伪条件" ⚠️

```r
# 技术上可以这样做，但生物学意义有限
design_df <- data.frame(
  sample = rep("CID44971", 9),
  condition = c("T-cells", "Cancer", "CAFs", ...)  # 用细胞类型
)

# 问题:
# 1. 违反了miloR的设计初衷
# 2. 结果难以解释（细胞类型本身就是分组）
# 3. 统计假设不成立
```

**生物学意义**: ⭐ 极低  
**推荐度**: ❌ 不推荐

### 方案2: 基于Aneuploid/Diploid分组 ⚠️

```r
# 如果CopyKAT结果已添加到metadata
design_df <- data.frame(
  sample = "CID44971",
  condition = c("aneuploid", "diploid")
)

# 优点:
# ✅ 有一定生物学意义（正常vs异常）
# ✅ 可以检测"aneuploid富集的邻域"

# 问题:
# ❌ 仍然是单样本，统计功效低
# ⚠️ 更适合用简单统计检验
```

**生物学意义**: ⭐⭐⭐ 中等  
**推荐度**: ⚠️ 可尝试，但简单方法更好

### 方案3: 等待多样本数据 ✅ **推荐**

```
当您收集到更多样本时:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
理想设置:
  • CID44971 (TNBC BrMs) + CID44972 + CID44973
  • 或: 原发肿瘤 vs 脑转移
  • 或: 不同亚型 (TNBC vs HER2+ vs Luminal)

此时miloR的价值:
  ✅ 检测亚型间细胞微环境差异
  ✅ 识别富集/耗竭的细胞邻域
  ✅ 空间转录组学扩展
```

**生物学意义**: ⭐⭐⭐⭐⭐ 极高  
**推荐度**: ✅ 强烈推荐

---

## ✅ 当前数据的替代方案

### 简单有效的差异丰度分析

#### 方案A: 卡方检验（推荐）✅

```r
# 比较不同cluster中细胞类型的分布
library(ggplot2)

# 1. 构建列联表
contingency <- table(
  seurat_obj$seurat_clusters, 
  seurat_obj$celltype_major
)

# 2. 卡方检验
chisq_test <- chisq.test(contingency)
cat("p-value:", chisq_test$p.value)

# 3. 标准化残差（识别over/under-represented）
residuals <- chisq_test$stdres

# 4. 可视化
library(pheatmap)
pheatmap(residuals, 
         color = colorRampPalette(c("blue", "white", "red"))(100),
         main = "Standardized Residuals (Cell Type Enrichment)")

# 优点:
# ✅ 适合单样本
# ✅ 统计严谨
# ✅ 易于解释
# ✅ 计算快速
```

**推荐度**: ⭐⭐⭐⭐⭐

#### 方案B: Fisher精确检验 ✅

```r
# 两两比较（如Cancer vs Normal Epithelial）
cancer_cells <- seurat_obj@meta.data$celltype_major == "Cancer Epithelial"
normal_cells <- seurat_obj@meta.data$celltype_major == "Normal Epithelial"
aneuploid <- seurat_obj@meta.data$copykat.pred == "aneuploid"

# 构建2x2表
mat <- matrix(c(
  sum(cancer_cells & aneuploid),   # Cancer + Aneuploid
  sum(cancer_cells & !aneuploid),  # Cancer + Diploid
  sum(normal_cells & aneuploid),   # Normal + Aneuploid
  sum(normal_cells & !aneuploid)   # Normal + Diploid
), nrow = 2)

fisher.test(mat)

# 优点:
# ✅ 精确p值（小样本也可靠）
# ✅ 生物学意义明确
# ✅ 无需多样本
```

**推荐度**: ⭐⭐⭐⭐⭐

#### 方案C: 比例检验 ✅

```r
# 检验某细胞类型是否显著富集在aneuploid中
prop.test(
  x = c(sum(cancer & aneuploid), sum(cancer)),
  n = c(sum(aneuploid), nrow(metadata)),
  alternative = "greater"
)

# 优点:
# ✅ 简单直观
# ✅ 适合比例比较
```

**推荐度**: ⭐⭐⭐⭐

---

## 📊 推荐执行的分析

### 当前数据适合的分析（按优先级）

| 分析 | 工具 | 目的 | 状态 |
|------|------|------|------|
| **细胞类型比例** | 简单统计 | 描述性统计 | ✅ 可立即执行 |
| **Aneuploid富集** | Fisher检验 | 识别异常细胞分布 | ✅ 推荐执行 |
| **Cluster富集** | 卡方检验 | 细胞类型-聚类关联 | ✅ 推荐执行 |
| **空间共定位** | Seurat | 细胞类型邻近关系 | ✅ 可用Seurat |
| **miloR分析** | miloR | 差异丰度（需多样本） | ❌ 当前不适用 |

---

## 🎯 实施建议

### 立即可执行（推荐）

```bash
# 创建简单统计分析脚本
cat > bin/R/16_cell_abundance_tests.R <<'EOF'
#!/usr/bin/env Rscript

# 单样本差异丰度统计检验
# 适用于当前CID44971数据

library(Seurat)
library(ggplot2)
library(pheatmap)

# 加载数据
seurat <- readRDS("results/copykat_output/seurat_with_copykat.rds")

# 1. 卡方检验: 细胞类型 vs 聚类
contingency <- table(
  seurat$seurat_clusters, 
  seurat$celltype_major
)

chisq_result <- chisq.test(contingency)
print(chisq_result)

# 2. Fisher检验: Cancer vs Normal in Aneuploid
# ... (详细代码)

# 3. 可视化
# ... (热图, 条形图等)

# 保存结果
# ...
EOF

chmod +x bin/R/16_cell_abundance_tests.R
```

### 如果获得多样本（未来）

```bash
# 届时可执行标准miloR分析
cat > bin/R/17_milor_analysis.R <<'EOF'
#!/usr/bin/env Rscript

# miloR差异丰度分析
# 要求: ≥2个样本/条件

library(miloR)
library(SingleCellExperiment)

# 1. 转换为SCE格式
sce <- as.SingleCellExperiment(seurat)

# 2. 创建Milo对象
milo_obj <- Milo(sce)

# 3. 构建KNN图
milo_obj <- buildGraph(milo_obj, k = 10, d = 30)

# 4. 定义邻域
milo_obj <- makeNhoods(milo_obj, prop = 0.1)

# 5. 计数
milo_obj <- countCells(milo_obj, 
                       meta.data = metadata, 
                       sample = "sample_id")

# 6. 差异检测
da_results <- testNhoods(milo_obj, 
                         design = ~ condition,
                         design.df = design_df)

# 7. 可视化
plotNhoodGraphDA(milo_obj, da_results)
EOF
```

---

## 📚 miloR vs 替代方案对比

| 特性 | miloR | 卡方/Fisher检验 | Seurat标准分析 |
|------|-------|----------------|---------------|
| **最小样本数** | ≥2条件 | 1样本 | 1样本 |
| **统计模型** | GLM | 列联表 | 比例检验 |
| **空间信息** | KNN邻域 | 无 | 可选 |
| **计算复杂度** | 高 | 低 | 中 |
| **结果解释** | 中等 | 简单 | 简单 |
| **当前适用性** | ❌ | ✅ | ✅ |

---

## 💡 总结与建议

### 当前状态

```
miloR安装: ✅ 已在Docker安装 (v1.10.0)
miloR执行: ❌ 数据不满足要求（单样本）
替代方案: ✅ 多种简单统计方法可用
```

### 最终建议

#### 短期（当前数据）

```
1. ❌ 不执行miloR（数据不匹配）
2. ✅ 使用卡方检验分析细胞类型富集
3. ✅ 使用Fisher检验分析Aneuploid分布
4. ✅ 使用Seurat标准方法
```

#### 长期（多样本数据）

```
当收集到以下数据时，miloR价值巨大:
  • 多个患者样本
  • 配对的原发-转移样本
  • 治疗前后样本
  • 不同亚型样本

届时miloR可以:
  ✅ 识别疾病相关的细胞微环境变化
  ✅ 检测治疗响应的空间模式
  ✅ 发现亚型特异的免疫浸润
  → 发表高水平论文的关键分析
```

---

## 🔬 参考文献

1. **miloR原文**  
   Dann et al. (2022). *Nature Biotechnology*.  
   "Differential abundance testing on single-cell data using k-nearest neighbor graphs."

2. **适用场景**  
   - 多样本比较（患者间、条件间）
   - 空间转录组学
   - 时间序列单细胞数据

3. **替代方法文献**  
   - 卡方检验: 标准统计学教材
   - scCODA: Büttner et al. (2021). *Nature Communications*.

---

**创建时间**: 2025-11-06  
**适用数据**: 单样本 scRNA-seq  
**结论**: miloR当前不适用，推荐使用简单统计检验

**下一步**: 是否创建简单统计分析脚本？（5分钟完成）



