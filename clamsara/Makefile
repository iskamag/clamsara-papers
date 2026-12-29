PDFLATEX ?= pdflatex
BIBTEX ?= bibtex
TARGET = clamsara-v12

.PHONY: all clean

all: $(TARGET).pdf

$(TARGET).pdf: $(TARGET).tex clamsara.bib chapters/*.tex
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex
	$(BIBTEX) $(TARGET)
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex

clean:
	rm -f $(TARGET).aux $(TARGET).bbl $(TARGET).blg $(TARGET).log \
	      $(TARGET).out $(TARGET).toc $(TARGET).pdf
