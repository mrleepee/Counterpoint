"""Check the double pass without a recording: run by Tests/voices.sh inside the StemDeck runtime."""
import importlib.util
from pathlib import Path
import torch

spec = importlib.util.spec_from_file_location("voices", Path(__file__).parent.parent / "Tools/voices.py")
voices = importlib.util.module_from_spec(spec)
spec.loader.exec_module(voices)
good = torch.randn(6, 2, 1000)
block = torch.zeros(2, 1000)


def case(gpu_passes, gpu=True, gentle=False):
    calls, rests, left = [], [], list(gpu_passes)

    def run(_, device):
        calls.append(device)
        if device == "cpu":
            return good
        result = left.pop(0)
        if isinstance(result, Exception):
            raise result
        return result
    s = voices.Separator(None, gentle, gpu, run, rests.append)
    return s, s(block), calls, rests


def bad(n):
    wrong = good.clone()
    wrong[2, 0, n] += 0.01
    return wrong


s, out, calls, rests = case([good, good + 1e-5])
assert calls == ["mps"] * 2 and s.disagreed == s.processor == 0 and not rests
s, out, calls, _ = case([bad(1), good, good])
assert torch.equal(out, good) and calls == ["mps"] * 3 and s.disagreed == 1
s, out, calls, _ = case([good, bad(1), good])
assert torch.equal(out, good) and calls == ["mps"] * 3
s, out, calls, _ = case([bad(n) for n in range(5)])
assert torch.equal(out, good) and calls == ["mps"] * 5 + ["cpu"] and s.processor == 1
s, out, calls, _ = case([good * float("nan")] * 2 + [good, good])
assert torch.equal(out, good) and calls == ["mps"] * 4
s, out, calls, _ = case([RuntimeError("out of memory")])
assert torch.equal(out, good) and calls == ["mps", "cpu"] and not s.gpu
s(block)
assert calls == ["mps", "cpu", "cpu"]
s, out, calls, _ = case([], gpu=False)
assert calls == ["cpu"]
s, out, calls, rests = case([good, good], gentle=True)
assert len(rests) == 2
print("PASS stem double pass, disagreement, non-finite output, chip failure and pacing")
