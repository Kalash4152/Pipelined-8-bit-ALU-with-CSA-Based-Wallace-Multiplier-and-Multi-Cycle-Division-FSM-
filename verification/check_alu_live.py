"""Validate the switch-driven ALU captures from the Arty JTAG ILA."""
import argparse
import csv
from pathlib import Path

VECTORS = (
    (0xFF, 0x01, 0, 0x0000, 0x3, 3),
    (0xFF, 0xFF, 7, 0xFE01, 0x4, 4),
    (0x07, 0x03, 8, 0x0102, 0x0, 10),
    (0x32, 0x00, 8, 0xFFFF, 0xC, 2),
)


def read_samples(path):
    with path.open(newline="", encoding="utf-8-sig") as stream:
        rows = list(csv.DictReader(stream))
    trace = "panel_trace[56:0]"
    if len(rows) != 1025 or rows[0].get(trace) != "HEX":
        raise ValueError(f"{path.name}: unexpected ILA layout or capture depth")
    return [(int(row["TRIGGER"]), int(row[trace], 16)) for row in rows[1:]]


def field(trace, low, width=1):
    return trace >> low & ((1 << width) - 1)


def trigger_index(rows):
    triggers = [i for i, (trigger, _) in enumerate(rows) if trigger == 1]
    if len(triggers) != 1:
        raise ValueError(f"Expected a single ILA trigger, found {triggers}")
    return triggers[0]


def verify_switches(folder):
    for expected in (0, 15):
        rows = read_samples(folder / f"switches_{expected:04b}.csv")
        observed = field(rows[trigger_index(rows)][1], 0, 4)
        if observed != expected:
            raise ValueError(f"Switch preflight expected {expected:04b}, observed {observed:04b}")
    print("PASS switch preflight: FPGA observed 0000 and 1111")


def verify_run(folder, run):
    resets = read_samples(folder / f"run{run}_reset.csv")
    reset = trigger_index(resets)
    if field(resets[reset][1], 8) != 1:
        raise ValueError(f"run {run}: reset trigger absent")
    for _, trace in resets[reset + 2:reset + 8]:
        if field(trace, 4, 3) or field(trace, 10, 2) or field(trace, 56):
            raise ValueError(f"run {run}: reset did not clear control state")

    for number, (a, b, op, result, flags, latency) in enumerate(VECTORS, 1):
        label = f"run {run}, vector {number}"
        rows = read_samples(folder / f"run{run}_step{number}.csv")
        accepted = trigger_index(rows)
        requests = [i for i, (_, trace) in enumerate(rows) if field(trace, 9)]
        replies = [i for i, (_, trace) in enumerate(rows) if field(trace, 11)]
        if requests != [accepted] or replies != [accepted + latency]:
            raise ValueError(f"{label}: request and response positions {requests}, {replies}")
        issue = rows[accepted][1]
        observed_inputs = (field(issue, 12, 8), field(issue, 20, 8), field(issue, 0, 4),
                           field(issue, 4, 3), field(issue, 10), field(issue, 8))
        if observed_inputs != (a, b, op, 4, 1, 0):
            raise ValueError(f"{label}: input or handshake mismatch {observed_inputs}")
        response = rows[replies[0]][1]
        observed = (field(response, 28, 16), field(response, 44, 4))
        if observed != (result, flags):
            raise ValueError(f"{label}: expected {result:04X}/{flags:X}, got {observed[0]:04X}/{observed[1]:X}")
        latched = rows[replies[0] + 2][1]
        pages = (result & 255, result >> 8, 0x80 | flags, 0)
        if (field(latched, 56), field(latched, 48, 8)) != (1, pages[op & 3]):
            raise ValueError(f"{label}: board LED bus failed to latch the result")
        print(f"PASS {label}: A={a:02X} B={b:02X} op={op} result={result:04X} flags={flags:X}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    args = parser.parse_args()
    if (args.folder / 'switches_0000.csv').exists():
        verify_switches(args.folder)
    for trial in (1, 2):
        verify_run(args.folder, trial)
