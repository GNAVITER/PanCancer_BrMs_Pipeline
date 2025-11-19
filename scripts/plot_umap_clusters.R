#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(scales)
})

args <- commandArgs(trailingOnly = TRUE)
input_rds <- ifelse(length(args) >= 1, args[1], "results/scdblfinder_output/seurat_filtered.rds")
output_pdf <- ifelse(length(args) >= 2, args[2], "paper_project/03_figures/Figure15_umap_clusters.pdf")
output_png <- ifelse(length(args) >= 3, args[3], "paper_project/03_figures/Figure15_umap_clusters.png")
summary_csv <- ifelse(length(args) >= 4, args[4], "paper_project/03_figures/cluster_celltype_summary.csv")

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

emb <- Embeddings(seurat_obj, "umap") %>%
  as.data.frame() %>%
  tibble::rownames_to_column("cell")
colnames(emb) <- c("cell", "UMAP_1", "UMAP_2")

meta <- seurat_obj@meta.data %>%
  tibble::rownames_to_column("cell")
if (!"celltype_major" %in% colnames(meta)) {
  meta$celltype_major <- "Unknown"
}
meta$cluster <- factor(seurat_obj$seurat_clusters)

cluster_summary <- meta %>%
  count(cluster, celltype_major, name = "cells") %>%
  group_by(cluster) %>%
  mutate(frac = cells / sum(cells)) %>%
  arrange(cluster, desc(frac)) %>%
  slice_head(n = 1) %>%
  ungroup() %>%
  mutate(label = sprintf("C%s · %s", cluster, celltype_major))
write_csv(cluster_summary, summary_csv)

plot_df <- meta %>%
  select(cell, cluster, celltype_major) %>%
  left_join(emb, by = "cell")

n_clusters <- length(levels(meta$cluster))
if (n_clusters <= 12) {
  palette <- brewer_pal(type = "qual", palette = "Set3")(n_clusters)
} else {
  palette <- hue_pal()(n_clusters)
}
names(palette) <- levels(meta$cluster)

cluster_plot <- ggplot(plot_df, aes(x = UMAP_1, y = UMAP_2, color = cluster)) +
  geom_point(size = 0.35, alpha = 0.9) +
  scale_color_manual(values = palette, guide = guide_legend(override.aes = list(size = 3), title = "Seurat cluster")) +
  theme_minimal(base_size = 12) +
  theme(
    panel.grid = element_blank(),
    plot.title = element_text(face = "bold"),
    legend.position = "right"
  ) +
  labs(title = "UMAP: CID44971 clusters", x = "UMAP 1", y = "UMAP 2")

ggsave(output_pdf, cluster_plot, width = 7.2, height = 5.8, dpi = 320)
ggsave(output_png, cluster_plot, width = 7.2, height = 5.8, dpi = 320)

message("UMAP cluster plots saved to:")
message(output_pdf)
message(output_png)
message("Cluster summary written to:")
message(summary_csv)
