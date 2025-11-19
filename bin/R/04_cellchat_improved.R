#!/usr/bin/env Rscript
# CellChat: Cell-Cell Communication Network Analysis (Improved Version)
# Input: Seurat RDS object
# Output: CellChat object with improved visualizations

suppressPackageStartupMessages({
  library(Seurat)
  library(CellChat)
  library(dplyr)
  library(ggplot2)
  library(patchwork)
})

# ==============================================================================
# Parse Arguments
# ==============================================================================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) {
  stop("Usage: Rscript 04_cellchat_improved.R <input.rds> <output_dir> <celltype_column>")
}

input_rds <- args[1]
output_dir <- args[2]
celltype_col <- args[3]

cat("========================================\n")
cat("CellChat Network Analysis (Improved)\n")
cat("========================================\n")
cat(sprintf("Input:         %s\n", input_rds))
cat(sprintf("Output dir:    %s\n", output_dir))
cat(sprintf("Cell type col: %s\n", celltype_col))
cat("\n")

# Create output directory
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

# ==============================================================================
# 1. Load Data
# ==============================================================================
cat("[1/6] Loading Seurat object...\n")
seurat_obj <- readRDS(input_rds)

cat(sprintf("  - %d cells x %d genes\n", ncol(seurat_obj), nrow(seurat_obj)))

# Validate celltype column
if (!celltype_col %in% colnames(seurat_obj@meta.data)) {
  stop(sprintf("Cell type column '%s' not found!", celltype_col))
}

celltype_counts <- table(seurat_obj@meta.data[[celltype_col]])
cat("  - Cell types:\n")
print(celltype_counts)

# ==============================================================================
# 2. Create CellChat Object
# ==============================================================================
cat("\n[2/6] Creating CellChat object...\n")

# Extract data and metadata
cat("  - Extracting normalized data...\n")

# Check Seurat version
seurat_version <- packageVersion("Seurat")
cat(sprintf("  - Seurat version: %s\n", seurat_version))

# Check available assays
available_assays <- names(seurat_obj@assays)
cat(sprintf("  - Available assays: %s\n", paste(available_assays, collapse = ", ")))

# Determine which assay to use (prefer SCT if available, otherwise RNA)
if ("SCT" %in% available_assays) {
  assay_to_use <- "SCT"
  cat("  - Using SCT assay (SCTransform normalized data)\n")
} else {
  assay_to_use <- "RNA"
  cat("  - Using RNA assay\n")
}

# Extract data based on Seurat version and assay type
if (seurat_version >= "5.0.0") {
  # Seurat v5
  if (assay_to_use == "SCT") {
    # SCT assay in Seurat v5
    data_input <- GetAssayData(seurat_obj, assay = "SCT", layer = "data")
  } else {
    # RNA assay - join layers if needed
    if (length(seurat_obj@assays$RNA@layers) > 0) {
      cat("  - Joining RNA layers for Seurat v5...\n")
      seurat_obj <- JoinLayers(seurat_obj, assay = "RNA")
    }
    data_input <- GetAssayData(seurat_obj, assay = "RNA", layer = "data")
  }
} else {
  # Seurat v4
  data_input <- GetAssayData(seurat_obj, assay = assay_to_use, slot = "data")
}

# Check if data is valid
if (is.null(data_input) || nrow(data_input) == 0 || ncol(data_input) == 0) {
  stop(sprintf("Error: Extracted data matrix from %s assay is empty!", assay_to_use))
}

cat(sprintf("  - Data matrix: %d genes x %d cells\n", 
            nrow(data_input), ncol(data_input)))

# Prepare metadata
meta <- seurat_obj@meta.data
# Use the original cell type labels directly (no prefix needed)
meta$labels <- meta[[celltype_col]]

cat(sprintf("  - Cells: %d\n", nrow(meta)))
cat(sprintf("  - Cell groups: %d\n", length(unique(meta$labels))))

# Create CellChat object
cellchat <- createCellChat(
  object = data_input,
  meta = meta,
  group.by = "labels"
)

