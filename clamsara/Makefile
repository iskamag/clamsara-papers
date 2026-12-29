NAME    = clamsara
CHAPTERS = introduction philosophy packages compilable-framework memory vm \
           spaces plans collectors barriers mutator concurrent weak \
           virtual-memory snapshots bootstrap mezzano testing related glossary

TEXFILES = $(NAME).tex $(NAME).bib $(addprefix chapters/,$(addsuffix .tex,$(CHAPTERS)))

PDFLATEX  = pdflatex
BIBTEX    = bibtex
LATEXMK   = latexmk

PDFLATEX_FLAGS = -interaction=nonstopmode -halt-on-error

.PHONY: all pdf clean distclean watch view

all: pdf

pdf: $(NAME).pdf

$(NAME).pdf: $(TEXFILES)
	$(PDFLATEX) $(PDFLATEX_FLAGS) $(NAME)
	$(BIBTEX) $(NAME)
	$(PDFLATEX) $(PDFLATEX_FLAGS) $(NAME)
	$(PDFLATEX) $(PDFLATEX_FLAGS) $(NAME)
	@echo "=== Build complete: $(NAME).pdf ==="

watch:
	$(LATEXMK) -pvc -pdf -interaction=nonstopmode $(NAME)

view: $(NAME).pdf
	xdg-open $(NAME).pdf 2>/dev/null || open $(NAME).pdf 2>/dev/null || true

clean:
	rm -f $(NAME).aux $(NAME).log $(NAME).bbl $(NAME).blg $(NAME).toc \
	      $(NAME).out $(NAME).lof $(NAME).lot $(NAME).pdf \
	      chapters/*.aux

distclean: clean
	rm -f $(NAME).pdf
