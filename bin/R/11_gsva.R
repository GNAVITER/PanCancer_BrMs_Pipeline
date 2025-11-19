#!/usr/bin/env Rscript
# ============================================================================
# GSVA - Gene Set Variation Analysis (Pathway Activity)
# ============================================================================
# Description:
#   - Evaluates pathway/gene set activity using GSVA
#   - Uses MSigDB Hallmark gene sets
#   - Generates heatmaps, UMAP overlays, and cluster comparisons
#   - Identifies differentially active pathways between cell types
# ============================================================================

# ============================================================================
# Load Libraries
# ============================================================================
suppressPackageStartupMessages({
  library(Seurat)
  library(GSVA)
  library(ggplot2)
  library(pheatmap)
  library(dplyr)
  library(tidyr)
  library(RColorBrewer)
  library(ComplexHeatmap)
  library(circlize)
})

# ============================================================================
# Helper Function: Progress Indicator
# ============================================================================
show_progress <- function(message, start_time = NULL) {
  if (!is.null(start_time)) {
    elapsed <- round(difftime(Sys.time(), start_time, units = "secs"), 1)
    cat(sprintf("\n✅ %s [Elapsed: %s seconds]\n", message, elapsed))
  } else {
    cat(sprintf("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"))
    cat(sprintf("▶ %s\n", message))
    cat(sprintf("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"))
  }
}

# ============================================================================
# Parameters
# ============================================================================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) {
  stop("Usage: Rscript 11_gsva.R <input.rds> <output_dir> <celltype_column>")
}

input_rds <- args[1]
output_dir <- args[2]
celltype_col <- args[3]

# Create output directory
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

# ============================================================================
# Overall Timer
# ============================================================================
overall_start <- Sys.time()
cat("\n")
cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║              GSVA - Gene Set Variation Analysis                          ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat("\n")
cat(sprintf("Start Time: %s\n", format(overall_start, "%Y-%m-%d %H:%M:%S")))
cat(sprintf("Input: %s\n", input_rds))
cat(sprintf("Output: %s\n", output_dir))
cat(sprintf("Cell type col: %s\n\n", celltype_col))

# ============================================================================
# Step 1: Load Seurat Object
# ============================================================================
show_progress("Step 1/7: Loading Seurat Object")
step_start <- Sys.time()

seurat_obj <- readRDS(input_rds)
cat(sprintf("  Cells: %d\n", ncol(seurat_obj)))
cat(sprintf("  Genes: %d\n", nrow(seurat_obj)))

# Validate celltype column
if (!celltype_col %in% colnames(seurat_obj@meta.data)) {
  stop(sprintf("Cell type column '%s' not found!", celltype_col))
}

cat(sprintf("  Cell types: %s\n", paste(unique(seurat_obj@meta.data[[celltype_col]]), collapse=", ")))

show_progress("Seurat object loaded", step_start)

# ============================================================================
# Step 2: Prepare Expression Matrix
# ============================================================================
show_progress("Step 2/7: Preparing Expression Matrix")
step_start <- Sys.time()

# Use RNA assay
DefaultAssay(seurat_obj) <- "RNA"

# Handle Seurat v5 layers and get expression matrix
cat("  Extracting expression matrix from Seurat v5...\n")

# Join layers first
if (.hasSlot(seurat_obj@assays$RNA, "layers") && 
    length(seurat_obj@assays$RNA@layers) > 0) {
  available_layers <- names(seurat_obj@assays$RNA@layers)
  cat(sprintf("  Available layers: %s\n", paste(available_layers, collapse=", ")))
  seurat_obj <- JoinLayers(seurat_obj, assay = "RNA")
}

# Get counts and normalize
cat("  Getting counts layer...\n")
expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", layer = "counts")

# Normalize: log1p(TPM)
cat("  Normalizing to log1p(CPM)...\n")
lib_sizes <- Matrix::colSums(expr_matrix)
expr_matrix <- Matrix::t(Matrix::t(expr_matrix) / lib_sizes * 1e6)
expr_matrix <- log1p(expr_matrix)