cat(sprintf("  - CellChat object created: %d cells\n", 
            nrow(cellchat@meta)))

# ==============================================================================
# 3. Set Ligand-Receptor Database
# ==============================================================================
cat("\n[3/6] Loading ligand-receptor database...\n")

# Load CellChat database (human)
CellChatDB <- CellChatDB.human
cat(sprintf("  - Database loaded: %d interactions\n", 
            nrow(CellChatDB$interaction)))

# Use all interactions (secreted signaling + ECM-receptor + cell-cell contact)
CellChatDB.use <- CellChatDB
cellchat@DB <- CellChatDB.use

# Subset data to include only genes in the database
cellchat <- subsetData(cellchat)
cat(sprintf("  - Genes in database: %d\n", nrow(cellchat@data.signaling)))

# ==============================================================================
# 4. Identify Over-expressed Interactions
# ==============================================================================
cat("\n[4/6] Identifying over-expressed interactions...\n")

# Identify over-expressed genes and interactions
cellchat <- identifyOverExpressedGenes(cellchat)
cellchat <- identifyOverExpressedInteractions(cellchat)

# ==============================================================================
# 5. Compute Communication Probability
# ==============================================================================
cat("\n[5/6] Computing communication probability...\n")

# Compute communication probability
cellchat <- computeCommunProb(cellchat)

# Filter out sparse interactions
cellchat <- filterCommunication(cellchat, min.cells = 10)

# Compute pathway-level communication
cellchat <- computeCommunProbPathway(cellchat)

# Aggregate network
cellchat <- aggregateNet(cellchat)

cat(sprintf("  - Number of interactions: %d\n", 
            sum(cellchat@net$count)))

# ==============================================================================
# 6. Network Analysis and Improved Visualization
# ==============================================================================
cat("\n[6/6] Network analysis and improved visualization...\n")

# Save CellChat object
cat("\nSaving results...\n")
saveRDS(cellchat, file.path(output_dir, "cellchat_object.rds"))
cat("  - Saved: cellchat_object.rds\n")

# Save interaction table
interaction_df <- subsetCommunication(cellchat)
write.csv(interaction_df, 
          file.path(output_dir, "cellchat_interactions.csv"),
          row.names = FALSE)
cat("  - Saved: cellchat_interactions.csv\n")

cat("\nGenerating improved visualizations...\n")

# Get cell type colors
cell_types <- levels(cellchat@idents)
n_types <- length(cell_types)

# Create a color palette
if (n_types <= 9) {
  colors <- RColorBrewer::brewer.pal(max(3, n_types), "Set1")[1:n_types]
} else {
  colors <- scales::hue_pal()(n_types)
}
names(colors) <- cell_types

# 1. Circle plot with better layout
cat("  - Generating circle plot...\n")
pdf(file.path(output_dir, "cellchat_circle_plot_improved.pdf"), 
    width = 16, height = 16)
par(mfrow = c(1,1), mar = c(1,1,1,1))
netVisual_circle(cellchat@net$count, 
                 vertex.weight = as.numeric(table(cellchat@idents)),
                 weight.scale = TRUE,
                 label.edge = FALSE,
                 vertex.label.cex = 1.2,
                 title.name = "Number of Interactions",
                 color.use = colors)
dev.off()
cat("  - Saved: cellchat_circle_plot_improved.pdf\n")

# 2. Heatmap with better labels
cat("  - Generating heatmap...\n")
pdf(file.path(output_dir, "cellchat_heatmap_improved.pdf"), 
    width = 12, height = 10)
netVisual_heatmap(cellchat, 
                  color.heatmap = "Reds",
                  color.use = colors,
                  title.name = "Interaction Strength",
                  font.size = 10,
                  font.size.title = 14)
dev.off()
cat("  - Saved: cellchat_heatmap_improved.pdf\n")

# 3. Signaling roles with better spacing
cat("  - Generating signaling roles plot...\n")
pdf(file.path(output_dir, "cellchat_signaling_roles_improved.pdf"), 
    width = 14, height = 10)
