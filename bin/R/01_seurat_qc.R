#!/usr/bin/env Rscript
# Seurat QC and Clustering Pipeline
# Input: 10x matrix + metadata
# Output: Seurat RDS object with QC, normalization, and clustering
# 中文概述：该脚本完成单细胞数据的质控、标准化、降维与聚类，并最终输出含全部元数据的 Seurat 对象

suppressPackageStartupMessages({
  library(Seurat)
  library(dplyr)
  library(ggplot2)
  library(Matrix)
  library(patchwork)
})
# 仅加载本脚本所需核心包，抑制启动信息避免干扰日志

# Progress helper function
# show_progress：统一打印步骤提示，方便在终端追踪耗时
show_progress <- function(step, total, message, start_time = NULL) {
  cat(sprintf("\n[%d/%d] %s", step, total, message))
  if (!is.null(start_time)) {
    elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
    cat(sprintf(" (elapsed: %.1fs)", elapsed))
  }
  cat("\n")
  flush.console()
}

# ==============================================================================
# Parse Arguments
# 解析命令行参数，确保传入样本 ID、矩阵目录、元数据及输出路径
# ==============================================================================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 4) {
  stop("Usage: Rscript 01_seurat_qc.R <sample_id> <matrix_dir> <metadata_file> <output_rds>")
}

# 样本标识、矩阵目录、元数据、输出文件路径
sample_id <- args[1]
matrix_dir <- args[2]
metadata_file <- args[3]
output_rds <- args[4]

cat("========================================\n")
cat("Seurat QC & Clustering Pipeline\n")
cat("========================================\n")
# 运行前打印关键输入，便于审计与复现
cat(sprintf("Sample ID:    %s\n", sample_id))
cat(sprintf("Matrix dir:   %s\n", matrix_dir))
cat(sprintf("Metadata:     %s\n", metadata_file))
cat(sprintf("Output:       %s\n", output_rds))
cat(sprintf("Start time:   %s\n", Sys.time()))
cat("\n")

# Initialize timer
# 记录整条流程和当前步骤的起始时间，方便输出耗时
pipeline_start <- Sys.time()
step_start <- Sys.time()

# ==============================================================================
# 1. Load Data
#   - 读取 10x 稀疏矩阵与条形码/基因列表
#   - 加载外部元数据并确保细胞条形码一致
# ==============================================================================
show_progress(1, 7, "Loading 10x data...")

# Read sparse matrix
matrix_file <- file.path(matrix_dir, "count_matrix_sparse.mtx")
barcodes_file <- file.path(matrix_dir, "count_matrix_barcodes.tsv")
genes_file <- file.path(matrix_dir, "count_matrix_genes.tsv")

# Validate files
# 在读取前逐一确认必要文件存在，避免运行中途失败
required_files <- c(matrix_file, barcodes_file, genes_file, metadata_file)
for (f in required_files) {
  if (!file.exists(f)) {
    stop(sprintf("Required file not found: %s", f))
  }
}

# Read count matrix
counts <- readMM(matrix_file)
barcodes <- read.table(barcodes_file, header = FALSE, stringsAsFactors = FALSE)$V1
genes <- read.table(genes_file, header = FALSE, stringsAsFactors = FALSE)$V1

# Set rownames and colnames
rownames(counts) <- genes
colnames(counts) <- barcodes

cat(sprintf("  - Loaded matrix: %d genes x %d cells\n", nrow(counts), ncol(counts)))

# Read metadata
metadata <- read.csv(metadata_file, row.names = 1)
cat(sprintf("  - Loaded metadata: %d cells, %d columns\n", nrow(metadata), ncol(metadata)))

# Ensure barcodes match
# 使用条形码交集对齐表达矩阵与元数据，保证后续分析基于同一批细胞
common_cells <- intersect(colnames(counts), rownames(metadata))
cat(sprintf("  - Common cells: %d\n", length(common_cells)))

counts <- counts[, common_cells]
metadata <- metadata[common_cells, ]
# 通过相同排序的交集集合消除任何不匹配细胞

