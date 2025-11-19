#!/bin/bash
set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🧬 CIN Metrics Calculation (Chromosomal Instability)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Input:  CopyKAT CNV matrix (1.6 GB)"
echo "Output: results/cin_metrics_output/"
echo "Time:   ~3-5 minutes"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Check if CopyKAT results exist
if [ ! -f "results/copykat_output/copykat_CNV_matrix.csv" ]; then
    echo "❌ Error: CopyKAT results not found!"
    echo "   Please run CopyKAT analysis first."
    echo "   Expected file: results/copykat_output/copykat_CNV_matrix.csv"
    exit 1
fi

echo "✅ CopyKAT results found"
echo "   CNV matrix: $(du -h results/copykat_output/copykat_CNV_matrix.csv | cut -f1)"
echo ""
echo "Starting CIN metrics calculation..."
echo ""

docker run --rm \
  -v /Users/khugjil-devstation/Downloads/google-chrome/CID44971:/data \
  -v /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline:/workspace \
  -w /workspace \
  --memory=20g \
  --cpus=8 \
  pancancer_brms/full-r-env:latest \
  Rscript bin/R/15_cinmetrics_from_copykat.R

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ CIN metrics analysis complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📁 Results location: results/cin_metrics_output/"
echo ""
echo "Output files:"
echo "  - cin_metrics_per_cell.csv       (CIN scores for each cell)"
echo "  - cin_metrics_by_celltype.csv    (Summary by cell type)"
echo "  - cin_metrics_summary.csv        (Overall statistics)"
echo "  - *.pdf                          (4 visualization plots)"
echo ""
echo "Next steps:"
echo "  1. Check cin_metrics_by_celltype.csv for cell type comparison"
echo "  2. View PDF plots for visual analysis"
echo "  3. Load seurat_with_cin_metrics.rds for integrated analysis"
echo ""



