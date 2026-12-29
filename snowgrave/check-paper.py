#!/usr/bin/env python3
"""Check document references and read Snowgrave's Lisp listings with SBCL.

Listings are read, not executed. Syntax errors must fail the check. After
reading, declaration forms (defclass, defgeneric, defmethod, defun, and a
few others) are evaluated in an isolated package against minimal stub
packages and stub classes. Calls are never evaluated, and no listing is
tested for behavior; this checks source shape only.
"""
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parent
main = (root / "snowgrave.tex").read_text()
chapters = [root / (name + ".tex") for name in re.findall(r"\\input\{([^}]+)\}", main)]
texts = [p.read_text() for p in chapters]
body = "\n".join(texts)
labels = re.findall(r"\\label\{([^}]+)\}", body)
assert len(labels) == len(set(labels)), "Duplicate label"
references = set(re.findall(r"\\(?:ref|cref|Cref|pageref)\{([^}]+)\}", body))
assert not references - set(labels), references - set(labels)
bibkeys = set(re.findall(r"@\w+\s*\{\s*([^,]+)", (root / "snowgrave.bib").read_text()))
citations = {k.strip() for group in re.findall(r"\\cite\{([^}]+)\}", body) for k in group.split(",")}
assert not citations - bibkeys, citations - bibkeys
assert not re.search(r"\\(?:url|href)\{", body), "Move source URLs into bibliography entries"

blocks = []
for path, text in zip(chapters, texts):
    for number, match in enumerate(re.finditer(r"\\begin\{lstlisting\}(?:\[[^\n]*?\])?\s*\n(.*?)\\end\{lstlisting\}", text, re.S), 1):
        blocks.append((path.name, number, match.group(1)))

driver = r"""
;; Minimal stubs: only the packages and symbols the listings name.
;; Nothing here implements Snowgrave semantics.
;; Packages the listings name with qualified symbols must exist to be
;; read. They are empty stubs; no Snowgrave semantics exist here.
(defpackage #:snowgrave
  (:use)
  (:export #:defclass #:defgeneric #:defmethod #:close-source-unit))
(defpackage #:example.policy (:use) (:export #:run-policy #:policy))
(defpackage #:clamsara (:use) (:export #:collector #:prepare-scan))
(defpackage #:wonderworld (:use) (:export #:pager #:lease-pages))
(defpackage #:closer-mop
  (:use)
  (:export #:compute-effective-method
           #:generic-function-method-combination
           #:compute-applicable-methods-using-classes
           #:compute-effective-method-function))
(defpackage #:sg-listing-check (:use #:common-lisp))
(in-package #:sg-listing-check)
;; Stub classes so the composition listing's defmethod can name them.
(defclass clamsara::collector () ())
(defclass wonderworld::pager () ())
(let ((*read-eval* nil) (count 0) (declarations 0) (skipped 0))
  (dolist (path (cdr sb-ext:*posix-argv*))
    (with-open-file (stream path)
      (loop for form = (read stream nil :eof)
            until (eq form :eof)
            do (unless (and (consp form) (symbolp (first form)))
                 (error "Non-form in ~A: ~S" path form))
               (incf count)
               (if (member (first form)
                           (quote (defclass defgeneric defmethod defun defvar
                                    defparameter defconstant defstruct
                                    define-method-combination)))
                   (progn (eval form) (incf declarations))
                   (incf skipped)))))
  (format t "PASS: ~D Lisp forms read; ~D declarations evaluated; ~D non-declaration forms read only.~%"
          count declarations skipped))
"""
with tempfile.TemporaryDirectory(prefix="snowgrave-paper-check-") as tmp:
    temp = Path(tmp)
    script = temp / "check.lisp"
    script.write_text(driver)
    inputs = []
    for chapter, number, block in blocks:
        path = temp / f"{chapter}-{number}.lisp"
        path.write_text(block)
        inputs.append(str(path))
    subprocess.run(["sbcl", "--noinform", "--disable-debugger", "--script", str(script), *inputs], check=True)
print(f"PASS: {len(chapters)} chapters, {len(blocks)} listings, labels and citations; no inline source URLs.")
