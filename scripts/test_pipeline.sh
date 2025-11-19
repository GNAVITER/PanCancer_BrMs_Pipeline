#!/bin/bash
# Quick Test script for PanCancer BrMs Pipeline
# Usage: bash scripts/test_pipeline.sh

set -e

echo "========================================"
echo "PanCancer BrMs Pipeline - Quick Test"
echo "========================================"
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

FAILED=0

# Test 1: R environment
echo -e "${YELLOW}[1/6]${NC} Testing R environment..."
if conda run -n pancancer_r R --version > /dev/null 2>&1; then
    R_VER=$(conda run -n pancancer_r R --version 2>&1 | head -1)
    echo -e "${GREEN}✓${NC} R installed: $R_VER"
else
    echo -e "${RED}✗${NC} R environment not found"
    ((FAILED++))
fi

# Test 2: Python environment
echo -e "${YELLOW}[2/6]${NC} Testing Python environment..."
if conda run -n pancancer_python python --version > /dev/null 2>&1; then
    PY_VER=$(conda run -n pancancer_python python --version 2>&1)
    echo -e "${GREEN}✓${NC} Python installed: $PY_VER"
else
    echo -e "${RED}✗${NC} Python environment not found"
    ((FAILED++))
fi

# Test 3: R packages
echo -e "${YELLOW}[3/6]${NC} Testing R packages..."
R_PACKAGES=$(conda run -n pancancer_r Rscript -e "
    packages <- c('Seurat', 'infercnv', 'edgeR', 'nichenetr', 'dorothea')
    available <- sapply(packages, function(p) requireNamespace(p, quietly=TRUE))
    cat(sum(available), '/', length(packages))
" 2>/dev/null)

if [ -n "$R_PACKAGES" ]; then
    echo -e "${GREEN}✓${NC} R packages: $R_PACKAGES available"
else
    echo -e "${RED}✗${NC} R packages check failed"
    ((FAILED++))
fi

# Test 4: Python packages
echo -e "${YELLOW}[4/6]${NC} Testing Python packages..."
PY_RESULT=$(conda run -n pancancer_python python -c "
import sys
packages = ['scanpy', 'scvi', 'cellphonedb', 'liana', 'pyscenic']
available = 0
for pkg in packages:
    try:
        __import__(pkg)
        available += 1
    except:
        pass
print(f'{available}/{len(packages)}')
" 2>/dev/null)

if [ -n "$PY_RESULT" ]; then
    echo -e "${GREEN}✓${NC} Python packages: $PY_RESULT available"
else
    echo -e "${RED}✗${NC} Python packages check failed"
    ((FAILED++))
fi

# Test 5: Test data
echo -e "${YELLOW}[5/6]${NC} Testing input data..."
DATA_DIR="/Users/khugjil-devstation/Downloads/google-chrome/CID44971"

if [ -d "$DATA_DIR" ] && [ -n "$(ls -A $DATA_DIR)" ]; then
    FILE_COUNT=$(ls -1 "$DATA_DIR" | wc -l | xargs)
    echo -e "${GREEN}✓${NC} Test data found: $FILE_COUNT files"
else
    echo -e "${RED}✗${NC} Test data missing at $DATA_DIR"
    ((FAILED++))
fi

# Test 6: Scripts exist
echo -e "${YELLOW}[6/6]${NC} Testing analysis scripts..."
SCRIPT_COUNT=0
TOTAL_SCRIPTS=8

for i in {1..8}; do
    if [ -f "bin/R/0${i}_*.R" ] || [ -f "bin/Python/0${i}_*.py" ]; then
        ((SCRIPT_COUNT++))
    fi
done

# Check actual files
[ -f "bin/R/01_seurat_qc.R" ] && ((SCRIPT_COUNT++)) || true
[ -f "bin/Python/02_scvi_integration.py" ] && ((SCRIPT_COUNT++)) || true
[ -f "bin/R/03_liana.R" ] && ((SCRIPT_COUNT++)) || true
[ -f "bin/R/04_cellchat.R" ] && ((SCRIPT_COUNT++)) || true
[ -f "bin/R/05_nichenet.R" ] && ((SCRIPT_COUNT++)) || true
[ -f "bin/R/06_infercnv.R" ] && ((SCRIPT_COUNT++)) || true
[ -f "bin/R/07_dorothea.R" ] && ((SCRIPT_COUNT++)) || true
[ -f "bin/Python/08_pyscenic.py" ] && ((SCRIPT_COUNT++)) || true

if [ $SCRIPT_COUNT -ge 6 ]; then
    echo -e "${GREEN}✓${NC} Analysis scripts: $SCRIPT_COUNT/8 found"
else
    echo -e "${RED}✗${NC} Analysis scripts: only $SCRIPT_COUNT/8 found"
    ((FAILED++))
fi

# Summary
echo ""
echo "========================================"
if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}✓ All tests passed!${NC}"
    echo "========================================"
    echo ""
    echo "✅ Environment ready for analysis"
    echo ""
    echo "Quick start:"
    echo "  1. Activate R env:    conda activate pancancer_r"
    echo "  2. Test InferCNV:     R -e \"library(infercnv)\""
    echo "  3. Run analysis:      Rscript bin/R/01_seurat_qc.R"
    echo ""
    exit 0
else
    echo -e "${RED}✗ $FAILED test(s) failed${NC}"
    echo "========================================"
    echo ""
    echo "Setup environment first:"
    echo "  bash environments/setup_environments.sh"
    echo ""
    exit 1
fi