# Convert to dense matrix (GSVA requires dense matrix)
cat("  Converting to dense matrix...\n")
expr_matrix <- as.matrix(expr_matrix)

cat(sprintf("  Expression matrix: %d genes x %d cells\n", nrow(expr_matrix), ncol(expr_matrix)))

show_progress("Expression matrix prepared", step_start)

# ============================================================================
# Step 3: Load Gene Sets (MSigDB Hallmark)
# ============================================================================
show_progress("Step 3/7: Loading Hallmark Gene Sets")
step_start <- Sys.time()

cat("  Downloading MSigDB Hallmark gene sets from GSVA package...\n")

# MSigDB Hallmark pathways (50 well-defined biological states/processes)
# Using built-in MSigDB from GSVA or downloading manually
hallmark_url <- "https://data.broadinstitute.org/gsea-msigdb/msigdb/release/2023.1.Hs/h.all.v2023.1.Hs.symbols.gmt"

# Try to download
gmt_file <- file.path(output_dir, "hallmark.gmt")
tryCatch({
  download.file(hallmark_url, gmt_file, quiet = TRUE)
  cat("  ✅ Downloaded Hallmark gene sets\n")
}, error = function(e) {
  cat("  ⚠️  Could not download from MSigDB, using built-in pathways\n")
})

# Function to parse GMT file
parse_gmt <- function(gmt_file) {
  lines <- readLines(gmt_file)
  gene_sets <- list()
  
  for (line in lines) {
    parts <- strsplit(line, "\t")[[1]]
    pathway_name <- parts[1]
    genes <- parts[3:length(parts)]
    genes <- genes[genes != ""]
    gene_sets[[pathway_name]] <- genes
  }
  
  return(gene_sets)
}

# Load gene sets
if (file.exists(gmt_file)) {
  gene_sets <- parse_gmt(gmt_file)
  cat(sprintf("  Loaded %d Hallmark pathways\n", length(gene_sets)))
} else {
  # Fallback: use a minimal set of important pathways
  cat("  Using predefined cancer-relevant pathways\n")
  gene_sets <- list(
    "HALLMARK_EPITHELIAL_MESENCHYMAL_TRANSITION" = c("VIM", "CDH2", "FN1", "SNAI1", "SNAI2", "TWIST1", "ZEB1", "ZEB2"),
    "HALLMARK_HYPOXIA" = c("HIF1A", "VEGFA", "LDHA", "PDK1", "SLC2A1", "BNIP3", "ENO1", "PFKFB3"),
    "HALLMARK_GLYCOLYSIS" = c("HK2", "PFKL", "ALDOA", "TPI1", "GAPDH", "PGK1", "PGAM1", "ENO1", "PKM"),
    "HALLMARK_ANGIOGENESIS" = c("VEGFA", "VEGFB", "FLT1", "KDR", "ANGPT1", "ANGPT2", "TEK", "PDGFB"),
    "HALLMARK_APOPTOSIS" = c("BAX", "BAK1", "BCL2", "BCL2L1", "CASP3", "CASP8", "CASP9", "FAS", "FASLG"),
    "HALLMARK_INFLAMMATORY_RESPONSE" = c("IL1B", "IL6", "TNF", "CXCL8", "CCL2", "CCL3", "CCL4", "PTGS2"),
    "HALLMARK_INTERFERON_GAMMA_RESPONSE" = c("STAT1", "IRF1", "GBP1", "CXCL9", "CXCL10", "CXCL11", "IDO1"),
    "HALLMARK_INTERFERON_ALPHA_RESPONSE" = c("ISG15", "ISG20", "IFIT1", "IFIT2", "IFIT3", "MX1", "OAS1", "OAS2"),
    "HALLMARK_TNFA_SIGNALING_VIA_NFKB" = c("NFKB1", "NFKB2", "RELA", "RELB", "NFKBIA", "TNFAIP3", "BIRC3"),
    "HALLMARK_IL6_JAK_STAT3_SIGNALING" = c("IL6", "JAK1", "JAK2", "STAT3", "SOCS1", "SOCS3", "MCL1"),
    "HALLMARK_P53_PATHWAY" = c("TP53", "CDKN1A", "MDM2", "BAX", "PUMA", "GADD45A", "SESN1"),
    "HALLMARK_MYC_TARGETS_V1" = c("MYC", "NCBP1", "MCM4", "MCM5", "MCM6", "PCNA", "CDK4"),
    "HALLMARK_E2F_TARGETS" = c("E2F1", "E2F2", "E2F3", "CCNE1", "CCNE2", "CDK2", "RB1"),
    "HALLMARK_G2M_CHECKPOINT" = c("CDK1", "CCNB1", "CCNB2", "PLK1", "AURKA", "AURKB", "BUB1"),
    "HALLMARK_MITOTIC_SPINDLE" = c("TUBB", "TUBA1A", "KIF11", "KIF2C", "CENPE", "TPX2")
  )
  cat(sprintf("  Loaded %d cancer-relevant pathways\n", length(gene_sets)))
}

