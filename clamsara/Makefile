all: clamsara-v7.pdf

clamsara-v7.pdf: clamsara-v7.tex chapters/*.tex clamsara.bib
	pdflatex -interaction=nonstopmode clamsara-v7.tex
	bibtex clamsara-v7
	pdflatex -interaction=nonstopmode clamsara-v7.tex
	pdflatex -interaction=nonstopmode clamsara-v7.tex

clean:
	rm -f *.aux *.bbl *.blg *.log *.out *.toc *.pdf
