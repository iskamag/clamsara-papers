all: wonderworld.pdf

wonderworld.pdf: wonderworld.tex chapters/*.tex wonderworld.bib
	pdflatex -interaction=nonstopmode -halt-on-error wonderworld.tex
	bibtex wonderworld
	pdflatex -interaction=nonstopmode -halt-on-error wonderworld.tex
	pdflatex -interaction=nonstopmode -halt-on-error wonderworld.tex

clean:
	rm -f *.aux *.bbl *.blg *.log *.out *.toc *.pdf

.PHONY: all clean