cellchat <- netAnalysis_computeCentrality(cellchat, slot.name = "netP")
netAnalysis_signalingRole_scatter(cellchat, 
                                   color.use = colors,
                                   label.size = 4)
dev.off()
cat("  - Saved: cellchat_signaling_roles_improved.pdf\n")

# 4. Bubble plot for top pathways with better readability
cat("  - Generating bubble plot for top pathways...\n")
# Get top pathways
pathway_strength <- cellchat@netP$prob %>% 
  apply(3, sum) %>% 
  sort(decreasing = TRUE)
top_pathways <- names(pathway_strength)[1:min(20, length(pathway_strength))]

pdf(file.path(output_dir, "cellchat_bubble_plot_improved.pdf"), 
    width = 14, height = 12)
netVisual_bubble(cellchat, 
                 sources.use = 1:n_types,
                 targets.use = 1:n_types,
                 signaling = top_pathways,
                 remove.isolate = FALSE,
                 font.size = 10,
                 font.size.title = 14,
                 angle.x = 45)
dev.off()
cat("  - Saved: cellchat_bubble_plot_improved.pdf\n")

# 5. Bar plot for cell type interaction overview
cat("  - Generating cell type interaction overview...\n")
pdf(file.path(output_dir, "cellchat_celltype_overview.pdf"), 
    width = 14, height = 10)
par(mfrow = c(1,2), mar = c(6,4,4,2))

# Outgoing interactions
tryCatch({
  netVisual_barplot(cellchat, 
                    signaling = NULL,
                    color.use = colors)
}, error = function(e) {
  plot.new()
  text(0.5, 0.5, "Outgoing interactions plot not available", cex = 1.5)
})

# Incoming interactions  
tryCatch({
  netVisual_barplot(cellchat, 
                    signaling = NULL,
                    color.use = colors)
}, error = function(e) {
  plot.new()
  text(0.5, 0.5, "Incoming interactions plot not available", cex = 1.5)
})
dev.off()
cat("  - Saved: cellchat_celltype_overview.pdf\n")

# 6. Individual pathway plots for top pathways (first 5)
cat("  - Generating individual pathway plots...\n")
pdf(file.path(output_dir, "cellchat_top_pathways.pdf"), 
    width = 16, height = 12)
par(mfrow = c(2,3), mar = c(2,2,3,2))

for (i in 1:min(5, length(top_pathways))) {
  pathway <- top_pathways[i]
  tryCatch({
    netVisual_aggregate(cellchat, 
                       signaling = pathway,
                       vertex.receiver = NULL,
                       color.use = colors,
                       vertex.label.cex = 1.0,
                       edge.width.max = 8,
                       title.name = pathway)
  }, error = function(e) {
    cat(sprintf("  ⚠ Could not plot pathway: %s\n", pathway))
  })
}
dev.off()
cat("  - Saved: cellchat_top_pathways.pdf\n")

# 7. Summary plot
cat("  - Generating summary plot...\n")
pdf(file.path(output_dir, "cellchat_summary.pdf"), 
    width = 16, height = 10)
par(mfrow = c(1,2), mar = c(4,4,2,1))

# Network centrality
netAnalysis_signalingRole_network(cellchat, 
                                   signaling = NULL,
                                   width = 10,
                                   height = 8,
                                   font.size = 10)
dev.off()
cat("  - Saved: cellchat_summary.pdf\n")

# Print summary
cat("\n========================================\n")
cat("✓ CellChat Analysis Complete\n")
cat("========================================\n\n")

cat("Network Summary:\n")
cat(sprintf("  Total interactions: %d\n", sum(cellchat@net$count)))
cat(sprintf("  Interaction strength: %.2f\n", sum(cellchat@net$weight)))
cat(sprintf("  Signaling pathways: %d\n", length(pathway_strength)))
cat("\nTop 5 signaling pathways:\n")
print(head(pathway_strength, 5))
cat("\nCell types analyzed:\n")
print(cell_types)
cat("\n")

