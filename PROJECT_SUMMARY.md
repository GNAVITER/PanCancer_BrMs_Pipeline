# 🎯 项目搭建总结

## 已完成的架构搭建

### ✅ 1. 项目结构（符合nf-core标准）

```
PanCancer_BrMs_Pipeline/
├── bin/                    # 可执行脚本
│   ├── R/                  # R分析脚本（7个）
│   │   ├── 01_seurat_qc.R
│   │   ├── 03_liana.R
│   │   ├── 04_cellchat.R
│   │   ├── 05_nichenet.R
│   │   ├── 06_infercnv.R
│   │   └── 07_dorothea.R
│   ├── Python/             # Python分析脚本（2个）
│   │   ├── 02_scvi_integration.py
│   │   └── 08_pyscenic.py
│   └── utils/              # 工具脚本（2个）
│       ├── convert_rds_to_h5ad.R
│       └── convert_h5ad_to_rds.py
├── environments/           # Conda环境
│   ├── r_bioinfo.yml       # R环境定义
│   ├── python_bioinfo.yml  # Python环境定义
│   └── setup_environments.sh
├── conf/                   # 配置文件
│   └── base.config         # 资源分配
├── input/                  # 输入数据
│   └── samplesheet.csv     # 样本表（已配置CID44971）
├── docs/                   # 文档
│   ├── TOOLS.md            # 工具详细说明
│   └── DATA_FLOW.md        # 数据流转说明
├── scripts/                # 辅助脚本
│   └── test_pipeline.sh    # 测试脚本
├── main.nf                 # 主工作流
├── nextflow.config         # Nextflow配置
├── README.md               # 主文档
├── QUICKSTART.md           # 快速开始指南
└── .gitignore              # Git忽略文件
```

---

## 📦 已实现的8个核心工具

| # | 工具 | 语言 | 功能 | 脚本路径 | 状态 |
|---|------|------|------|---------|------|
| 1 | **Seurat v5** | R | QC + 聚类 | `bin/R/01_seurat_qc.R` | ✅ |
| 2 | **scVI** | Python | 批次校正/整合 | `bin/Python/02_scvi_integration.py` | ✅ |
| 3 | **LIANA** | R | 多方法细胞通讯 | `bin/R/03_liana.R` | ✅ |
| 4 | **CellChat** | R | 通讯网络分析 | `bin/R/04_cellchat.R` | ✅ |
| 5 | **NicheNet** | R | 配体-靶基因预测 | `bin/R/05_nichenet.R` | ✅ |
| 6 | **InferCNV** | R | CNV推断 | `bin/R/06_infercnv.R` | ✅ |
| 7 | **DoRothEA** | R | TF活性推断 | `bin/R/07_dorothea.R` | ✅ |
| 8 | **pySCENIC** | Python | GRN推断 | `bin/Python/08_pyscenic.py` | ✅ |

**额外工具**:
- RDS ↔ H5AD 格式转换（2个脚本）

---

## 🔧 技术实现亮点

### 1. 模块化设计
- 每个工具独立封装为单一脚本
- 统一的输入/输出接口
- 易于维护和扩展

### 2. 格式互转
- 无缝RDS（Seurat）↔ H5AD（AnnData）转换
- 保留所有元数据和降维信息
- 使用`sceasy`和`anndata2ri`

### 3. 资源优化
- 针对Mac M4 Pro 24GB内存优化
- 单任务最大内存≤16GB
- 支持失败重试（max 3次）

### 4. 可重复性
- Conda环境锁定版本
- Nextflow缓存机制（`-resume`）
- 详细的执行日志

---

## 📊 测试数据配置

### CID44971样本信息

| 属性 | 值 |
|------|-----|
| 样本ID | CID44971 |
| 癌症类型 | TNBC（三阴性乳腺癌） |
| 组织来源 | 脑转移瘤 |
| 细胞数 | ~8000 |
| 基因数 | ~20000 |
| 数据格式 | 10x mtx + metadata |

### 已配置的细胞类型

从`metadata.csv`中提取：
- **Endothelial** - 内皮细胞（可作为InferCNV参考）
- **T cells** - T细胞
- **Cancer cells** - 癌细胞
- **Fibroblasts** - 成纤维细胞
- **Myeloid** - 髓系细胞

---

## 🚀 下一步操作

### 立即可执行的任务

#### 1. 安装环境（~30分钟）
```bash
cd /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline
bash environments/setup_environments.sh
```

#### 2. 测试脚本（可选）
```bash
bash scripts/test_pipeline.sh
```

#### 3. 运行完整管道（~2.5-4小时）
```bash
nextflow run main.nf -profile conda -resume
```

#### 4. 查看结果
```bash
# 打开执行报告
open results/pipeline_info/execution_report.html

# 浏览结果目录
ls -R results/CID44971/
```

---

## 🎓 学习资源

### 文档导航

1. **入门**: `README.md` - 项目概览和安装
2. **快速开始**: `QUICKSTART.md` - 10分钟快速上手
3. **工具说明**: `docs/TOOLS.md` - 每个工具的详细配置
4. **数据流转**: `docs/DATA_FLOW.md` - 格式转换和并行策略

