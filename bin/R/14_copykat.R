#!/usr/bin/env Rscript
# ============================================================================
# CopyKAT Analysis - Aneuploid vs Diploid Cell Classification
# ============================================================================
# Purpose: Identify aneuploid (cancer) cells from diploid (normal) cells
#          using copy number variation analysis without allele-specific data
# 
# Advantages over InferCNV:
#   - Automatic classification of aneuploid vs diploid cells
#   - No need for predefined reference cells
#   - More accurate CNV calling
#   - Clone identification
# 
# Input: Seurat object with raw counts
# Output: 
#   - CopyKAT prediction results
#   - CNV heatmaps
#   - UMAP colored by prediction
#   - Clone structure analysis
# ============================================================================

# Suppress messages
suppressPackageStartupMessages({
  library(Seurat)
  library(copykat)
  library(ggplot2)
  library(dplyr)
  library(ComplexHeatmap)
})

# Helper function for progress tracking
show_progress <- function(message, elapsed_time = NULL) {
  if (is.null(elapsed_time)) {
    cat(paste0("  ", message, "\n"))
  } else {
    cat(sprintf("✅ %s [Elapsed: %.1f seconds]\n", message, elapsed_time))
  }
}

# ============================================================================
# Configuration
# ============================================================================
INPUT_RDS <- "results/test_output/seurat_qc.rds"
OUTPUT_DIR <- "results/copykat_output"
OUTPUT_PREFIX <- "CID44971"

# CopyKAT parameters
N_CORES <- 8  # Parallel processing
GENOME <- "hg20"  # Human genome version
DISTANCE <- "euclidean"  # Distance metric
NORM_CELL_FILTER <- 0.1  # Filter threshold
WIN_SIZE <- 25  # Sliding window size

# Create output directory
dir.create(OUTPUT_DIR, showWarnings = FALSE, recursive = TRUE)

# Start timer
start_time <- Sys.time()

# ============================================================================
# Print Header
# ============================================================================
cat("\n")
cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║              CopyKAT - CNV-based Cell Classification                     ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat(paste0("Start Time: ", format(start_time, "%Y-%m-%d %H:%M:%S"), "\n"))
cat(paste0("Input: ", INPUT_RDS, "\n"))
cat(paste0("Output: ", OUTPUT_DIR, "\n"))

