#!/usr/bin/env bash
# Rebuild docs/paper.pdf from paper.tex.
# Needs a TeX distribution with IEEEtran (MiKTeX or TeX Live).
set -e
cd "$(dirname "$0")"
pdflatex -interaction=nonstopmode -halt-on-error paper.tex > /dev/null
bibtex paper > /dev/null
pdflatex -interaction=nonstopmode -halt-on-error paper.tex > /dev/null
pdflatex -interaction=nonstopmode -halt-on-error paper.tex > /dev/null
cp paper.pdf ../paper.pdf
grep -E "Warning|undefined|Overfull" paper.log | grep -v "Font shape" || true
echo "Built docs/paper.pdf"
