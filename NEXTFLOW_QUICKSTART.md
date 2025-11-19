# Nextflow Pipeline Quick Start

**Date**: November 6, 2025  
**Status**: ✅ **Production Ready**

---

## 🚀 Quick Start (3 Commands)

### 1. Test the Pipeline
```bash
# Quick test with current data
nextflow run main.nf -profile hybrid \
  --input results/test_output/seurat_qc.rds \
  --skip_qc \
  --outdir results/nextflow_test
```

### 2. Full Pipeline with 10x Data
```bash
# Process raw 10x data from scratch
nextflow run main.nf -profile hybrid \
  --input /Users/khugjil-devstation/Downloads/google-chrome/CID44971/ \
  --sample_id CID44971 \
  --outdir results/nextflow_full
```

### 3. Custom Tool Selection
```bash
# Run only specific analyses
nextflow run main.nf -profile hybrid \
  --input results/test_output/seurat_qc.rds \
  --skip_qc \
  --run_cellchat --run_liana --run_pyscenic \
  --run_infercnv=false --run_copykat=false
```

---

## 📋 Prerequisites

### Check Environment
```bash
# 1. Nextflow installed
nextflow -version
# Required: >= 22.04.0

# 2. Conda environments exist
conda env list | grep pancancer
# Should show: pancancer_r and pancancer_python

# 3. Docker (for hybrid profile)
docker info
# Should show running status

# 4. Docker image built (for hybrid/docker profiles)
docker images | grep full-r-env
# Should show: pancancer_brms/full-r-env:latest
```

### Install Nextflow (if needed)
```bash
# Method 1: Conda
conda install -c bioconda nextflow

# Method 2: Direct download
curl -s https://get.nextflow.io | bash
sudo mv nextflow /usr/local/bin/
```

---

## 🎯 Profile Selection Guide

### Which Profile to Use?

| Profile | Speed | Compatibility | Use Case |
|---------|-------|---------------|----------|
| **`hybrid`** ⭐ | ⭐⭐⭐⭐⭐ (95% native) | ⭐⭐⭐⭐⭐ | **Recommended** - Best balance |
| **`standard`** | ⭐⭐⭐⭐⭐ (100% native) | ⭐⭐⭐☆☆ | Fast but CellChat/LIANA may fail |
| **`docker`** | ⭐⭐⭐☆☆ (60-70% native) | ⭐⭐⭐⭐⭐ | Max compatibility, slower |
| **`test`** | ⭐⭐⭐⭐☆ | ⭐⭐⭐☆☆ | Quick test, skips heavy tools |

**Recommendation**: Use `hybrid` profile (optimal for Mac M4 Pro)

---

## 📂 Input Data Formats

### Option 1: 10x MTX Directory
```bash
CID44971/
├── matrix.mtx.gz
├── features.tsv.gz
└── barcodes.tsv.gz
```

**Command**:
```bash
nextflow run main.nf -profile hybrid \
  --input /path/to/CID44971/ \
  --sample_id CID44971
```

### Option 2: Seurat RDS File
```bash
# Use existing Seurat object (skip QC)
nextflow run main.nf -profile hybrid \
  --input results/test_output/seurat_qc.rds \
  --skip_qc \
  --sample_id CID44971
```

---

## ⚙️ Common Parameters

### Essential Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| `--input` | Required | Path to input data (MTX dir or RDS file) |
| `--outdir` | `results` | Output directory |
| `--sample_id` | Auto-detect | Sample identifier |
| `--celltype_column` | `celltype_major` | Cell type metadata column |

### Tool Switches (Disable/Enable)

```bash
# Disable specific tools
--run_infercnv=false --run_copykat=false

# Enable optional tools
--run_scvi=true

# Run only specific analyses
--run_cellchat --run_liana --run_pyscenic \
  --run_seurat=false --run_infercnv=false
```

### Resource Limits

```bash
--max_memory 20.GB
--max_cpus 12
--max_time 48.h
```

---

## 📊 Pipeline Stages

### Automatic Execution Flow

