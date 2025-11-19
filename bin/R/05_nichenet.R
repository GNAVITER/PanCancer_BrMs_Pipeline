#!/usr/bin/env Rscript
# NicheNet: Predict Ligand-Target Gene Links
# Input: Seurat RDS object
# Output: NicheNet predictions

suppressPackageStartupMessages({
  library(Seurat)
  library(nichenetr)
  library(dplyr)
  library(ggplot2)
  library(tidyr)
})

# ==============================================================================
# Parse Arguments
# ==============================================================================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 5) {
  stop(paste(
    "Usage: Rscript 05_nichenet.R <input.rds> <output_dir>",
    "<celltype_column> <sender_celltype> <receiver_celltype>"
  ))
}

input_rds <- args[1]
output_dir <- args[2]
celltype_col <- args[3]
sender <- args[4]
receiver <- args[5]

cat("========================================\n")
cat("NicheNet Ligand-Target Prediction\n")
cat("========================================\n")
cat(sprintf("Input:         %s\n", input_rds))
cat(sprintf("Output dir:    %s\n", output_dir))
cat(sprintf("Sender:        %s\n", sender))
cat(sprintf("Receiver:      %s\n", receiver))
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

# Validate cell types
if (!sender %in% unique(seurat_obj@meta.data[[celltype_col]])) {
  stop(sprintf("Sender cell type '%s' not found!", sender))
}
if (!receiver %in% unique(seurat_obj@meta.data[[celltype_col]])) {
  stop(sprintf("Receiver cell type '%s' not found!", receiver))
}

cat(sprintf("  - %d cells x %d genes\n", ncol(seurat_obj), nrow(seurat_obj)))

# ==============================================================================
# 2. Load NicheNet Networks
# ==============================================================================
cat("\n[2/6] Loading NicheNet ligand-target network...\n")

# Load pre-built networks
ligand_target_matrix <- readRDS(url(
  "https://zenodo.org/record/3260758/files/ligand_target_matrix.rds"
))
cat(sprintf("  - Ligand-target matrix: %d ligands x %d targets\n",
            nrow(ligand_target_matrix), ncol(ligand_target_matrix)))

lr_network <- readRDS(url(
  "https://zenodo.org/record/3260758/files/lr_network.rds"
))
cat(sprintf("  - L-R network: %d interactions\n", nrow(lr_network)))

weighted_networks <- readRDS(url(
  "https://zenodo.org/record/3260758/files/weighted_networks.rds"
))
cat("  - Weighted networks loaded\n")

# ==============================================================================
# 3. Define Cell Populations
# ==============================================================================
cat("\n[3/6] Defining sender and receiver populations...\n")

# Set identity
Idents(seurat_obj) <- celltype_col

# Get expressed genes in receiver cells
receiver_cells <- WhichCells(seurat_obj, idents = receiver)
cat(sprintf("  - Receiver cells (%s): %d\n", receiver, length(receiver_cells)))

# Get expressed genes (at least 10% of cells)
expressed_genes_receiver <- get_expressed_genes(
  receiver, 
  seurat_obj, 
  pct = 0.10
)
cat(sprintf("  - Expressed genes in receiver: %d\n", 
            length(expressed_genes_receiver)))

# Define background genes
background_genes <- expressed_genes_receiver

# ==============================================================================
# 4. Find Differentially Expressed Genes
# ==============================================================================
cat("\n[4/6] Finding differentially expressed genes...\n")

# Find DEGs in receiver cells (vs other cells)
seurat_obj_subset <- SetIdent(seurat_obj, value = seurat_obj@meta.data[[celltype_col]])

de_genes <- FindMarkers(
  seurat_obj,
  ident.1 = receiver,
  logfc.threshold = 0.25,
  min.pct = 0.1
) %>%
  tibble::rownames_to_column("gene") %>%
  filter(p_val_adj <= 0.05) %>%
  arrange(desc(avg_log2FC))

cat(sprintf("  - DE genes found: %d\n", nrow(de_genes)))

# Define gene set of interest (top upregulated genes)
geneset_oi <- de_genes %>%
  filter(avg_log2FC > 0) %>%
  pull(gene) %>%
  head(250)  # Top 250 genes

cat(sprintf("  - Genes of interest: %d\n", length(geneset_oi)))

# ==============================================================================
# 5. NicheNet Ligand Activity Analysis
# ==============================================================================
cat("\n[5/6] Running NicheNet ligand activity analysis...\n")

# Get expressed genes in sender
sender_cells <- WhichCells(seurat_obj, idents = sender)
cat(sprintf("  - Sender cells (%s): %d\n", sender, length(sender_cells)))

expressed_genes_sender <- get_expressed_genes(
  sender,
  seurat_obj,
  pct = 0.10
)

# Get potential ligands
ligands <- lr_network %>%
  pull(from) %>%
  unique()

expressed_ligands <- intersect(ligands, expressed_genes_sender)
cat(sprintf("  - Potential ligands: %d\n", length(expressed_ligands)))

