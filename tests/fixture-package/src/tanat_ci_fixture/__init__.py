"""A tiny fixture package for the TanaT-Lab shared CI."""

__version__ = "0.1.0"


def add(a: int, b: int) -> int:
    """Return the sum of two integers.

    Parameters
    ----------
    a : int
        First operand.
    b : int
        Second operand.

    Returns
    -------
    int
        The sum ``a + b``.
    """
    return a + b


def greet(name: str) -> str:
    """Return a greeting for ``name``.

    Parameters
    ----------
    name : str
        Who to greet.

    Returns
    -------
    str
        The message ``"Hello, <name>!"``.
    """
    return f"Hello, {name}!"
