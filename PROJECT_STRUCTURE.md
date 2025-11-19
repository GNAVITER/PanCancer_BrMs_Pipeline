# 项目结构说明

## 📁 目录组织

```
PanCancer_BrMs_Pipeline/
│
├── README.md                    # 项目主文档
├── README_CN.md                 # 中文文档
├── QUICKSTART.md                # 快速开始指南
├── PROJECT_SUMMARY.md           # 项目总结
├── main.nf                      # Nextflow 主流程
├── nextflow.config              # Nextflow 配置
│
├── environments/                # 环境配置
│   ├── setup_environments.sh    # 一键安装脚本
│   ├── python_bioinfo.yml       # Python 环境定义
│   ├── r_bioinfo.yml            # R 环境定义
│   └── README.md                # 环境设置指南
│
├── docker/                      # Docker 方案
│   ├── Dockerfile.cellchat      # CellChat 镜像
│   ├── Dockerfile.complete      # 完整环境镜像
│   ├── docker-compose.yml       # Docker Compose
│   ├── run_cellchat_docker.sh   # 启动 CellChat
│   └── README.md                # Docker 使用说明
│
├── bin/                         # 分析脚本
│   ├── R/                       # R 脚本
│   │   ├── 01_seurat_qc.R
│   │   ├── 03_liana.R
│   │   ├── 04_cellchat.R
│   │   ├── 05_nichenet.R
│   │   ├── 06_infercnv.R
│   │   └── 07_dorothea.R
│   ├── Python/                  # Python 脚本
│   │   ├── 02_scvi_integration.py
│   │   └── 08_pyscenic.py
│   └── utils/                   # 工具脚本
│       ├── convert_rds_to_h5ad.R
│       └── convert_h5ad_to_rds.py
│
├── modules/                     # Nextflow 模块
│
├── conf/                        # 配置文件
│   └── base.config
│
├── scripts/                     # 辅助脚本
│   └── test_pipeline.sh
│
├── docs/                        # 文档
│   ├── TOOLS.md
│   └── DATA_FLOW.md
│
├── input/                       # 输入数据
│   └── samplesheet.csv
│
├── results/                     # 输出结果
│
└── work/                        # Nextflow 工作目录
```

---

## 🚀 快速开始

### 1. 设置环境

```bash
cd environments
bash setup_environments.sh
```

### 2. 准备数据

编辑 `input/samplesheet.csv`，指定您的数据路径。

### 3. 运行分析

```bash
nextflow run main.nf \
  --input input/samplesheet.csv \
  --outdir results
```

---

## 📚 核心文档

| 文档 | 说明 |
|-----|------|
| `README.md` | 项目主文档，完整说明 |
| `QUICKSTART.md` | 快速开始，逐步指南 |
| `PROJECT_SUMMARY.md` | 项目总结，工具列表 |
| `environments/README.md` | 环境设置详细指南 |
| `docker/README.md` | Docker 使用说明 |
| `docs/TOOLS.md` | 工具详细说明 |
| `docs/DATA_FLOW.md` | 数据流程说明 |

---

## 🔧 关键组件

### 环境管理
- **位置**: `environments/`
- **核心文件**: `setup_environments.sh`
- **功能**: 一键创建 R 和 Python 环境，安装所有依赖

### Docker 方案
- **位置**: `docker/`
- **用途**: CellChat 无法原生安装时的替代方案
- **启动**: `bash docker/run_cellchat_docker.sh`

### 分析脚本
- **位置**: `bin/R/` 和 `bin/Python/`
- **编号**: 按分析流程顺序编号 (01-08)
- **可独立运行**: 每个脚本都可单独执行

### Nextflow 流程
- **主文件**: `main.nf`
- **配置**: `nextflow.config`
- **模块化**: 使用 DSL2 语法

---

## 📊 已安装工具

### R 环境 (pancancer_r)
1. Seurat v5 - 单细胞 QC & 聚类
2. InferCNV - 拷贝数变异
3. edgeR - 差异表达
4. NicheNet - 细胞通讯
5. DoRothEA - 转录因子活性
6. SeuratDisk - 数据转换

### Python 环境 (pancancer_python)
1. scanpy - 单细胞分析
2. scvi-tools - 批次矫正
3. pySCENIC - 基因调控网络
4. CellPhoneDB - 细胞通讯
5. liana-py - 多方法 CCC

### Docker (CellChat)
- 使用 `docker/run_cellchat_docker.sh` 启动

---

## 🎯 使用流程

```bash
# 1. 激活环境
conda activate pancancer_r        # R 分析
conda activate pancancer_python   # Python 分析

# 2. 运行单个步骤
Rscript bin/R/01_seurat_qc.R --input data/ --output results/01_qc

# 3. 运行完整流程
nextflow run main.nf --input input/samplesheet.csv

# 4. 使用 CellChat (Docker)
bash docker/run_cellchat_docker.sh
```

---

## 📝 注意事项

1. **环境隔离**: R 和 Python 环境完全独立
2. **数据转换**: 使用 `bin/utils/` 中的脚本在 RDS 和 H5AD 之间转换
3. **CellChat**: 必须使用 Docker，无法原生安装
4. **InferCNV**: 已成功安装在 R 环境中

---

更多详细信息请查看各个目录中的 README 文件。

