# Paper source

`paper.tex` (IEEE conference template, `IEEEtran`) builds `docs/paper.pdf`. It is a design and implementation paper: it reports the game's design, architecture and technical verification, and specifies a player evaluation protocol. It contains no player results.

## Rebuild

```bash
bash docs/paper/build.sh
```

You need MiKTeX or TeX Live with IEEEtran. The script runs `pdflatex`, then `bibtex`, then `pdflatex` twice more, and copies the PDF to `docs/paper.pdf`.

## Files

| File | Purpose |
|---|---|
| `paper.tex` | The paper |
| `refs.bib` | 20 references (IEEE style via `IEEEtran.bst`) |
| `build.sh` | One-command build |