```
Stage 1: QC & Preprocessing
├── Seurat QC (01)
└── scDblFinder (10) - Doublet detection

Stage 2: CNV Analysis (Parallel)
├── InferCNV (06)
├── CopyKAT (14)
└── CINmetrics (15) - Depends on CopyKAT

Stage 3: Cell Communication (Parallel)
├── CellChat (04)
├── LIANA (03)
└── NicheNet (05)

Stage 4: Regulatory Networks (Parallel)
├── DoRothEA (07)
└── pySCENIC (08) - Requires Python export

Stage 5: Trajectory & Programs (Parallel)
├── Destiny (08)
└── NMF (09)

Stage 6: Functional Enrichment (Parallel)
├── enrichR (12)
└── Gseapy (13) - Requires Python export

Stage 7: Optional
└── scVI (02) - Multi-sample integration
```

---

## 🎨 Example Workflows

### Workflow 1: Full Analysis (Recommended)
```bash
# Complete pipeline with all tools
nextflow run main.nf -profile hybrid \
  --input /path/to/data/ \
  --sample_id MySample \
  --outdir results/full_analysis
  
# Estimated time: 6-12 hours
# Output: ~15 analysis directories
```

### Workflow 2: Cell Communication Focus
```bash
# Only cell-cell communication analyses
nextflow run main.nf -profile hybrid \
  --input results/seurat_qc.rds \
  --skip_qc \
  --run_cellchat --run_liana --run_nichenet \
  --run_seurat=false --run_infercnv=false \
  --run_copykat=false --run_pyscenic=false
  
# Estimated time: 1-2 hours
# Output: CellChat, LIANA, NicheNet results
```

### Workflow 3: Regulatory Network Focus
```bash
# TF activity and gene regulatory networks
nextflow run main.nf -profile hybrid \
  --input results/seurat_qc.rds \
  --skip_qc \
  --run_dorothea --run_pyscenic \
  --run_cellchat=false --run_infercnv=false
  
# Estimated time: 2-3 hours
# Output: DoRothEA, pySCENIC results
```

### Workflow 4: CNV Analysis Focus
```bash
# CNV inference and chromosomal instability
nextflow run main.nf -profile hybrid \
  --input results/seurat_qc.rds \
  --skip_qc \
  --run_infercnv --run_copykat --run_cinmetrics \
  --run_cellchat=false --run_pyscenic=false
  
# Estimated time: 12-24 hours
# Output: InferCNV, CopyKAT, CINmetrics results
```

---

## 📁 Output Structure

```
results/nextflow_full/
├── 01_seurat_qc/           # QC, clustering, UMAP
├── 03_liana/               # Multi-method CCC
├── 04_cellchat/            # CellChat networks
├── 05_nichenet/            # Ligand-target prediction
├── 06_infercnv/            # CNV inference
├── 07_dorothea/            # TF activity
├── 08_destiny/             # Pseudotime
├── 09_nmf/                 # Meta-programs
├── 10_scdblfinder/         # Doublet detection
├── 12_enrichr/             # Functional enrichment
├── 14_copykat/             # CNV classification
├── 15_cinmetrics/          # CIN metrics
├── pyscenic_output/        # Gene regulatory networks
├── gseapy_output/          # Enrichment analysis
├── python_export/          # Exported data for Python
└── pipeline_info/          # Execution reports
```

---

## 🔍 Monitor Execution

### Real-time Monitoring
```bash
# Check running processes
ps aux | grep nextflow

# Monitor resource usage
top -pid $(pgrep -f nextflow)

# Follow Nextflow log
tail -f .nextflow.log
```

### Execution Reports
```bash
# After completion, view reports:
open results/nextflow_full/pipeline_info/execution_report.html
open results/nextflow_full/pipeline_info/execution_timeline.html
open results/nextflow_full/pipeline_info/pipeline_dag.svg
```

---

## 🐛 Troubleshooting

### Common Issues

#### 1. Process Fails
```bash
# Check specific task directory
cd work/XX/XXXXXX...  # From error message
cat .command.log
cat .command.err
```

#### 2. Resume from Failure
```bash
# Resume without re-running successful tasks
nextflow run main.nf -profile hybrid \
  --input /path/to/data/ \
  -resume
```

