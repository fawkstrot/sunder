"""Replay Sunder's Markdown iteration records without changing the log or Git."""
import argparse
from decimal import Decimal
from itertools import groupby
from pathlib import Path
import re
import sys


DEFAULT_LOG = Path(__file__).resolve().parents[4] / "HILLCLIMB_LOG.md"
COLUMNS = ["Iter", "Score / target", "Checks", "Review", "Decision", "Evidence"]
METRIC = re.compile(r"(-|-?\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)")
CHECKS = {"PASS", "FAIL"}
REVIEWS = {"-", "PASS", "REJECT"}
DECISIONS = {"BASELINE", "KEPT", "REVERTED", "PENDING"}


def require(condition, line, message):
    if not condition:
        raise ValueError(f"line {line}: {message}")


def separator(fields):
    return all(re.fullmatch(r":?-{3,}:?", cell) for cell in fields)


def record_lines(text):
    """Only unindented records outside examples can affect the score."""
    end = None
    for n, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        require(not line.startswith(("<<<<<<<", "=======", ">>>>>>>")), n, "unresolved merge conflict")
        if end is None and (opening := re.match(r" {0,3}(`{3,}(?=[^`]*$)|~{3,})", raw)):
            # A matching fence may be longer. A language label or four
            # leading spaces makes a would-be closer part of the example.
            marker = opening.group(1)
            end = re.compile(r"^ {0,3}" + marker + marker[0] + r"*[ \t]*$")
            hidden = True
        else:
            if end is None and (tag := re.search(r"<!--|<(pre|script|style|textarea)\b", raw, re.I)):
                end = re.compile(r"</" + tag.group(1) + r"\s*>" if tag.group(1) else "-->", re.I)
            hidden = end is not None or raw[:1].isspace()
            if end is not None and (closing := end.search(raw)):
                require(not raw[closing.end():].strip(), n, "put text after a block on its own line")
                end = None
        yield n, line, hidden
    if end is not None:
        raise ValueError(f"line {n}: unclosed example or comment")


def read_table(lines):
    """Classify the whole table before interpreting any measurements."""
    block = []
    for n, line, hidden in lines:
        cells = [cell.strip() for cell in line.removeprefix("|").removesuffix("|").split("|")]
        visible = not hidden and line.startswith("|") and line.endswith("|")
        block.append((n, cells, visible))

    header = block[0][1]
    if header == COLUMNS:
        for n, cells, visible in block:
            require(visible and len(cells) == len(COLUMNS), n, "expected six visible columns")
        return [(n, cells) for n, cells, _ in block[1:]]

    # Benchmarks may share individual fields with the log. Reserve only
    # the full decision format in a table that has its own header and rule.
    benchmark = len(block) > 1 and len(header) == len(block[1][1]) and separator(block[1][1])
    for n, cells, _ in block:
        require(cells != COLUMNS, n, "iteration header must start a separate table")
        if not cells[0].isdigit():
            continue
        gate = len(cells) >= 3 and cells[2] in CHECKS
        outcome = len(cells) >= 5 and cells[4] in DECISIONS
        if benchmark:
            reserved = (len(cells) == len(COLUMNS) and METRIC.fullmatch(cells[1])
                        and gate and cells[3] in REVIEWS and outcome)
            require(not reserved, n, "iteration appended to an evidence table")
        else:
            require(not (gate or outcome), n, "detached iteration")
    return None


def runs(text):
    """Each level-two heading owns one visible, contiguous decision table."""
    seen = set()
    title, start, rows = "", 1, None
    for is_table, lines in groupby(record_lines(text), key=lambda row: "|" in row[1] and not row[1].startswith("## ")):
        if is_table:
            table = read_table(lines)
            if table is not None:
                require(title and rows is None, start, "expected one iteration table per run")
                rows = table
            continue
        for n, line, hidden in lines:
            if hidden or not line.startswith("## "):
                continue
            if title:
                yield title, start, rows
            title, start, rows = line[3:].strip(), n, None
            key = " ".join(title.casefold().split())
            require(key not in seen, n, "duplicate run heading")
            seen.add(key)
    require(title, 1, "expected a run heading beginning with ##")
    yield title, start, rows


def audit_run(title, start, rows):
    require(rows and len(rows) >= 2, start, "expected an iteration table and baseline")
    require(separator(rows[0][1]), rows[0][0], "invalid separator")
    streak = 0
    status = "CONTINUE"
    for step, (n, fields) in enumerate(rows[1:]):
        require(status not in {"TARGET", "PENDING", "STOP"}, n, f"cannot continue after {status}")
        iteration, metric, checks, review, decision, evidence = fields
        require(iteration == str(step), n, f"expected iteration {step}")
        require(checks in CHECKS and review in REVIEWS, n, "invalid gate")
        require(evidence and evidence != "-", n, "missing evidence")
        values = METRIC.fullmatch(metric)
        require(values is not None, n, "expected score / target")
        raw, goal = values.groups()
        score = None if raw == "-" else Decimal(raw)
        require(score is not None or (step > 0 and checks == "FAIL"), n, "missing measurement")
        if step == 0:
            best, target = score, Decimal(goal)
            require(target > 0, n, "target must be positive")
            require(best < target or checks == "FAIL" or review != "REJECT", n,
                    "reconcile the baseline score and checks with the review blocker")
            expected = "BASELINE"
        else:
            require(Decimal(goal) == target, n, "target changed during run")
            if checks == "FAIL" or review == "REJECT" or score <= best:
                expected = "REVERTED"
                streak += 1
            elif review == "-":
                expected = "PENDING"
            else:
                expected = "KEPT"
                best, streak = score, 0
        require(decision == expected, n, f"expected {expected}, found {decision}")
        if streak == 10:
            status = "STOP"
        elif decision == "PENDING":
            status = "PENDING"
        elif decision in {"BASELINE", "KEPT"} and best >= target and checks == "PASS":
            status = "TARGET" if review == "PASS" else "PENDING"
        elif streak and streak % 3 == 0:
            status = "REPLAN"
        else:
            status = "CONTINUE"
    return f"{title}: best {best} / {target}, streak {streak}, {status}"


def audit(text):
    return [audit_run(*run) for run in runs(text)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", nargs="?", type=Path, default=DEFAULT_LOG, help="defaults to the Sunder run log")
    args = parser.parse_args()
    try:
        summaries = audit(args.log.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError) as error:
        print(f"{args.log}: {error}", file=sys.stderr)
        return 1
    print(*summaries, sep="\n")
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")
    sys.exit(main())