cat(sprintf("  ✓ Step 1 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 2. Create Seurat Object
#   - 构建 Seurat 对象并套用最基本的细胞/基因过滤阈值
# ==============================================================================
step_start <- Sys.time()
show_progress(2, 7, "Creating Seurat object...")

# 设定宽松阈值：基因至少出现在 3 个细胞中，细胞至少检测到 200 个基因
seurat_obj <- CreateSeuratObject(
  counts = counts,
  project = sample_id,
  meta.data = metadata,
  min.cells = 3,      # Gene must be in at least 3 cells
  min.features = 200  # Cell must have at least 200 genes
)

cat(sprintf("  - After filtering: %d genes x %d cells\n", 
            nrow(seurat_obj), ncol(seurat_obj)))
cat(sprintf("  ✓ Step 2 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 3. QC Metrics (if not already in metadata)
#   - 计算线粒体/核糖体基因占比，补齐缺失的常用 QC 指标
# ==============================================================================
step_start <- Sys.time()
show_progress(3, 7, "Calculating QC metrics...")

# Calculate percent mitochondrial
# 若元数据已算好 percent.mito 列则直接复用，否则按 MT- 基因前缀现算
if (!"percent.mito" %in% colnames(seurat_obj@meta.data)) {
  seurat_obj[["percent.mt"]] <- PercentageFeatureSet(seurat_obj, pattern = "^MT-")
} else {
  # Use existing percent.mito column
  seurat_obj[["percent.mt"]] <- seurat_obj$percent.mito
}

# Calculate percent ribosomal
# RP S/L 系列基因大体代表核糖体蛋白，占比高常见于低质量细胞
seurat_obj[["percent.ribo"]] <- PercentageFeatureSet(seurat_obj, pattern = "^RP[SL]")

# Print QC summary
# 将常见 QC 指标的均值与中位数打印出来，便于确认阈值是否合理
qc_stats <- data.frame(
  Metric = c("nCount_RNA", "nFeature_RNA", "percent.mt", "percent.ribo"),
  Median = c(
    median(seurat_obj$nCount_RNA),
    median(seurat_obj$nFeature_RNA),
    median(seurat_obj$percent.mt),
    median(seurat_obj$percent.ribo)
  ),
  Mean = c(
    mean(seurat_obj$nCount_RNA),
    mean(seurat_obj$nFeature_RNA),
    mean(seurat_obj$percent.mt),
    mean(seurat_obj$percent.ribo)
  )
)
print(qc_stats)
cat(sprintf("  ✓ Step 3 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 4. QC Filtering (Conservative - data is already pre-filtered)
#   - 针对已预筛选的数据执行轻度过滤，移除极低或极高基因数与高线粒体细胞
# ==============================================================================
step_start <- Sys.time()
show_progress(4, 7, "Applying QC filters...")

# Since metadata already has QC info, apply lenient filters
# 过滤逻辑：剔除检测基因 <200、>7000 或线粒体占比 >20% 的细胞
seurat_obj <- subset(
  seurat_obj,
  subset = nFeature_RNA > 200 & 
           nFeature_RNA < 7000 &
           percent.mt < 20
)

cat(sprintf("  - After QC: %d cells retained\n", ncol(seurat_obj)))
cat(sprintf("  ✓ Step 4 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 5. Normalization & Scaling
#   - 使用 SCTransform 同时完成归一化、方差稳定与回归线粒体比例
# ==============================================================================
step_start <- Sys.time()
show_progress(5, 7, "Normalization and scaling (SCTransform - may take 1-2 minutes)...")

# SCTransform (recommended for Seurat v5)
cat("  → Running SCTransform...\n")
flush.console()
# vars.to.regress 中加入 percent.mt，可将线粒体比例视作协变量在模型中回归掉
seurat_obj <- SCTransform(
  seurat_obj,
  vars.to.regress = c("percent.mt"),
  verbose = FALSE
)
cat(sprintf("  ✓ Step 5 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 6. Dimensionality Reduction
#   - 依次执行 PCA、UMAP、邻居图与聚类，得到低维嵌入与簇标签
# ==============================================================================
step_start <- Sys.time()
show_progress(6, 7, "Dimensionality reduction (PCA + UMAP + Clustering - may take 2-3 minutes)...")

# PCA
cat("  → Running PCA...\n")
flush.console()
seurat_obj <- RunPCA(seurat_obj, npcs = 50, verbose = FALSE)

# Determine dimensionality
# 简化处理：根据肘部经验法选取 30 个主成分，通常能覆盖主要生物学差异
n_pcs <- 30
cat(sprintf("  - Using %d principal components\n", n_pcs))

# UMAP
# 使用所选主成分计算 UMAP 嵌入，便于可视化与聚类分离
cat("  → Running UMAP...\n")
flush.console()
seurat_obj <- RunUMAP(seurat_obj, dims = 1:n_pcs, verbose = FALSE)

# Find neighbors
# 基于 PCA 空间构建 KNN 图，再在其上进行聚类
cat("  → Finding neighbors...\n")
flush.console()
seurat_obj <- FindNeighbors(seurat_obj, dims = 1:n_pcs, verbose = FALSE)

# Find clusters
# 以 0.5 分辨率运行 Louvain/Leiden 聚类，得到初始簇标签
cat("  → Finding clusters...\n")
flush.console()
seurat_obj <- FindClusters(seurat_obj, resolution = 0.5, verbose = FALSE)

cat(sprintf("  - Identified %d clusters\n", 
            length(unique(seurat_obj$seurat_clusters))))
cat(sprintf("  ✓ Step 6 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 7. Save Output
#   - 创建输出目录并写出含全部处理结果的 Seurat RDS
# ==============================================================================
step_start <- Sys.time()
show_progress(7, 7, "Saving Seurat object...")

# Create output directory if needed
# 输出目录不存在时自动递归创建，保证 saveRDS 不会因路径缺失失败
output_dir <- dirname(output_rds)
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

# Save RDS
saveRDS(seurat_obj, file = output_rds)

file_size <- file.info(output_rds)$size / 1024^2
cat(sprintf("  - Saved: %s (%.2f MB)\n", output_rds, file_size))
cat(sprintf("  ✓ Step 7 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# Summary
#   - 汇总核心统计信息，便于在日志中快速确认运行状态
# ==============================================================================
total_time <- as.numeric(difftime(Sys.time(), pipeline_start, units="secs"))

cat("\n========================================\n")
cat("✓ Seurat QC Pipeline Complete\n")
cat("========================================\n")
cat(sprintf("Final object: %d genes x %d cells\n", nrow(seurat_obj), ncol(seurat_obj)))
cat(sprintf("Clusters: %d\n", length(unique(seurat_obj$seurat_clusters))))
cat(sprintf("Reductions: %s\n", paste(names(seurat_obj@reductions), collapse = ", ")))
cat(sprintf("Total time: %.1f seconds (%.1f minutes)\n", total_time, total_time/60))
cat(sprintf("End time: %s\n", Sys.time()))
cat("\n")

# Print metadata columns
# 列出最终元数据列，帮助确认新生成的 QC 字段是否写入
cat("Metadata columns:\n")
print(colnames(seurat_obj@meta.data))
