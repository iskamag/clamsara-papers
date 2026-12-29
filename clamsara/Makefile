PDFLATEX ?= pdflatex
SBCL ?= sbcl
TARGET = clamsara-rewrite

.PHONY: all check replay
all: $(TARGET).pdf

check: all

replay:
	CL_SOURCE_REGISTRY='$(abspath ..)/:' $(SBCL) --noinform --no-sysinit --no-userinit --non-interactive --eval '(require :asdf)' --eval '(asdf:test-system :clamsara)'

$(TARGET).pdf: $(TARGET).tex chapters/raw-memory.tex chapters/concurrency-fastpath.tex ../engine/cheney.lisp
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex
	$(PDFLATEX) -interaction=nonstopmode -halt-on-error $(TARGET).tex
