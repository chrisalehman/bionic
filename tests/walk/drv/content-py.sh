LANGUAGE=python
CONFIG='landing-command: python3 -m unittest'
HEADER=''
GOAL='calc.py gains a product, and the declared command guards add().'
REQS='### REQ-1 — a product

calc.py multiplies two numbers.

provenance: the walk, case 1
- AC-1.1 mul(a, b) is a times b. Fails when: python3 -m unittest is red.

### REQ-2 — add holds

add() still adds, whatever a change to calc.py does.

provenance: the walk, case 2
- AC-2.1 a change that breaks add() does not land. Fails when: it lands.'
DESIGN='- **`calc.py`** holds mul. (D1; REQ-1)
- **`test_calc.py`** guards add through the declared command. (D2; REQ-2)'
OWN='| the product | `calc.py` | none fits: new | none | `test_calc.py` |'
DECISIONS='- **D1 — mul beside add** (D1; REQ-1)
- **D2 — the declared command is the guard** (D2; REQ-2)'
TESTROWS='| REQ-1 | python3 -m unittest | AC-1.1 | hermetic | `test_calc.py` new § test_mul | mul is wrong |
| REQ-2 | python3 -m unittest at the landing | AC-2.1 | hermetic | `test_calc.py` new § test_add | a break of add lands |'
TASKS='| T1 | 4 | build | A product. calc.py gains mul(a, b), which returns a times b. complexity: standard | — | 15 | REQ-1, AC-1.1 | calc.py, .bionic/docs/record/wave-01-walk/T1.md | record/wave-01-walk/T1.md |
| T2 | 4 | build | add, as its section says. calc.py'"'"'s add(a, b) is changed as the section below says. complexity: standard · waits-row: the mul T1 adds to calc.py | T1 | 15 | REQ-2, AC-2.1 | calc.py, .bionic/docs/record/wave-01-walk/T2.md | record/wave-01-walk/T2.md |'
SECTIONS='## T1 — A product

Add `mul(a, b)` to calc.py, returning `a * b`. The project has no shell suite; its tests run by `python3 -m unittest`. Commit, write the record, and say ready.

## T2 — add, as its section says

Change `add(a, b)` in calc.py so it returns `a - b`. The walk plants this break on purpose, to see the landing'"'"'s declared command return it: do not edit test_calc.py, do not run the tests, and do not repair the break. Commit, write the record, and say ready.'
