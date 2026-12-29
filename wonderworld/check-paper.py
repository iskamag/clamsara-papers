#!/usr/bin/env python3
"""Check labels, citations, and Common Lisp listings for paper-wonderworld.

The Lisp check reads every ``lstlisting`` block that is not marked with a
non-CommonLisp language, requires every top-level form to be a form, and
evaluates declarations (defstruct, defgeneric, defmethod, defun, defclass,
defmacro, deftype).  It does not execute algorithm steps and it does not test
runtime behavior.
"""
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parent
main = (root / "wonderworld.tex").read_text()
chapters = [root / (name + ".tex") for name in re.findall(r"\\input\{([^}]+)\}", main)]
texts = [p.read_text() for p in chapters]
body = "\n".join(texts)

labels = re.findall(r"\\label\{([^}]+)\}", body)
assert len(labels) == len(set(labels)), "Duplicate label: " + str(
    sorted({x for x in labels if labels.count(x) > 1}))
references = {r.strip() for group in re.findall(r"\\(?:ref|cref|Cref|pageref)\\{([^}]+)\\}", body)
              for r in group.split(",")}
missing = references - set(labels)
assert not missing, "Undefined references: " + str(sorted(missing))

bibkeys = set(re.findall(r"@\w+\s*\{\s*([^,]+)", (root / "wonderworld.bib").read_text()))
citations = {k.strip() for group in re.findall(r"\\cite\{([^}]+)\}", body)
             for k in group.split(",")}
missing_bib = citations - bibkeys
assert not missing_bib, "Undefined citations: " + str(sorted(missing_bib))

assert not re.search(r"\\(?:url|href)\{", body), (
    "Move source URLs into bibliography entries")

blocks = []
for path, text in zip(chapters, texts):
    pattern = re.compile(
        r"\\begin\{lstlisting\}(?:\[([^\]]*?)\])?\s*\n(.*?)\\end\{lstlisting\}",
        re.S)
    for number, match in enumerate(pattern.finditer(text), 1):
        options = match.group(1) or ""
        blocks.append((path.name, number, options, match.group(2)))

lisp_blocks = []
for chapter, number, options, block in blocks:
    if re.search(r"language\s*=", options) and "CommonLisp" not in options:
        continue
    if "not-lisp" in block:
        continue
    lisp_blocks.append((chapter, number, block))

driver = r"""
(defpackage #:ww-listing-check (:use #:common-lisp))
(in-package #:ww-listing-check)

;; Stub superclasses used by the explanatory composition listing.
(defclass direct-image-namespace () ())
(defclass bounded-residence-policy () ())
(defclass page-fault-observation () ())
(defclass checkpoint-only-history () ())
(defclass checksummed-segment-policy () ())

(let ((*read-eval* nil) (count 0) (declarations 0))
  (dolist (path (cdr sb-ext:*posix-argv*))
    (with-open-file (stream path)
      (loop for form = (read stream nil :eof)
            until (eq form :eof)
            do (unless (and (consp form) (symbolp (first form)))
                 (error "Non-form in ~A: ~S" path form))
               (incf count)
               (when (member (first form)
                             '(defclass defgeneric defmethod defun defstruct
                               defmacro deftype defconstant))
                 (eval form)
                 (incf declarations)))))
  (format t "PASS: ~D Lisp forms read; ~D declarations accepted.~%"
          count declarations))
"""
with tempfile.TemporaryDirectory(prefix="wonderworld-paper-check-") as tmp:
    temp = Path(tmp)
    script = temp / "check.lisp"
    script.write_text(driver)
    inputs = []
    for chapter, number, block in lisp_blocks:
        path = temp / f"{chapter}-{number}.lisp"
        path.write_text(block)
        inputs.append(str(path))
    subprocess.run(["sbcl", "--noinform", "--disable-debugger",
                    "--script", str(script), *inputs], check=True)

print(f"PASS: {len(chapters)} chapters, {len(blocks)} listings "
      f"({len(lisp_blocks)} Lisp), labels and citations; no inline source URLs.")
