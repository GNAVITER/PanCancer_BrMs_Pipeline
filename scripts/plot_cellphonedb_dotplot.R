#!/usr/bin/env Rscript

# Regenerate CellPhoneDB/Liana dotplot with improved layout so text labels do not overlap.

suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
  library(readr)
  library(scales)
})

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) {
  stop("Usage: Rscript scripts/plot_cellphonedb_dotplot.R <aggregated_csv> <output_pdf> <output_png>")
}

aggregated_csv <- args[1]
output_pdf <- args[2]
output_png <- args[3]

if (!file.exists(aggregated_csv)) {
  stop(sprintf("Aggregated CSV not found: %s", aggregated_csv))
}

df <- read_csv(aggregated_csv, show_col_types = FALSE)
if (nrow(df) == 0) {
  stop("Aggregated CSV has no rows.")
}

# Select top 20 interactions by aggregate_rank
top20 <- df %>%
  arrange(aggregate_rank) %>%
  slice_head(n = 20) %>%
  mutate(
    ligand_receptor = paste(ligand.complex, receptor.complex, sep = "→"),
    ligand_receptor = factor(ligand_receptor, levels = rev(unique(ligand_receptor))),
    target = factor(target, levels = unique(target)),
    size_metric = -log10(coalesce(cellphonedb.pvalue, 1e-6) + 1e-6)
  )

if (any(is.infinite(top20$size_metric))) {
  finite_vals <- top20$size_metric[is.finite(top20$size_metric)]
  fallback <- if (length(finite_vals) > 0) max(finite_vals) + 0.5 else 1
  top20$size_metric[is.infinite(top20$size_metric)] <- fallback
}

p <- ggplot(top20, aes(x = target, y = ligand_receptor)) +
  geom_point(
    aes(size = size_metric, color = aggregate_rank),
    alpha = 0.9
  ) +
  scale_color_viridis_c(direction = -1, option = "C",
                        name = "Aggregate rank\n(lower = better)") +
  scale_size_continuous(name = expression(-log[10](pvalue)), range = c(3, 10)) +
  theme_minimal(base_size = 10) +
  theme(
    axis.text.x = element_text(angle = 40, hjust = 1, size = 9),
    axis.text.y = element_text(size = 9),
    legend.position = "right",
    legend.title = element_text(face = "bold"),
    plot.title = element_text(hjust = 0.5, face = "bold"),
    panel.grid.major.y = element_line(color = "grey90")
  ) +
  labs(
    title = "CellPhoneDB Top20 Ligand–Receptor Interactions",
    x = "Target cell type",
    y = "Ligand → Receptor"
  )

ggsave(output_pdf, plot = p, width = 10, height = 8)
ggsave(output_png, plot = p, width = 10, height = 8, dpi = 300)

cat("Dotplot saved to:\n", output_pdf, "\n", output_png, "\n")