# ============================================================================
# Step 1: Load Seurat Object
# ============================================================================
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("▶ Step 1/6: Loading Seurat Object\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

step_start <- Sys.time()

seurat_obj <- readRDS(INPUT_RDS)
show_progress(paste0("Cells: ", ncol(seurat_obj)))
show_progress(paste0("Genes: ", nrow(seurat_obj)))
show_progress(paste0("Cell types: ", paste(unique(seurat_obj$celltype_major), collapse = ", ")))

step_elapsed <- as.numeric(difftime(Sys.time(), step_start, units = "secs"))
show_progress("Seurat object loaded", step_elapsed)

# ============================================================================
# Step 2: Prepare Raw Count Matrix
# ============================================================================
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("▶ Step 2/6: Preparing Raw Count Matrix\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

step_start <- Sys.time()

show_progress("Extracting raw counts from RNA assay...")

# Handle Seurat v5
if (inherits(seurat_obj@assays$RNA, "Assay5")) {
  show_progress("Detected Seurat v5, joining layers...")
  seurat_obj[["RNA"]] <- JoinLayers(seurat_obj[["RNA"]])
}

# Get raw counts
raw_counts <- GetAssayData(seurat_obj, assay = "RNA", layer = "counts")

# Convert to dense matrix for CopyKAT
show_progress("Converting to dense matrix...")
raw_counts_mat <- as.matrix(raw_counts)

show_progress(paste0("Expression matrix: ", nrow(raw_counts_mat), " genes x ", ncol(raw_counts_mat), " cells"))

step_elapsed <- as.numeric(difftime(Sys.time(), step_start, units = "secs"))
show_progress("Count matrix prepared", step_elapsed)

# ============================================================================
# Step 3: Run CopyKAT
# ============================================================================
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("▶ Step 3/6: Running CopyKAT Analysis\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("  This may take 10-20 minutes for ~8000 cells...\n")
cat(paste0("  Using ", N_CORES, " cores\n"))

step_start <- Sys.time()

# Run CopyKAT
# Note: CopyKAT automatically identifies diploid cells as reference
copykat_obj <- tryCatch({
  copykat(
    rawmat = raw_counts_mat, 
    id.type = "S",  # Symbol
    ngene.chr = 5,  # Minimum genes per chromosome
    win.size = WIN_SIZE,
    KS.cut = 0.1,
    sam.name = OUTPUT_PREFIX,
    distance = DISTANCE,
    norm.cell.names = "",  # Auto-detect
    output.seg = "FALSE",
    plot.genes = "TRUE",
    genome = GENOME,
    n.cores = N_CORES
  )
}, error = function(e) {
  cat(paste0("  ⚠️  Error in CopyKAT: ", e$message, "\n"))
  return(NULL)
})

if (is.null(copykat_obj)) {
  cat("  ❌ CopyKAT analysis failed\n")
  quit(status = 1)
}

step_elapsed <- as.numeric(difftime(Sys.time(), step_start, units = "secs"))
show_progress("CopyKAT analysis complete", step_elapsed)

# ============================================================================
# Step 4: Extract and Process Results
# ============================================================================
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("▶ Step 4/6: Processing Results\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

step_start <- Sys.time()

# Extract prediction results
pred_results <- copykat_obj$prediction
cnv_matrix <- copykat_obj$CNAmat

# Summary statistics
aneuploid_cells <- sum(pred_results$copykat.pred == "aneuploid")
diploid_cells <- sum(pred_results$copykat.pred == "diploid")
not_defined <- sum(pred_results$copykat.pred == "not.defined")

show_progress(paste0("Aneuploid cells: ", aneuploid_cells, " (", round(100 * aneuploid_cells / nrow(pred_results), 1), "%)"))
show_progress(paste0("Diploid cells: ", diploid_cells, " (", round(100 * diploid_cells / nrow(pred_results), 1), "%)"))
show_progress(paste0("Not defined: ", not_defined, " (", round(100 * not_defined / nrow(pred_results), 1), "%)"))

# Add CopyKAT predictions to Seurat metadata
pred_results_ordered <- pred_results[match(colnames(seurat_obj), pred_results$cell.names), ]
seurat_obj$copykat_pred <- pred_results_ordered$copykat.pred

# Save prediction results
write.csv(pred_results, 
          file.path(OUTPUT_DIR, "copykat_predictions.csv"), 
          row.names = FALSE)

# Save CNV matrix
write.csv(cnv_matrix, 
          file.path(OUTPUT_DIR, "copykat_CNV_matrix.csv"), 
          row.names = TRUE)

step_elapsed <- as.numeric(difftime(Sys.time(), step_start, units = "secs"))
show_progress("Results processed and saved", step_elapsed)

# ============================================================================
# Step 5: Visualization - UMAP
# ============================================================================
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("▶ Step 5/6: Generating Visualizations\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

step_start <- Sys.time()

# UMAP colored by CopyKAT prediction
show_progress("Creating UMAP plots...")

p1 <- DimPlot(seurat_obj, 
              group.by = "copykat_pred", 
              cols = c("aneuploid" = "#E41A1C", 
                      "diploid" = "#377EB8", 
                      "not.defined" = "#999999"),
              pt.size = 0.5) +
  ggtitle("CopyKAT Prediction") +
  theme_minimal() +
  theme(plot.title = element_text(hjust = 0.5, size = 16, face = "bold"))

ggsave(file.path(OUTPUT_DIR, "copykat_umap_prediction.pdf"), 
       plot = p1, width = 10, height = 8)

# UMAP by cell type with CopyKAT overlay
p2 <- DimPlot(seurat_obj, 
              group.by = "celltype_major", 
              label = TRUE, 
              repel = TRUE,
              pt.size = 0.5) +
  ggtitle("Cell Types") +
  theme_minimal() +
  theme(plot.title = element_text(hjust = 0.5, size = 16, face = "bold"))

ggsave(file.path(OUTPUT_DIR, "copykat_umap_celltype.pdf"), 
       plot = p2, width = 12, height = 8)

# Comparison plot
p3 <- DimPlot(seurat_obj, 
              split.by = "copykat_pred", 
              group.by = "celltype_major",
              ncol = 3) +
  ggtitle("Cell Types by CopyKAT Prediction") +
  theme_minimal()

ggsave(file.path(OUTPUT_DIR, "copykat_umap_split.pdf"), 
       plot = p3, width = 18, height = 6)

show_progress("UMAP plots saved")

# ============================================================================
# Step 6: Summary Statistics
# ============================================================================
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("▶ Step 6/6: Summary Statistics by Cell Type\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

step_start <- Sys.time()

# Cross-tabulation
summary_table <- table(seurat_obj$celltype_major, seurat_obj$copykat_pred)
summary_df <- as.data.frame.matrix(summary_table)
summary_df$Total <- rowSums(summary_df)
if ("aneuploid" %in% colnames(summary_df)) {
  summary_df$Aneuploid_Pct <- round(100 * summary_df$aneuploid / summary_df$Total, 1)
}

# Print table
show_progress("CopyKAT predictions by cell type:")
print(summary_df)

# Save table
write.csv(summary_df, 
          file.path(OUTPUT_DIR, "copykat_summary_by_celltype.csv"))

# Create bar plot
summary_long <- seurat_obj@meta.data %>%
  group_by(celltype_major, copykat_pred) %>%
  summarise(count = n(), .groups = "drop")

p4 <- ggplot(summary_long, aes(x = celltype_major, y = count, fill = copykat_pred)) +
  geom_bar(stat = "identity", position = "stack") +
  scale_fill_manual(values = c("aneuploid" = "#E41A1C", 
                               "diploid" = "#377EB8", 
                               "not.defined" = "#999999")) +
  theme_minimal() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 12),
        plot.title = element_text(hjust = 0.5, size = 16, face = "bold")) +
  labs(title = "CopyKAT Predictions by Cell Type",
       x = "Cell Type",
       y = "Number of Cells",
       fill = "Prediction")

ggsave(file.path(OUTPUT_DIR, "copykat_barplot.pdf"), 
       plot = p4, width = 10, height = 8)

step_elapsed <- as.numeric(difftime(Sys.time(), step_start, units = "secs"))
show_progress("Summary statistics generated", step_elapsed)

# ============================================================================
# Save Updated Seurat Object
# ============================================================================
show_progress("Saving updated Seurat object...")
saveRDS(seurat_obj, file.path(OUTPUT_DIR, "seurat_with_copykat.rds"))

# ============================================================================
# Final Summary
# ============================================================================
total_elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "mins"))

cat("\n")
cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║                    CopyKAT Analysis Complete!                            ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("CopyKAT Summary\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat(sprintf("Total Runtime:       %.2f minutes\n", total_elapsed))
cat(sprintf("Total Cells:         %d\n", ncol(seurat_obj)))
cat(sprintf("Aneuploid Cells:     %d (%.1f%%)\n", aneuploid_cells, 100 * aneuploid_cells / ncol(seurat_obj)))
cat(sprintf("Diploid Cells:       %d (%.1f%%)\n", diploid_cells, 100 * diploid_cells / ncol(seurat_obj)))
cat(sprintf("Not Defined:         %d (%.1f%%)\n", not_defined, 100 * not_defined / ncol(seurat_obj)))
cat("\nOutput Files:\n")
cat("  - Predictions:           results/copykat_output/copykat_predictions.csv\n")
cat("  - CNV matrix:            results/copykat_output/copykat_CNV_matrix.csv\n")
cat("  - Summary by cell type:  results/copykat_output/copykat_summary_by_celltype.csv\n")
cat("  - Visualizations:        results/copykat_output/*.pdf\n")
cat("  - Seurat object:         results/copykat_output/seurat_with_copykat.rds\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("✅ CopyKAT analysis complete!\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")