# Filter gene sets to only include genes present in data
genes_in_data <- rownames(expr_matrix)
gene_sets_filtered <- lapply(gene_sets, function(gs) {
  intersect(gs, genes_in_data)
})

# Remove empty gene sets
gene_sets_filtered <- gene_sets_filtered[sapply(gene_sets_filtered, length) > 0]

cat(sprintf("  After filtering: %d gene sets with genes in data\n", length(gene_sets_filtered)))
if (length(gene_sets_filtered) > 0) {
  gene_set_sizes <- sapply(gene_sets_filtered, length)
  cat(sprintf("  Gene set sizes: %d - %d genes\n", 
              min(gene_set_sizes), 
              max(gene_set_sizes)))
} else {
  stop("ERROR: No gene sets have genes in the data! Check gene names (SYMBOL vs ENSEMBL)")
}

show_progress("Gene sets loaded and filtered", step_start)

# ============================================================================
# Step 4: Run GSVA
# ============================================================================
show_progress("Step 4/7: Running GSVA")
step_start <- Sys.time()

cat("  This may take 5-10 minutes for ~8000 cells (single-threaded)...\n")
cat("  Using single-threaded processing (SerialParam)...\n")

# Run GSVA with SerialParam (single-threaded) for Docker compatibility
suppressWarnings({
  gsva_results <- gsva(
    expr_matrix,
    gene_sets_filtered,
    method = "gsva",
    kcdf = "Gaussian",
    min.sz = 10,
    max.sz = 500,
    BPPARAM = BiocParallel::SerialParam(progressbar = TRUE),
    verbose = TRUE
  )
})

cat(sprintf("  GSVA matrix: %d pathways x %d cells\n", nrow(gsva_results), ncol(gsva_results)))

show_progress("GSVA complete", step_start)

# ============================================================================
# Step 5: Add GSVA Scores to Seurat Object
# ============================================================================
show_progress("Step 5/7: Adding GSVA Scores to Seurat")
step_start <- Sys.time()

# Add GSVA scores as a new assay
seurat_obj[["GSVA"]] <- CreateAssayObject(data = gsva_results)

cat(sprintf("  Added GSVA assay with %d pathways\n", nrow(gsva_results)))

show_progress("GSVA scores added to Seurat", step_start)

# ============================================================================
# Step 6: Identify Differentially Active Pathways
# ============================================================================
show_progress("Step 6/7: Identifying Differentially Active Pathways")
step_start <- Sys.time()

# Calculate mean GSVA score by cell type
celltype_gsva <- data.frame(gsva_results) %>%
  tibble::rownames_to_column("pathway") %>%
  pivot_longer(-pathway, names_to = "cell", values_to = "score") %>%
  left_join(
    data.frame(
      cell = colnames(seurat_obj),
      celltype = seurat_obj@meta.data[[celltype_col]]
    ),
    by = "cell"
  ) %>%
  group_by(pathway, celltype) %>%
  summarize(mean_score = mean(score), .groups = "drop") %>%
  pivot_wider(names_from = celltype, values_from = mean_score)

