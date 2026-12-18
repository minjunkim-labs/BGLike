SHELL := /bin/bash

.PHONY: check repository-check godot-install godot-check translation-template
check: repository-check godot-check

repository-check:
	python3 scripts/check_whitespace.py
	python3 -m unittest discover -s scripts -p 'test_*.py'

godot-install:
	bash scripts/install_godot.sh

godot-check:
	bash scripts/check_godot.sh

translation-template:
	python3 -I scripts/generate_pot.py
