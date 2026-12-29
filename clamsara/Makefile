all: clamsara-v6.pdf

clamsara-v6.pdf: clamsara-v6.tex chapters/*.tex clamsara.bib
	pdflatex -interaction=nonstopmode clamsara-v6.tex
	bibtex clamsara-v6
	pdflatex -interaction=nonstopmode clamsara-v6.tex
	pdflatex -interaction=nonstopmode clamsara-v6.tex

clean:
	rm -f *.aux *.bbl *.blg *.log *.out *.toc *.pdf