# Save mean scores
write.csv(celltype_gsva, 
          file.path(output_dir, "gsva_by_celltype.csv"),
          row.names = FALSE)

cat(sprintf("  Saved: %s\n", file.path(output_dir, "gsva_by_celltype.csv")))

show_progress("Differential pathway analysis complete", step_start)

# ============================================================================
# Step 7: Generate Visualizations
# ============================================================================
show_progress("Step 7/7: Generating Visualizations")
step_start <- Sys.time()

pdf(file.path(output_dir, "gsva_results.pdf"), width = 16, height = 12)

# 1. Heatmap of GSVA scores by cell type
cat("  Generating heatmap...\n")

# Prepare matrix for heatmap
heatmap_matrix <- as.matrix(celltype_gsva[,-1])
rownames(heatmap_matrix) <- gsub("HALLMARK_", "", celltype_gsva$pathway)

# Z-score normalization
heatmap_matrix_scaled <- t(scale(t(heatmap_matrix)))

# Create heatmap
col_fun <- colorRamp2(c(-2, 0, 2), c("blue", "white", "red"))

ht <- Heatmap(
  heatmap_matrix_scaled,
  name = "Z-score",
  col = col_fun,
  cluster_rows = TRUE,
  cluster_columns = TRUE,
  show_row_names = TRUE,
  show_column_names = TRUE,
  row_names_gp = gpar(fontsize = 10),
  column_names_gp = gpar(fontsize = 12),
  column_title = "GSVA Pathway Activity by Cell Type",
  row_title = "Hallmark Pathways",
  heatmap_legend_param = list(
    title = "Z-score",
    at = c(-2, -1, 0, 1, 2),
    labels = c("-2", "-1", "0", "1", "2")
  )
)

draw(ht)

# 2-4. Top 3 pathways on UMAP
cat("  Generating UMAP overlays for top pathways...\n")

# Find pathways with highest variance
pathway_var <- apply(gsva_results, 1, var)
top_pathways <- names(sort(pathway_var, decreasing = TRUE)[1:3])

for (pathway in top_pathways) {
  pathway_short <- gsub("HALLMARK_", "", pathway)
  pathway_short <- gsub("_", " ", pathway_short)
  
  # Create a feature plot
  seurat_obj$temp_pathway <- gsva_results[pathway, ]
  
  p <- FeaturePlot(seurat_obj, 
                   features = "temp_pathway",
                   reduction = "umap",
                   pt.size = 0.5) +
    scale_color_gradientn(colors = c("navy", "white", "firebrick3")) +
    ggtitle(paste0("GSVA: ", pathway_short)) +
    theme(plot.title = element_text(hjust = 0.5, size = 14, face = "bold"),
          legend.position = "right")
  
  print(p)
}

# 5. Violin plot of top pathways by cell type
cat("  Generating violin plots...\n")

top_pathway <- top_pathways[1]
pathway_short <- gsub("HALLMARK_", "", top_pathway)
pathway_short <- gsub("_", " ", pathway_short)

violin_data <- data.frame(
  celltype = seurat_obj@meta.data[[celltype_col]],
  score = gsva_results[top_pathway, ]
)

p_violin <- ggplot(violin_data, aes(x = celltype, y = score, fill = celltype)) +
  geom_violin(trim = FALSE, scale = "width") +
  geom_boxplot(width = 0.1, outlier.shape = NA, fill = "white") +
  labs(title = paste0("Pathway Activity: ", pathway_short),
       x = "Cell Type",
       y = "GSVA Score") +
  theme_classic() +
  theme(plot.title = element_text(hjust = 0.5, size = 14, face = "bold"),
        axis.text.x = element_text(angle = 45, hjust = 1, size = 10),
        legend.position = "none")

