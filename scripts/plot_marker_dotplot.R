#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
})

args <- commandArgs(trailingOnly = TRUE)
input_rds <- ifelse(length(args) >= 1, args[1], "results/scdblfinder_output/seurat_filtered.rds")
output_pdf <- ifelse(length(args) >= 2, args[2], "paper_project/03_figures/Figure17_marker_dotplot.pdf")
output_png <- ifelse(length(args) >= 3, args[3], "paper_project/03_figures/Figure17_marker_dotplot.png")

if (!file.exists(input_rds)) {
  stop(sprintf("Input RDS not found: %s", input_rds))
}

seurat_obj <- readRDS(input_rds)
DefaultAssay(seurat_obj) <- "RNA"

marker_list <- c(
  "EPCAM", "KRT8", "KRT19",
  "CD3D", "KLRD1",
  "LYZ", "AIF1",
  "CD79A",
  "DCN", "TAGLN",
  "CLDN5"
)
marker_list <- intersect(marker_list, rownames(seurat_obj))

plot_obj <- DotPlot(
  seurat_obj,
  features = marker_list,
  group.by = "celltype_major"
) +
  scale_color_gradient(low = "#f7f7f7", high = "#08306b", guide = guide_colorbar(title = "平均表达")) +
  theme_minimal(base_size = 12) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1), panel.grid = element_blank()) +
  labs(title = "Marker DotPlot", x = "Cell type", y = "Marker")

ggsave(output_pdf, plot_obj, width = 7.5, height = 5.5, dpi = 320)
ggsave(output_png, plot_obj, width = 7.5, height = 5.5, dpi = 320)

message("Marker dot plots saved to:")
message(output_pdf)
message(output_png)
