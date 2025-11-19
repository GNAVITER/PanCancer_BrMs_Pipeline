SHELL := /bin/bash

# Project configuration
SRC := manuscript.md
OUTDIR := 99_build
TEMPLATE := template.tex
CSL := style.csl
BIB := references.bib
FIGDIR := 03_figures
TABLEDIR := 04_tables
REFERENCE_DOC :=

# Journal selection: EHP, JESEE, or BIORXIV
JOURNAL ?= BIORXIV

# CSL sources
CSL_URL_EHP := https://raw.githubusercontent.com/citation-style-language/styles/master/environmental-health-perspectives.csl
CSL_URL_JESEE := https://raw.githubusercontent.com/citation-style-language/styles/master/journal-of-exposure-science-and-environmental-epidemiology.csl
CSL_URL_BIORXIV := https://raw.githubusercontent.com/citation-style-language/styles/master/nature.csl

PDF_ENGINE := tectonic
ifeq ($(JOURNAL),BIORXIV)
  CSL_URL := $(CSL_URL_BIORXIV)
  TEMPLATE := template_biorxiv.tex
  REFERENCE_DOC := reference_biorxiv.docx
  PDF_ENGINE := xelatex
else ifeq ($(JOURNAL),EHP)
  CSL_URL := $(CSL_URL_EHP)
else ifeq ($(JOURNAL),JESEE)
  CSL_URL := $(CSL_URL_JESEE)
  TEMPLATE := template.tex
  TEXINPUTS_DIR :=
  PDF_ENGINE := /Library/TeX/texbin/lualatex
else
  $(error JOURNAL must be BIORXIV, EHP or JESEE)
endif

# Detect optional cross-reference filter
CROSSREF := $(shell command -v pandoc-crossref 2>/dev/null)
ifeq ($(CROSSREF),)
  CROSSFILTER :=
else
  CROSSFILTER := --filter pandoc-crossref
endif

# Disable pandoc-crossref to avoid duplicate figure labels and numbering clashes
CROSSFILTER :=

MD_EXTENSIONS := +table_captions+implicit_figures+link_attributes
# Ensure crossref runs before citeproc to handle @fig/@tbl refs without warnings
PANDOC_COMMON := --standalone $(CROSSFILTER) --citeproc --bibliography=$(BIB) --csl=$(CSL)

.PHONY: all pdf docx html overleaf csl update-csl clean help watch

all: pdf

help:
	@echo "Usage: make [pdf|docx|html|overleaf] JOURNAL=EHP|JESEE"

$(OUTDIR):
	mkdir -p $(OUTDIR)

# Download CSL if missing or empty
csl:
	@if [ ! -s "$(CSL)" ]; then \
	  echo "Downloading CSL for $(JOURNAL): $(CSL_URL)"; \
	  curl -L -o "$(CSL)" "$(CSL_URL)"; \
	else \
	  echo "CSL present: $(CSL)"; \
	fi

update-csl:
	@echo "Updating CSL for $(JOURNAL): $(CSL_URL)" && curl -L -o "$(CSL)" "$(CSL_URL)"