# Get receptors
receptors <- lr_network %>%
  pull(to) %>%
  unique()

expressed_receptors <- intersect(receptors, expressed_genes_receiver)
cat(sprintf("  - Potential receptors: %d\n", length(expressed_receptors)))

# Filter ligand-receptor network
potential_ligands <- lr_network %>%
  filter(from %in% expressed_ligands & to %in% expressed_receptors) %>%
  pull(from) %>%
  unique()

cat(sprintf("  - Ligands with expressed receptors: %d\n", 
            length(potential_ligands)))

# Predict ligand activities
ligand_activities <- predict_ligand_activities(
  geneset = geneset_oi,
  background_expressed_genes = background_genes,
  ligand_target_matrix = ligand_target_matrix,
  potential_ligands = potential_ligands
)

cat(sprintf("  - Ligand activities calculated: %d\n", 
            nrow(ligand_activities)))

# ==============================================================================
# 6. Extract Top Ligands and Targets
# ==============================================================================
cat("\n[6/6] Extracting top ligand-target predictions...\n")

# Get best ligands
best_ligands <- ligand_activities %>%
  top_n(20, pearson) %>%
  arrange(desc(pearson)) %>%
  pull(test_ligand)

cat(sprintf("  - Top ligands: %d\n", length(best_ligands)))

# Get active ligand-target links
active_ligand_target_links <- best_ligands %>%
  lapply(get_weighted_ligand_target_links,
         geneset = geneset_oi,
         ligand_target_matrix = ligand_target_matrix,
         n = 200) %>%
  bind_rows()

cat(sprintf("  - Ligand-target links: %d\n", 
            nrow(active_ligand_target_links)))

# ==============================================================================
# Save Results
# ==============================================================================
cat("\nSaving results...\n")

# Save ligand activities
write.csv(ligand_activities,
          file = file.path(output_dir, "nichenet_ligand_activities.csv"),
          row.names = FALSE)
cat("  - Saved: nichenet_ligand_activities.csv\n")

# Save ligand-target links
write.csv(active_ligand_target_links,
          file = file.path(output_dir, "nichenet_ligand_target_links.csv"),
          row.names = FALSE)
cat("  - Saved: nichenet_ligand_target_links.csv\n")

# Save all results as RDS
saveRDS(list(
  ligand_activities = ligand_activities,
  ligand_target_links = active_ligand_target_links,
  best_ligands = best_ligands,
  sender = sender,
  receiver = receiver
), file = file.path(output_dir, "nichenet_results.rds"))
cat("  - Saved: nichenet_results.rds\n")

# ==============================================================================
# Visualizations
# ==============================================================================
cat("\nGenerating visualizations...\n")

# 1. Ligand activity heatmap
p1 <- ligand_activities %>%
  top_n(20, pearson) %>%
  ggplot(aes(x = reorder(test_ligand, pearson), y = pearson)) +
  geom_col(fill = "steelblue") +
  coord_flip() +
  labs(x = "Ligand", y = "Pearson correlation",
       title = "Top Ligand Activities") +
  theme_minimal()

ggsave(file.path(output_dir, "nichenet_ligand_activity_barplot.pdf"),
       plot = p1, width = 8, height = 6)
cat("  - Saved: nichenet_ligand_activity_barplot.pdf\n")

# 2. Ligand-target heatmap
if (nrow(active_ligand_target_links) > 0) {
  # Prepare matrix for heatmap
  ligand_target_matrix_top <- active_ligand_target_links %>%
    filter(ligand %in% head(best_ligands, 10)) %>%
    spread(target, weight, fill = 0) %>%
    tibble::column_to_rownames("ligand") %>%
    as.matrix()
  
  if (ncol(ligand_target_matrix_top) > 0) {
    pdf(file.path(output_dir, "nichenet_ligand_target_heatmap.pdf"),
        width = 12, height = 8)
    pheatmap::pheatmap(
      ligand_target_matrix_top,
      color = colorRampPalette(c("white", "red"))(100),
      main = "Ligand-Target Regulatory Potential",
      fontsize = 8
    )
    dev.off()
    cat("  - Saved: nichenet_ligand_target_heatmap.pdf\n")
  }
}

# ==============================================================================
# Summary
# ==============================================================================
cat("\n========================================\n")
cat("✓ NicheNet Analysis Complete\n")
cat("========================================\n")
cat(sprintf("Sender: %s → Receiver: %s\n", sender, receiver))
cat(sprintf("Total ligands analyzed: %d\n", nrow(ligand_activities)))
cat(sprintf("Top ligands: %d\n", length(best_ligands)))
cat(sprintf("Ligand-target links: %d\n", nrow(active_ligand_target_links)))
cat("\n")

# Print top 5 ligands
cat("Top 5 ligands by activity:\n")
print(head(ligand_activities %>% arrange(desc(pearson)), 5))

