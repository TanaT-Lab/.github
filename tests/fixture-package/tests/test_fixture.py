from tanat_ci_fixture import add, greet


def test_add():
    assert add(2, 3) == 5


def test_add_negative():
    assert add(-1, 1) == 0


def test_greet():
    assert greet("TanaT") == "Hello, TanaT!"
