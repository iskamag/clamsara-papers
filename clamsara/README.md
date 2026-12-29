The current engine contract is `clamsara-rewrite.tex`. It describes the
`rewrite/sane-engine` branch's normal `clamsara` system and lists the remaining
framework and native integration requirements.

Build the paper with `make check`. Run the engine suite with `make replay`
after registering its Closer-MOP dependency with ASDF.

The probe directories contain earlier implementation experiments. The engine
loaded by ASDF is in `../engine/`; its hosted physical formats are in
`../examples/word-memory.lisp`.
