PDFLATEX ?= pdflatex
BIBTEX ?= bibtex
TARGET = clamsara-v13

.PHONY: all check clean
all: $(TARGET).pdf

check:
	python3 check-paper.py

$(TARGET).pdf: $(TARGET).tex clamsara.bib $(wildcard chapters/*.tex)
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex
	$(BIBTEX) $(TARGET)
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex

clean:
	rm -f $(TARGET).aux $(TARGET).bbl $(TARGET).blg $(TARGET).log \
	      $(TARGET).out $(TARGET).toc $(TARGET).pdf