#### 3. Clean Work Directory
```bash
# Remove all intermediate files
rm -rf work/
nextflow clean -f
```

#### 4. Memory Issues
```bash
# Increase memory limits
nextflow run main.nf -profile hybrid \
  --max_memory 24.GB \
  --max_cpus 10
```

#### 5. Docker Issues
```bash
# Check Docker is running
docker info

# Increase Docker memory
# Docker Desktop → Settings → Resources → Memory (20GB recommended)

# Verify image exists
docker images | grep full-r-env
```

---

## 📊 Performance Benchmarks

### Expected Runtimes (CID44971, ~8000 cells)

| Tool | Time | Memory | Notes |
|------|------|--------|-------|
| Seurat QC | 2-3 min | 4 GB | Fast |
| scDblFinder | 1-2 min | 4 GB | Very fast |
| InferCNV | 6-10 hours | 16 GB | Longest |
| CellChat | 10-15 min | 12 GB | Docker (slower) |
| LIANA | 30-45 min | 16 GB | Docker (slower) |
| NicheNet | 5-10 min | 8 GB | Fast |
| DoRothEA | 2-3 min | 4 GB | Very fast |
| Destiny | 3-5 min | 8 GB | Fast |
| NMF | 10-15 min | 12 GB | Moderate |
| enrichR | 5-10 min | 4 GB | Fast |
| CopyKAT | 10-20 hours | 16 GB | Longest |
| CINmetrics | 2-3 min | 2 GB | Very fast |
| pySCENIC | 10-15 min | 20 GB | Moderate |
| Gseapy | 15-20 min | 12 GB | Moderate |

**Total (all tools)**: ~24-36 hours (many run in parallel)

---

## 🎯 Best Practices

### 1. Start Small
```bash
# First run: Test with existing RDS
nextflow run main.nf -profile test \
  --input results/test_output/seurat_qc.rds \
  --skip_qc
```

### 2. Use Resume
```bash
# Always use -resume to avoid re-running successful tasks
nextflow run main.nf -profile hybrid \
  --input /path/to/data/ \
  -resume
```

### 3. Monitor Resources
```bash
# Keep an eye on memory/CPU during long runs
watch -n 60 'docker stats --no-stream'
```

### 4. Selective Execution
```bash
# Don't run everything if you don't need it
# Disable time-consuming tools for quick iterations
--run_infercnv=false --run_copykat=false
```

### 5. Save Intermediate Results
```bash
# Nextflow automatically saves outputs in publishDir
# Keep work/ directory until you're satisfied with results
```

---

## 📚 Additional Resources

### Documentation
- **Full Tool List**: `docs/TOOLS.md`
- **Environment Setup**: `environments/README.md`
- **Docker Guide**: `docker/README_FULL_ENV.md`
- **Troubleshooting**: `docs/COMPILER_ISSUES_SOLUTIONS.md`

### Example Commands
```bash
# View help
nextflow run main.nf --help

# Check configuration
nextflow config main.nf -profile hybrid

# Validate pipeline
nextflow run main.nf -profile test --help
```

---

## ✅ Checklist Before Running

- [ ] Nextflow installed (>= 22.04.0)
- [ ] Conda environments created (`pancancer_r`, `pancancer_python`)
- [ ] Docker running (for hybrid/docker profiles)
- [ ] Docker image built (`pancancer_brms/full-r-env:latest`)
- [ ] Input data ready (MTX or RDS)
- [ ] Sufficient disk space (~50GB for full analysis)
- [ ] Sufficient memory (20GB Docker allocation recommended)

---

**Quick Start Summary**:
```bash
# One-command full analysis
nextflow run main.nf -profile hybrid \
  --input results/test_output/seurat_qc.rds \
  --skip_qc \
  --outdir results/nextflow_production
```

**Estimated completion**: 2-4 hours (parallel execution)  
**Expected outputs**: 15 analysis directories with publication-ready figures

---

**Created**: November 6, 2025  
**Pipeline Version**: 1.0.0  
**Status**: ✅ Production Ready


