NAME = clamsara-v3.1

.PHONY: all clean view

all: $(NAME).pdf

$(NAME).pdf: $(NAME).tex chapters/*.tex clamsara.bib
	pdflatex $(NAME)
	-bibtex $(NAME)
	pdflatex $(NAME)
	pdflatex $(NAME)

clean:
	rm -f $(NAME).pdf $(NAME).aux $(NAME).log $(NAME).bbl $(NAME).blg $(NAME).toc $(NAME).out

view: $(NAME).pdf
	xdg-open $(NAME).pdf