pdf: csl $(OUTDIR)
	# Copy figures for consistent relative paths in preview
	@if [ -d "$(FIGDIR)" ]; then cp -R $(FIGDIR) $(OUTDIR)/ 2>/dev/null || true; fi
	# Generate LaTeX first
	@echo "Generating LaTeX..."
	TEXINPUTS=$(TEXINPUTS_DIR) pandoc $(SRC) -f markdown$(MD_EXTENSIONS) --template=$(TEMPLATE) $(PANDOC_COMMON) -t latex -o $(OUTDIR)/manuscript.tex
	# Fix empty brackets: remove [\citeproctext] from \bibitem commands and add labels for hyperref
	@echo "Fixing empty brackets in bibliography..."
	@if [ "$$(uname)" = "Darwin" ]; then \
		sed -i '' 's/\\bibitem\[\\citeproctext\]{\([^}]*\)}/\\bibitem{\1}\\label{cite.\1}/g' $(OUTDIR)/manuscript.tex; \
		sed -i '' '/\\bibitem{[^}]*}\\label{cite\./!s/\\bibitem{\([^}]*\)}/\\bibitem{\1}\\label{cite.\1}/g' $(OUTDIR)/manuscript.tex; \
	else \
		sed -i 's/\\bibitem\[\\citeproctext\]{\([^}]*\)}/\\bibitem{\1}\\label{cite.\1}/g' $(OUTDIR)/manuscript.tex; \
		sed -i '/\\bibitem{[^}]*}\\label{cite\./!s/\\bibitem{\([^}]*\)}/\\bibitem{\1}\\label{cite.\1}/g' $(OUTDIR)/manuscript.tex; \
	fi
	# Optimize table column widths: adjust 表 1 column widths for better readability
	@echo "Optimizing table column widths..."
	@python3 optimize_table.py $(OUTDIR)/manuscript.tex || true
	# Compile PDF from LaTeX (run twice for proper cross-references)
	@echo "Compiling PDF..."
	@cd $(OUTDIR) && TEXINPUTS=../$(TEXINPUTS_DIR) $(PDF_ENGINE) -interaction=nonstopmode manuscript.tex > /dev/null 2>&1; \
	$(PDF_ENGINE) -interaction=nonstopmode manuscript.tex > /dev/null 2>&1; \
	if [ -f "manuscript.pdf" ]; then \
		echo "PDF generated successfully"; \
	else \
		echo "Error: PDF compilation failed. Check manuscript.log"; \
		exit 1; \
	fi

docx: csl $(OUTDIR)
	@if [ -n "$(REFERENCE_DOC)" ]; then \
	  REF_OPT="--reference-doc=$(REFERENCE_DOC)"; \
	else \
	  REF_OPT=""; \
	fi ; \
	pandoc $(SRC) -f markdown$(MD_EXTENSIONS) -t docx $$REF_OPT $(PANDOC_COMMON) -o $(OUTDIR)/manuscript.docx

html: csl $(OUTDIR)
	pandoc $(SRC) -f markdown$(MD_EXTENSIONS) -t html5 $(PANDOC_COMMON) -c https://cdn.jsdelivr.net/npm/water.css@2/out/water.css -o $(OUTDIR)/manuscript.html

# Export a self-contained LaTeX manuscript and zip with assets for Overleaf upload
overleaf: csl $(OUTDIR)
	TEXINPUTS=$(TEXINPUTS_DIR) pandoc $(SRC) -f markdown$(MD_EXTENSIONS) -t latex --template=$(TEMPLATE) $(PANDOC_COMMON) -o $(OUTDIR)/manuscript.tex
	zip -j $(OUTDIR)/overleaf.zip $(OUTDIR)/manuscript.tex $(TEMPLATE) $(BIB)
	zip -r $(OUTDIR)/overleaf.zip $(FIGDIR) $(TABLEDIR)

watch:
	@echo "Watching manuscript and assets; rebuild PDF on change (requires entr)"
	FILES=$$(printf "%s\n%s\n%s\n" "$(SRC)" "$(TEMPLATE)" "$(BIB)"; ls $(FIGDIR)/* 2>/dev/null || true) ; \
	if command -v watchexec >/dev/null 2>&1; then \
	  echo "Using watchexec" ; \
	  watchexec -w $(SRC) -w $(TEMPLATE) -w $(BIB) -w $(FIGDIR) -e md,tex,bib,png,svg -- make JOURNAL=$(JOURNAL) pdf ; \
	elif command -v fswatch >/dev/null 2>&1; then \
	  echo "Using fswatch" ; \
	  fswatch -o $$FILES | xargs -n1 -I{} make JOURNAL=$(JOURNAL) pdf ; \
	else \
	  echo "Using entr" ; \
	  printf "%s\n" $$FILES | sed '/^$/d' | entr -nrs 'make JOURNAL=$(JOURNAL) pdf' ; \
	fi

clean:
	rm -rf $(OUTDIR)/*
