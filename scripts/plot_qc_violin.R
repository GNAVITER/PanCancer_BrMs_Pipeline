#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(Seurat)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
})

args <- commandArgs(trailingOnly = TRUE)
input_rds <- ifelse(length(args) >= 1, args[1], "results/scdblfinder_output/seurat_with_doublets.rds")
output_pdf <- ifelse(length(args) >= 2, args[2], "paper_project/03_figures/Figure13_qc_violin.pdf")
output_png <- ifelse(length(args) >= 3, args[3], "paper_project/03_figures/Figure13_qc_violin.png")

if (!file.exists(input_rds)) {
  stop(sprintf("Input RDS not found: %s", input_rds))
}

seurat_obj <- readRDS(input_rds)
features <- c("nFeature_RNA", "nCount_RNA", "percent.mt")
missing <- setdiff(features, colnames(seurat_obj@meta.data))
if (length(missing) > 0) {
  stop(sprintf("Missing meta.data columns: %s", paste(missing, collapse = ", ")))
}

qc_df <- seurat_obj@meta.data %>%
  select(all_of(features)) %>%
  mutate(cell = rownames(seurat_obj@meta.data)) %>%
  pivot_longer(cols = all_of(features), names_to = "metric", values_to = "value") %>%
  mutate(metric_label = case_when(
    metric == "nFeature_RNA" ~ "nFeature_RNA\n(基因数)",
    metric == "nCount_RNA"   ~ "nCount_RNA\n(UMI)",
    metric == "percent.mt"   ~ "percent.mt\n(线粒体%)",
    TRUE ~ metric
  ))

palette <- c(
  "nFeature_RNA\n(基因数)" = "#80b1d3",
  "nCount_RNA\n(UMI)" = "#b3de69",
  "percent.mt\n(线粒体%)" = "#fb8072"
)

plot_obj <- ggplot(qc_df, aes(x = metric_label, y = value, fill = metric_label)) +
  geom_violin(scale = "width", color = NA, alpha = 0.85) +
  geom_boxplot(width = 0.15, outlier.size = 0.2, fill = "white", color = "#333333") +
  facet_wrap(~metric_label, scales = "free_y", nrow = 1) +
  scale_fill_manual(values = palette, guide = "none") +
  theme_minimal(base_size = 12) +
  theme(
    strip.text = element_text(face = "bold"),
    axis.title.x = element_blank(),
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    panel.grid.major.x = element_blank(),
    panel.grid.minor = element_blank()
  ) +
  labs(y = "数值", title = "Quality Control Metrics Before Filtering", subtitle = sprintf("细胞数: %s", scales::comma(nrow(seurat_obj@meta.data))))

ggsave(output_pdf, plot_obj, width = 11, height = 4, dpi = 300)
ggsave(output_png, plot_obj, width = 11, height = 4, dpi = 300)

message("QC violin plots saved to:")
message(output_pdf)
message(output_png)