print(p_violin)

# 6. Dot plot of top pathways by cell type
cat("  Generating dot plot...\n")

# Select top 10 most variable pathways
top10_pathways <- names(sort(pathway_var, decreasing = TRUE)[1:10])

dotplot_data <- data.frame(gsva_results[top10_pathways, ]) %>%
  tibble::rownames_to_column("pathway") %>%
  pivot_longer(-pathway, names_to = "cell", values_to = "score") %>%
  left_join(
    data.frame(
      cell = colnames(seurat_obj),
      celltype = seurat_obj@meta.data[[celltype_col]]
    ),
    by = "cell"
  ) %>%
  group_by(pathway, celltype) %>%
  summarize(
    mean_score = mean(score),
    pct_pos = sum(score > 0) / n() * 100,
    .groups = "drop"
  ) %>%
  mutate(pathway = gsub("HALLMARK_", "", pathway),
         pathway = gsub("_", " ", pathway))

p_dot <- ggplot(dotplot_data, aes(x = celltype, y = pathway)) +
  geom_point(aes(size = pct_pos, color = mean_score)) +
  scale_color_gradientn(colors = c("navy", "white", "firebrick3"),
                        name = "Mean\nGSVA Score") +
  scale_size_continuous(name = "% Cells\nPositive", range = c(1, 10)) +
  labs(title = "Top 10 Pathways by Cell Type",
       x = "Cell Type",
       y = "Pathway") +
  theme_classic() +
  theme(plot.title = element_text(hjust = 0.5, size = 14, face = "bold"),
        axis.text.x = element_text(angle = 45, hjust = 1, size = 10),
        axis.text.y = element_text(size = 8))

print(p_dot)

dev.off()

cat(sprintf("  Saved: %s\n", file.path(output_dir, "gsva_results.pdf")))

show_progress("Visualizations complete", step_start)

# ============================================================================
# Save Results
# ============================================================================
cat("\nSaving results...\n")

# Save Seurat object with GSVA
saveRDS(seurat_obj, file.path(output_dir, "seurat_with_gsva.rds"))
cat(sprintf("  Seurat object with GSVA: %s\n", file.path(output_dir, "seurat_with_gsva.rds")))

# Save GSVA matrix
write.csv(gsva_results, file.path(output_dir, "gsva_scores.csv"))
cat(sprintf("  GSVA score matrix: %s\n", file.path(output_dir, "gsva_scores.csv")))

# ============================================================================
# Final Summary
# ============================================================================
overall_elapsed <- round(difftime(Sys.time(), overall_start, units = "mins"), 2)

cat("\n")
cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║                    GSVA Analysis Complete!                               ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat("\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("GSVA Summary\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")
cat(sprintf("Total Runtime:        %.2f minutes\n", overall_elapsed))
cat(sprintf("Cells Analyzed:       %d\n", ncol(gsva_results)))
cat(sprintf("Pathways Analyzed:    %d\n", nrow(gsva_results)))
cat("\n")
cat("Top 3 Most Variable Pathways:\n")
for (i in 1:3) {
  pathway_name <- gsub("HALLMARK_", "", top_pathways[i])
  pathway_name <- gsub("_", " ", pathway_name)
  cat(sprintf("  %d. %s (variance: %.3f)\n", i, pathway_name, pathway_var[top_pathways[i]]))
}
cat("\n")
cat("Output Files:\n")
cat(sprintf("  - GSVA scores:        %s\n", file.path(output_dir, "gsva_scores.csv")))
cat(sprintf("  - By cell type:       %s\n", file.path(output_dir, "gsva_by_celltype.csv")))
cat(sprintf("  - Seurat with GSVA:   %s\n", file.path(output_dir, "seurat_with_gsva.rds")))
cat(sprintf("  - Visualizations:     %s\n", file.path(output_dir, "gsva_results.pdf")))
cat("\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("✅ GSVA analysis complete!\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")