### 关键命令速查

```bash
# 环境管理
conda activate pancancer_r      # 激活R环境
conda activate pancancer_python # 激活Python环境

# 管道运行
nextflow run main.nf -profile conda -resume  # 运行并从断点续传
nextflow clean -f                             # 清理缓存

# 禁用特定工具
nextflow run main.nf --run_infercnv false --run_pyscenic false

# 修改资源限制
nextflow run main.nf --max_memory 16.GB --max_cpus 4

# 查看配置
nextflow config main.nf  # 显示最终配置
```

---

## ⚠️ 已知限制与注意事项

### 1. 数据要求
- ⚠️ **必须**有细胞类型注释（在metadata中）
- ⚠️ NicheNet需要预先定义sender/receiver细胞类型
- ⚠️ InferCNV需要足够的参考细胞（推荐≥100）

### 2. 硬件限制（Mac M4 Pro）
- ⚠️ InferCNV可能接近24GB内存上限
- ⚠️ pySCENIC在8000细胞上结果可能不够稳健（推荐≥10k）
- ⚠️ 某些工具不支持ARM64原生（使用Conda兼容层）

### 3. 功能限制
- ⚠️ pySCENIC当前为简化版（无cisTarget motif enrichment）
- ⚠️ 单样本数据无法充分展示scVI批次校正能力
- ⚠️ 未包含RNA velocity（需要spliced/unspliced counts）

### 4. 时间估算
- **首次运行**: 需下载并安装R包（CellChat, LIANA等）→ 增加30-60分钟
- **后续运行**: 如果使用`-resume`，已完成步骤会跳过

---

## 🔧 故障排除速查

| 问题 | 可能原因 | 解决方案 |
|------|---------|---------|
| `conda: command not found` | Conda未安装或未初始化 | 安装Miniconda + `conda init` |
| `nextflow: command not found` | Nextflow未安装 | `curl -s https://get.nextflow.io \| bash` |
| 内存溢出（Exit 137） | 任务超过24GB限制 | 禁用InferCNV或减少细胞数 |
| CellChat安装失败 | GitHub连接问题 | 手动安装：`devtools::install_github("sqjin/CellChat")` |
| RDS转换失败 | `anndata2ri`未正确安装 | `pip install anndata2ri` |
| Nextflow卡住 | 等待用户确认 | 检查是否有交互提示 |

---

## 📈 性能优化建议

### 针对Mac M4 Pro

1. **并行化**:
   ```bash
   # 允许更多并行任务（如果内存允许）
   nextflow run main.nf -profile conda \
     -queueSize 4  # 同时运行4个任务
   ```

2. **减少内存使用**:
   ```bash
   # 禁用最耗内存的工具
   nextflow run main.nf \
     --run_infercnv false \
     --run_pyscenic false
   ```

3. **增量运行**:
   ```bash
   # 第一阶段：仅R分析
   nextflow run main.nf \
     --run_scvi false \
     --run_pyscenic false
   
   # 第二阶段：添加Python分析
   nextflow run main.nf -resume
   ```

---

## 📝 待扩展功能（未来版本）

### 优先级高
- [ ] 添加伪时序分析（Monocle3/Palantir）
- [ ] 完整pySCENIC（含cisTarget数据库）
- [ ] 自动化报告生成（Quarto/RMarkdown）

### 优先级中
- [ ] Docker镜像构建
- [ ] 多样本批次校正（scVI完整功能）
- [ ] 细胞注释自动化（SingleR/CellTypist）

### 优先级低
- [ ] 云端部署配置（AWS/GCP）
- [ ] GUI界面
- [ ] 实时进度监控

---

## 🙏 致谢

本项目整合了以下优秀工具：
- **Seurat** (Satija Lab)
- **scVI** (Yosef Lab)
- **LIANA** (Saez-Rodriguez Lab)
- **CellChat** (Jin Lab)
- **NicheNet** (Saeys Lab)
- **InferCNV** (Broad Institute)
- **DoRothEA** (Saez-Rodriguez Lab)
- **pySCENIC** (Aerts Lab)

感谢Nextflow和nf-core社区提供的最佳实践！

---

## 📧 支持与反馈

遇到问题？
1. 查看`QUICKSTART.md`故障排除章节
2. 检查`docs/TOOLS.md`工具配置
3. 运行`bash scripts/test_pipeline.sh`诊断环境
4. 查看`.nextflow.log`获取详细错误信息

---

**项目版本**: 0.1.0  
**搭建完成日期**: 2025-11-05  
**状态**: ✅ 已完成架构搭建，准备运行测试

---

## ✨ 立即开始

```bash
# 1. 进入项目目录
cd /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline

# 2. 安装环境（首次运行）
bash environments/setup_environments.sh

# 3. 运行管道
nextflow run main.nf -profile conda -resume

# 4. 查看结果
open results/pipeline_info/execution_report.html
```

**祝分析顺利！** 🚀



