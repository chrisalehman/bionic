"""A small project tested by python3 -m unittest and by no shell suite."""


def add(a, b):
    return a + b


def total(values):
    t = 0
    for v in values:
        t = add(t, v)
    return t
