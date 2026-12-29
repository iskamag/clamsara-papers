#!/usr/bin/env python3
"""Check document references and read/evaluate interface declarations with SBCL.

Usage examples are read, not executed. This does not test protocol behavior.
"""
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parent
main = (root / "clamsara-v14.tex").read_text()
chapters = [root / (name + ".tex") for name in re.findall(r"\\input\{([^}]+)\}", main)]
texts = [p.read_text() for p in chapters]
body = "\n".join(texts)
labels = re.findall(r"\\label\{([^}]+)\}", body)
assert len(labels) == len(set(labels)), "Duplicate label"
references = set(re.findall(r"\\(?:ref|cref|Cref|pageref)\{([^}]+)\}", body))
assert not references - set(labels), references - set(labels)
bibkeys = set(re.findall(r"@\w+\s*\{\s*([^,]+)", (root / "clamsara.bib").read_text()))
citations = {k.strip() for group in re.findall(r"\\cite\{([^}]+)\}", body) for k in group.split(",")}
assert not citations - bibkeys, citations - bibkeys
assert not re.search(r"\\(?:url|href)\{", body), "Move source URLs into bibliography entries"

blocks = []
for path, text in zip(chapters, texts):
    for number, match in enumerate(re.finditer(r"\\begin\{lstlisting\}(?:\[[^\n]*?\])?\s*\n(.*?)\\end\{lstlisting\}", text, re.S), 1):
        blocks.append((path.name, number, match.group(1)))

driver = r'''
(defpackage #:v14-listing-check (:use #:common-lisp))
(in-package #:v14-listing-check)
(let ((*read-eval* nil) (count 0) (declarations 0))
  (dolist (path (cdr sb-ext:*posix-argv*))
    (with-open-file (stream path)
      (loop for form = (read stream nil :eof)
            until (eq form :eof)
            do (unless (and (consp form) (symbolp (first form)))
                 (error "Non-form in ~A: ~S" path form))
               (incf count)
               (when (member (first form) '(defclass defgeneric defmethod defun))
                 (eval form)
                 (incf declarations)))))
  (format t "PASS: ~D Lisp forms read; ~D declarations accepted.~%" count declarations))
'''
with tempfile.TemporaryDirectory(prefix="clamsara-paper-check-") as tmp:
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
