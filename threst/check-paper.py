#!/usr/bin/env python3
"""Static paper check; Lisp listings are READ only, never executed."""
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parent
main = (root / "threst.tex").read_text()
bib = (root / "threst.bib").read_text()
all_labels = re.findall(r"\\label\{([^}]+)\}", main)
labels = set(all_labels)
assert len(labels) == len(all_labels), "duplicate labels"
refs = {k for group in re.findall(r"\\(?:ref|cref|Cref|pageref)\{([^}]+)\}", main)
        for k in group.split(",")}
missing = refs - labels
assert not missing, f"missing labels: {sorted(missing)}"
bibkeys = set(re.findall(r"@\w+\s*\{\s*([^,]+)", bib))
cites = {k.strip() for group in re.findall(r"\\cite\{([^}]+)\}", main)
         for k in group.split(",")}
missing = cites - bibkeys
assert not missing, f"missing bibliography keys: {sorted(missing)}"
assert not re.search(r"\\(?:url|href)\{", main), "source URL must be in bibliography"

blocks = re.findall(r"\\begin\{lstlisting\}(?:\[[^\n]*?\])?\s*\n(.*?)\\end\{lstlisting\}", main, re.S)
driver = r"""
(let ((*read-eval* nil) (forms 0))
  (dolist (path (cdr sb-ext:*posix-argv*))
    (with-open-file (stream path)
      (loop for form = (read stream nil :eof)
            until (eq form :eof)
            do (incf forms))))
  (format t "PASS: READ ~D listing forms; no evaluation performed.~%" forms))
"""
with tempfile.TemporaryDirectory(prefix="threst-paper-check-") as tmp:
    temp = Path(tmp)
    script = temp / "check.lisp"
    script.write_text(driver)
    paths = []
    for i, block in enumerate(blocks):
        # Listings are exact source-shaped signatures/examples.  Return
        # contracts are semicolon comments, so SBCL can READ the text as-is;
        # this checker never evaluates a form.
        path = temp / f"listing-{i}.lisp"
        path.write_text(block)
        paths.append(str(path))
    if paths:
        subprocess.run(["sbcl", "--noinform", "--no-sysinit", "--no-userinit",
                        "--disable-debugger", "--script",
                        str(script), *paths], check=True)
print(f"PASS: labels, {len(cites)} citations, {len(blocks)} exact Lisp listings (READ only)")
