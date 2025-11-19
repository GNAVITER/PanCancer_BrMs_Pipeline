#!/bin/bash
set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🧬 pySCENIC - Gene Regulatory Network Inference"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Input:  SCTransform normalized expression data"
echo "Output: results/pyscenic_output/"
echo "Time:   ~30-60 minutes (with GRNBoost2 + cisTarget)"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Check if data export exists
if [ ! -f "results/python_export/expression.mtx" ]; then
    echo "❌ Error: Exported data not found!"
    echo "   Please run data export first:"
    echo "   docker run ... Rscript bin/R/export_seurat_for_python.R"
    exit 1
fi

# Check if databases exist
if [ ! -f "data/pyscenic_databases/hg38_500bp_up_100bp_down_full_tx_v10_clust.genes_vs_motifs.rankings.feather" ]; then
    echo "❌ Error: pySCENIC databases not found!"
    echo "   Expected: data/pyscenic_databases/*.feather"
    exit 1
fi

echo "✅ Data export found: $(du -h results/python_export/expression.mtx | cut -f1)"
echo "✅ Databases found: $(ls data/pyscenic_databases/*.feather | wc -l) file(s)"
echo ""
echo "Starting pySCENIC analysis..."
echo ""

# Activate conda environment and run pySCENIC
cd /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline

eval "$(conda shell.zsh hook)"
conda activate pancancer_python

# Create output directory
mkdir -p results/pyscenic_output

# Run pySCENIC with proper arguments
# Usage: python pyscenic_complete.py <export_dir> <output_dir> <celltype_col> <db_dir>
python bin/Python/pyscenic_complete.py \
  results/python_export \
  results/pyscenic_output \
  celltype_major \
  data/pyscenic_databases

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ pySCENIC analysis complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📁 Results location: results/pyscenic_output/"
echo ""
echo "Output files:"
echo "  - adjacencies.csv            (GRNBoost2 co-expression network)"
echo "  - regulons.csv               (Motif-enriched regulons)"
echo "  - auc_matrix.csv             (AUC scores per cell)"
echo "  - *.pdf                      (6 visualization plots)"
echo "  - pyscenic_run.log           (Complete log)"
echo ""
echo "Next steps:"
echo "  1. Check regulons.csv for identified TF regulons"
echo "  2. View PDF plots for regulatory network"
echo "  3. Integrate with Seurat for downstream analysis"
echo ""

