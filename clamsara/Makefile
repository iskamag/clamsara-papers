all: clamsara-v10.pdf

clamsara-v10.pdf: clamsara-v10.tex chapters/*.tex clamsara.bib
	pdflatex -interaction=nonstopmode clamsara-v10.tex
	bibtex clamsara-v10
	pdflatex -interaction=nonstopmode clamsara-v10.tex
	pdflatex -interaction=nonstopmode clamsara-v10.tex

# Opt-in working document. The experiments chapter is non-normative and remains
# excluded from the default specification above.
experiments: clamsara-experiments.pdf

clamsara-experiments.pdf: clamsara-v10.tex chapters/*.tex clamsara.bib
	pdflatex -interaction=nonstopmode -jobname=clamsara-experiments '\def\includeexperiments{1}\input{clamsara-v10.tex}'
	bibtex clamsara-experiments
	pdflatex -interaction=nonstopmode -jobname=clamsara-experiments '\def\includeexperiments{1}\input{clamsara-v10.tex}'
	pdflatex -interaction=nonstopmode -jobname=clamsara-experiments '\def\includeexperiments{1}\input{clamsara-v10.tex}'

clean:
	rm -f *.aux *.bbl *.blg *.log *.out *.toc *.pdf
