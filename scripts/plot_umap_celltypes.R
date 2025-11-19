#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(scales)
  library(tibble)
})

args <- commandArgs(trailingOnly = TRUE)
input_rds <- ifelse(length(args) >= 1, args[1], "results/scdblfinder_output/seurat_filtered.rds")
output_pdf <- ifelse(length(args) >= 2, args[2], "paper_project/03_figures/Figure16_umap_celltypes.pdf")
output_png <- ifelse(length(args) >= 3, args[3], "paper_project/03_figures/Figure16_umap_celltypes.png")
summary_csv <- ifelse(length(args) >= 4, args[4], "paper_project/03_figures/celltype_composition.csv")

if (!file.exists(input_rds)) {
  stop(sprintf("Input RDS not found: %s", input_rds))
}

seurat_obj <- readRDS(input_rds)

if (!"umap" %in% names(seurat_obj@reductions)) {
  if (!"pca" %in% names(seurat_obj@reductions)) {
    seurat_obj <- RunPCA(seurat_obj, npcs = 50)
  }
  seurat_obj <- RunUMAP(seurat_obj, dims = 1:30, reduction.name = "umap")
}

emb <- Embeddings(seurat_obj, "umap") %>% as.data.frame() %>% rownames_to_column("cell")
colnames(emb) <- c("cell", "UMAP_1", "UMAP_2")

meta <- seurat_obj@meta.data %>% rownames_to_column("cell")
if (!"celltype_major" %in% colnames(meta)) {
  stop("celltype_major column not found in metadata.")
}

# Compose factor levels ordered by abundance
composition <- meta %>% count(celltype_major, name = "cells") %>% arrange(desc(cells))
composition <- composition %>% mutate(fraction = cells / sum(cells))
write_csv(composition, summary_csv)

meta$celltype_major <- factor(meta$celltype_major, levels = composition$celltype_major)
plot_df <- meta %>% select(cell, celltype_major) %>% left_join(emb, by = "cell")

n_types <- nlevels(meta$celltype_major)
if (n_types <= 12) {
  palette <- brewer_pal(type = "qual", palette = "Set3")(n_types)
} else {
  palette <- hue_pal()(n_types)
}
names(palette) <- levels(meta$celltype_major)

celltype_plot <- ggplot(plot_df, aes(x = UMAP_1, y = UMAP_2, color = celltype_major)) +
  geom_point(size = 0.4, alpha = 0.9) +
  scale_color_manual(values = palette, guide = guide_legend(override.aes = list(size = 3), title = "Cell type")) +
  theme_minimal(base_size = 12) +
  theme(
    panel.grid = element_blank(),
    plot.title = element_text(face = "bold"),
    legend.position = "right"
  ) +
  labs(title = "UMAP: CID44971 cell type annotation", subtitle = "Annotation from metadata celltype_major", x = "UMAP 1", y = "UMAP 2")

ggsave(output_pdf, celltype_plot, width = 7.2, height = 5.8, dpi = 320)
ggsave(output_png, celltype_plot, width = 7.2, height = 5.8, dpi = 320)

message("Cell type UMAP saved to:")
message(output_pdf)
message(output_png)
message("Cell type composition written to:")
message(summary_csv)
