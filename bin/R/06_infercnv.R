#!/usr/bin/env Rscript
# InferCNV: Infer Copy Number Variations from scRNA-seq
# Input: Seurat RDS object
# Output: InferCNV results and plots
# 中文概述：基于单细胞表达矩阵调用 InferCNV 推断拷贝数变异，区分参考与肿瘤细胞并生成 CNV 热图与矩阵

suppressPackageStartupMessages({
  library(Seurat)
  library(infercnv)
  library(dplyr)
})
# 按需加载核心依赖并抑制冗长启动信息，保持控制台输出整洁

# Progress helper function
# show_progress：统一打印阶段进度与耗时，便于追踪长耗时步骤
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
# 解析输入 Seurat RDS、输出目录、细胞类型列名以及参考细胞类型（逗号分隔）
# ==============================================================================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 4) {
  stop(paste(
    "Usage: Rscript 06_infercnv.R <input.rds> <output_dir>",
    "<celltype_column> <reference_celltypes (comma-separated)>"
  ))
}

# 依次解析四个必需参数
input_rds <- args[1]
output_dir <- args[2]
celltype_col <- args[3]
ref_celltypes_str <- args[4]  # e.g., "Endothelial,T cells,Myeloid"

# Parse reference cell types
# 将逗号分隔的字符串拆分成向量，供 InferCNV 指定正常参考群
ref_celltypes <- strsplit(ref_celltypes_str, ",")[[1]]

# 启动时打印关键配置，方便日志审计
cat("========================================\n")
cat("InferCNV Analysis\n")
cat("========================================\n")
cat(sprintf("Input:         %s\n", input_rds))
cat(sprintf("Output dir:    %s\n", output_dir))
cat(sprintf("Reference:     %s\n", paste(ref_celltypes, collapse = ", ")))
cat(sprintf("Start time:    %s\n", Sys.time()))
cat("\n")

# Initialize timer
# 记录总耗时与步骤耗时
pipeline_start <- Sys.time()
step_start <- Sys.time()

# Create output directory
# 提前创建输出目录，避免后续写文件失败
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

# ==============================================================================
# 1. Load Seurat Object
#   - 读取已完成预处理的 Seurat 对象，并确认参考细胞类型是否存在
# ==============================================================================
show_progress(1, 5, "Loading Seurat object...")
seurat_obj <- readRDS(input_rds)

cat(sprintf("  - %d cells x %d genes\n", ncol(seurat_obj), nrow(seurat_obj)))

# Validate cell types
# 统计元数据中的细胞类型分布，供参考群体核对
available_celltypes <- unique(seurat_obj@meta.data[[celltype_col]])
cat("  - Available cell types:\n")
print(table(seurat_obj@meta.data[[celltype_col]]))

# Check reference cell types exist
# 若传入的参考类型缺失，立即报错提示
missing_refs <- setdiff(ref_celltypes, available_celltypes)
if (length(missing_refs) > 0) {
  stop(sprintf("Reference cell types not found: %s", 
               paste(missing_refs, collapse = ", ")))
}

