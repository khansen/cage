PYTHON ?= python3

.PHONY: test assemble

test: assemble
	$(PYTHON) -m unittest discover -s tests -v

assemble:
	$(PYTHON) tests/assemble.py
