PDFLATEX ?= pdflatex
BIBTEX ?= bibtex
TARGET = threst

.PHONY: all pdf check clean
all: pdf
pdf: $(TARGET).pdf

check:
	python3 check-paper.py

$(TARGET).pdf: $(TARGET).tex $(TARGET).bib
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex
	$(BIBTEX) $(TARGET)
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex

clean:
	rm -f $(TARGET).aux $(TARGET).bbl $(TARGET).blg $(TARGET).log \
	      $(TARGET).out $(TARGET).toc $(TARGET).pdf
