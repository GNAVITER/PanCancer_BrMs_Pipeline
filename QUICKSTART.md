# 🚀 Quick Start Guide

快速上手指南 - 10分钟内运行您的第一个分析

## ⚡ 最快路径（测试数据）

### 1. 安装环境（首次运行，~20分钟）

```bash
cd /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline

# 🚀 推荐：使用分步安装脚本（更快更稳定）
bash environments/install_step_by_step.sh

# 或使用原始脚本（可能较慢）
# bash environments/setup_environments.sh
```

等待安装完成后，您将看到：
```
✅ 安装完成!
```

**⚠️ 如果安装卡住**，请查看 `environments/INSTALLATION_GUIDE.md` 获取解决方案

### 2. 验证安装

```bash
# 激活R环境并检查
conda activate pancancer_r
Rscript -e "library(Seurat); library(CellChat); library(liana)"

# 激活Python环境并检查
conda activate pancancer_python
python -c "import scanpy; import scvi; print('All good!')"

# 退出环境
conda deactivate
```

### 3. 运行测试管道

```bash
# 安装Nextflow（如果没有）
curl -s https://get.nextflow.io | bash
sudo mv nextflow /usr/local/bin/

# 运行完整管道
nextflow run main.nf -profile conda -resume
```

### 4. 查看结果

```bash
# 结果将保存在
ls -lh results/CID44971/

# 查看执行报告
open results/pipeline_info/execution_report.html
```

---

## 📋 分步骤运行（调试模式）

如果您想逐步测试每个工具：

### Step 1: 仅运行Seurat QC

```bash
nextflow run main.nf \
  -profile conda \
  --run_scvi false \
  --run_liana false \
  --run_cellchat false \
  --run_nichenet false \
  --run_infercnv false \
  --run_dorothea false \
  --run_pyscenic false
```

### Step 2: 添加细胞通讯分析

```bash
nextflow run main.nf \
  -profile conda \
  --run_liana true \
  --run_cellchat true \
  --run_scvi false \
  --run_pyscenic false \
  -resume
```

### Step 3: 运行完整分析

```bash
nextflow run main.nf -profile conda -resume
```

---

## 🔍 手动测试单个脚本

### 测试Seurat QC

```bash
conda activate pancancer_r

Rscript bin/R/01_seurat_qc.R \
  CID44971 \
  /Users/khugjil-devstation/Downloads/google-chrome/CID44971 \
  /Users/khugjil-devstation/Downloads/google-chrome/CID44971/metadata.csv \
  test_seurat.rds
```

### 测试RDS转H5AD

```bash
Rscript bin/utils/convert_rds_to_h5ad.R \
  test_seurat.rds \
  test_data.h5ad
```

### 测试scVI

```bash
conda activate pancancer_python

python bin/Python/02_scvi_integration.py \
  test_data.h5ad \
  test_scvi.h5ad \
  null \
  30
```

### 测试LIANA

```bash
conda activate pancancer_r

Rscript bin/R/03_liana.R \
  test_seurat.rds \
  liana_output \
  celltype_major
```

---

## ⏱️ 预计运行时间（Mac M4 Pro 24GB）

| 步骤 | 时间 | 内存 |
|------|------|------|
| Seurat QC | 5-10 min | ~6 GB |
| RDS→H5AD转换 | 1-2 min | ~4 GB |
| scVI | 15-30 min | ~8 GB |
| LIANA | 10-15 min | ~6 GB |
| CellChat | 15-25 min | ~8 GB |
| NicheNet | 10-15 min | ~6 GB |
| InferCNV | 30-60 min | ~12 GB |
| DoRothEA | 5-10 min | ~6 GB |
| pySCENIC | 45-90 min | ~10 GB |
| **总计** | **2.5-4 hours** | **峰值 ~16 GB** |

---

## 🛠️ 常见问题速查

### Q1: Conda环境激活失败

```bash
# 初始化conda
conda init zsh  # 或 bash
# 重启终端后再试
```

### Q2: Nextflow找不到

```bash
# 检查PATH
echo $PATH

# 手动添加到PATH
export PATH=$PATH:/usr/local/bin
```

### Q3: 内存不足

```bash
# 减少内存使用
nextflow run main.nf \
  --max_memory 16.GB \
  --run_infercnv false \  # InferCNV最耗内存
  --run_pyscenic false    # pySCENIC次耗内存
```

### Q4: 查看实时日志

```bash
# 另开终端监控
tail -f .nextflow.log
```

### Q5: 清理重新开始

```bash
# 清理工作目录（保留结果）
rm -rf work/ .nextflow*

# 重新运行
nextflow run main.nf -profile conda
```

---

## 📊 快速检查结果

### 1. Seurat聚类图

```bash
# 打开PDF（Mac）
open results/CID44971/01_seurat/*.pdf
```

### 2. LIANA细胞通讯

```bash
# 查看top交互
head -20 results/CID44971/03_liana/liana_top_interactions.csv
```

### 3. CellChat网络

```bash
open results/CID44971/04_cellchat/cellchat_circle_plot.pdf
```

### 4. InferCNV热图

```bash
open results/CID44971/06_infercnv/infercnv.png
```

---

## 🎓 下一步

1. **探索结果**：查看各个输出目录
2. **自定义参数**：编辑 `nextflow.config`
3. **添加样本**：更新 `input/samplesheet.csv`
4. **深入分析**：在R/Python中加载RDS/H5AD文件

---

## 💡 专业提示

### 使用tmux运行长任务

```bash
# 安装tmux
brew install tmux

# 创建会话
tmux new -s pipeline

# 运行管道
nextflow run main.nf -profile conda -resume

# 分离会话：Ctrl+B 然后按 D
# 重新连接：tmux attach -t pipeline
```

### 监控资源使用

```bash
# 安装htop
brew install htop

# 监控
htop
```

### 保存环境信息（用于发表）

```bash
conda activate pancancer_r
conda list > conda_r_env.txt

conda activate pancancer_python
conda list > conda_python_env.txt
```

---

**准备好了吗？运行您的第一个分析！** 🚀

```bash
nextflow run main.nf -profile conda -resume
```