cat(sprintf("  ✓ Step 1 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 2. Prepare Input Files
#   - 导出原始计数矩阵和 InferCNV 需要的细胞注释文件，标记参考/观察群
# ==============================================================================
step_start <- Sys.time()
show_progress(2, 5, "Preparing InferCNV input files...")

# Get raw counts
# 使用 RNA assay 的 counts 层，InferCNV 需要未归一化的原始表达量
counts_matrix <- GetAssayData(seurat_obj, assay = "RNA", layer = "counts")

# Create annotations file
# InferCNV 依赖两列：cell barcode 与所属细胞类型
annotations <- data.frame(
  cell = colnames(seurat_obj),
  celltype = seurat_obj@meta.data[[celltype_col]],
  stringsAsFactors = FALSE
)
rownames(annotations) <- annotations$cell

# Mark reference vs observation cells
# 依据 celltype 是否落在参考集合，将细胞划分为 reference/observation
annotations$group <- ifelse(
  annotations$celltype %in% ref_celltypes,
  "reference",
  "observation"
)

cat(sprintf("  - Reference cells: %d\n", 
            sum(annotations$group == "reference")))
cat(sprintf("  - Observation cells: %d\n", 
            sum(annotations$group == "observation")))

# Save annotations file
# 按 InferCNV 要求写成无表头的 TSV：第一列 cell barcode，第二列 cell type
annotations_file <- file.path(output_dir, "cell_annotations.txt")
write.table(
  annotations[, c("cell", "celltype")],
  file = annotations_file,
  sep = "\t",
  quote = FALSE,
  row.names = FALSE,
  col.names = FALSE
)

cat(sprintf("  - Saved: %s\n", annotations_file))
cat(sprintf("  ✓ Step 2 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 3. Prepare Gene Order File
#   - 优先使用 infercnv 自带的 gencode v19 基因坐标；如缺失则生成占位文件
# ==============================================================================
step_start <- Sys.time()
show_progress(3, 5, "Preparing gene order file...")

# Download or use pre-existing gene order file
# infercnv 包中附带 hg19 基因顺序文件，可直接复用
gene_order_file <- system.file(
  "extdata", 
  "gencode_v19_gen_pos.complete.txt",
  package = "infercnv"
)

if (!file.exists(gene_order_file) || file.info(gene_order_file)$size == 0) {
  cat("  - Gene order file not found in package, downloading...\n")
  
  # Create minimal gene order from gene names
  # 兜底方案：若没有预置坐标，则根据当前基因列表生成占位坐标（仅临时调试使用）
  genes <- rownames(counts_matrix)
  
  # Try to get chromosome info from gene names (simplified)
  gene_order <- data.frame(
    gene = genes,
    chr = "chr1",  # Placeholder - would need actual mapping
    start = 1:length(genes),
    end = 1:length(genes) + 1000
  )
  
  gene_order_file <- file.path(output_dir, "gene_order_file.txt")
  write.table(
    gene_order,
    file = gene_order_file,
    sep = "\t",
    quote = FALSE,
    row.names = FALSE,
    col.names = FALSE
  )
  
  cat("  ⚠ Using placeholder gene positions. For production, use proper gene coordinates.\n")
} else {
  cat(sprintf("  - Using gene order file: %s\n", gene_order_file))
}

cat(sprintf("  ✓ Step 3 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 4. Create InferCNV Object
#   - 根据基因顺序文件过滤矩阵，构建 InferCNV 对象
# ==============================================================================
step_start <- Sys.time()
show_progress(4, 5, "Creating InferCNV object...")

# Filter genes present in gene order file
# 只有基因坐标表中存在的基因才可用于 CNV 分析
gene_order_data <- read.table(gene_order_file, sep = "\t", header = FALSE)
genes_in_order <- gene_order_data$V1
common_genes <- intersect(rownames(counts_matrix), genes_in_order)

cat(sprintf("  - Genes in order file: %d\n", length(genes_in_order)))
cat(sprintf("  - Genes in data: %d\n", nrow(counts_matrix)))
cat(sprintf("  - Common genes: %d\n", length(common_genes)))

# Subset to common genes
# 过滤后的矩阵仅保留有坐标信息的基因，避免 InferCNV 运行时报错
counts_matrix_filtered <- counts_matrix[common_genes, ]

# Create InferCNV object
# 传入过滤后的计数矩阵、注释文件、基因顺序以及参考群体名称
infercnv_obj <- CreateInfercnvObject(
  raw_counts_matrix = counts_matrix_filtered,
  annotations_file = annotations_file,
  delim = "\t",
  gene_order_file = gene_order_file,
  ref_group_names = ref_celltypes
)

cat("  - InferCNV object created\n")
cat(sprintf("  ✓ Step 4 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# 5. Run InferCNV
#   - 执行归一化、平滑、聚类等核心流程，生成 CNV 热图
# ==============================================================================
step_start <- Sys.time()
show_progress(5, 5, "Running InferCNV analysis (may take 5-10 minutes)...")
cat("  → Processing: normalization, smoothing, clustering...\n")
flush.console()

# Run InferCNV
infercnv_obj <- infercnv::run(
  infercnv_obj,
  cutoff = 0.1,  # Cutoff for expression filtering
  out_dir = output_dir,
  cluster_by_groups = TRUE,  # 以参考/观察组聚类，便于可视化
  denoise = TRUE,            # 启用去噪提升 CNV 信号
  HMM = FALSE,               # 若需 HMM 拷贝数判别可改为 TRUE（代价是更慢）
  num_threads = 4,
  no_plot = FALSE,
  no_prelim_plot = FALSE
)

cat("  ✓ InferCNV analysis complete\n")
cat(sprintf("  ✓ Step 5 completed (%.1fs)\n", 
            as.numeric(difftime(Sys.time(), step_start, units="secs"))))

# ==============================================================================
# Save Results
#   - 序列化 InferCNV 对象并导出表达矩阵，便于后续 CopyKAT/CINmetrics 使用
# ==============================================================================
cat("\nSaving results...\n")
save_start <- Sys.time()

# Save InferCNV object
saveRDS(infercnv_obj, file = file.path(output_dir, "infercnv_obj.rds"))
cat("  - Saved: infercnv_obj.rds\n")

# Extract CNV matrix
# expr.data 存储归一化后的 CNV 矩阵，可直接作为下游输入
cnv_matrix <- infercnv_obj@expr.data

# Save CNV matrix
write.table(
  cnv_matrix,
  file = file.path(output_dir, "cnv_matrix.txt"),
  sep = "\t",
  quote = FALSE
)
cat("  - Saved: cnv_matrix.txt\n")
cat(sprintf("  ✓ Saved in %.1fs\n", 
            as.numeric(difftime(Sys.time(), save_start, units="secs"))))

# ==============================================================================
# Summary
#   - 打印核心统计信息与关键输出，便于快速确认运行状态
# ==============================================================================
total_time <- as.numeric(difftime(Sys.time(), pipeline_start, units="secs"))

cat("\n========================================\n")
cat("✓ InferCNV Analysis Complete\n")
cat("========================================\n")
cat(sprintf("Genes analyzed: %d\n", nrow(cnv_matrix)))
cat(sprintf("Cells analyzed: %d\n", ncol(cnv_matrix)))
cat(sprintf("Reference cells: %s\n", paste(ref_celltypes, collapse = ", ")))
cat(sprintf("Total time: %.1f seconds (%.1f minutes)\n", total_time, total_time/60))
cat(sprintf("End time: %s\n", Sys.time()))
cat("\n")
cat("Output files:\n")
cat("  - infercnv.png (heatmap)\n")
cat("  - cnv_matrix.txt\n")
cat("  - infercnv_obj.rds\n")
cat("\n")
