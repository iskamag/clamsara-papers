all: clamsara-v4.pdf

clamsara-v4.pdf: clamsara-v4.tex chapters/*.tex clamsara.bib
	pdflatex clamsara-v4
	bibtex clamsara-v4
	pdflatex clamsara-v4
	pdflatex clamsara-v4

clean:
	rm -f *.aux *.bbl *.blg *.log *.out *.toc
