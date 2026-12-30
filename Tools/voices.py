"""Read a local stereo recording and emit activity curves and optional local stereo stems."""
import fcntl
import hashlib
import json
import os
import time
from fractions import Fraction
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
import torch
from demucs.apply import apply_model
from demucs.htdemucs import HTDemucs
from demucs.pretrained import get_model

ROOT = Path.home() / "Library/Application Support/StemDeck"
REPO = ROOT / "models/torch/hub/checkpoints"
WEIGHT = REPO / "5c90dfd2-34c22ccb.th"
DIGEST = "34c22ccb381c6f9fdbf324f04e1e2fe21aaaf293f5ded163a162697ff9a02ddd"


def local_model():
    if hashlib.sha256(WEIGHT.read_bytes()).hexdigest() != DIGEST:
        raise ValueError("Unknown six-stem model. No network fallback.")
    with torch.serialization.safe_globals([HTDemucs, Fraction]):
        return get_model("5c90dfd2", repo=REPO).eval()


class Separator:
    """Run the model on the graphics chip when there is one, and never trust a single pass.

    Metal results are occasionally wrong, without an error, while something else
    is using the chip. Two passes must agree before a block is kept. A block that
    never agrees is separated on the processor.
    """
    AGREE = 5e-4   # of normalised output, a few 16-bit steps at most
    PASSES = 5

    def __init__(self, model, gentle, gpu=None, run=None, rest=time.sleep):
        self.model, self.gentle, self.rest = model, gentle, rest
        self.gpu = torch.backends.mps.is_available() if gpu is None else gpu
        self.run = run or self.infer
        self.disagreed = self.processor = 0
        torch.set_num_threads(2 if gentle else 4)

    def infer(self, block, device):
        return apply_model(self.model, block[None], shifts=0, split=True,
                           overlap=0.15, device=device, progress=False)[0]

    def paced(self, block, device):
        began = time.monotonic()
        stems = self.run(block, device)
        if self.gentle:
            self.rest(time.monotonic() - began)
        return stems

    def __call__(self, block):
        seen = []
        for _ in range(self.PASSES if self.gpu else 0):
            try:
                stems = self.paced(block, "mps")
            except RuntimeError as error:
                print("Graphics chip unavailable:", error, file=sys.stderr)
                self.gpu = False
                break
            if not torch.isfinite(stems).all():
                self.disagreed += 1
                continue
            if any((stems - other).abs().max() < self.AGREE for other in seen):
                return stems
            self.disagreed += bool(seen)
            seen.append(stems)
        self.processor += 1
        return self.paced(block, "cpu")


def only_one():
    """Jobs sharing the chip corrupt each other, so later ones wait here."""
    lock = open(Path(tempfile.gettempdir()) / "Counterpoint-stems.lock", "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    return lock


def decode(path):
    cmd = [str(ROOT / "ffmpeg/ffmpeg"), "-nostdin", "-v", "error",
           "-protocol_whitelist", "file,pipe", "-i", path, "-vn", "-t", "900",
           "-ar", "44100", "-ac", "2", "-f", "f32le", "pipe:1"]
    pcm = np.frombuffer(subprocess.check_output(cmd), dtype="<f4").copy()
    return torch.from_numpy(pcm.reshape(-1, 2).T)


@torch.inference_mode()
def curves(separate, path, target, extra=None):
    model = separate.model
    wave = decode(path)
    ref = wave.mean(0)
    scale = ref.std().clamp_min(1e-6)
    wave = (wave - ref.mean()) / scale
    result = {key: [] for key in ("vocals", "drums", "bass")}
    step = 11025
    for start in range(0, wave.shape[-1], step * 96):
        lo = max(0, start - step * 4)
        block = wave[:, lo:start + step * 100]
        stems = separate(block)
        first = start - lo
        if target:
            pcm = stems[[model.sources.index(k) for k in ("drums", "bass", "vocals")], :, first:first + step * 96]
            pcm = pcm.permute(2, 0, 1).contiguous().numpy()
            target.write(np.clip(pcm * (scale.item() * 32768), -32768, 32767).astype("<i2").tobytes())
        if extra:
            music = stems[[model.sources.index(k) for k in ("piano", "guitar", "other")], :, first:first + step * 96]
            music = music.permute(2, 0, 1).contiguous().numpy()
            extra.write(np.clip(music * (scale.item() * 32768), -32768, 32767).astype("<i2").tobytes())
        for name in result:
            data = stems[model.sources.index(name), :, first:first + step * 96]
            n = data.shape[-1] // step
            rms = data[:, :n * step].reshape(2, n, step).square().mean((0, 2)).sqrt()
            result[name].extend(round(v, 4) for v in rms.tolist())
    return result


if __name__ == "__main__":
    turn = only_one()
    separate = Separator(local_model(), os.environ.get("COUNTERPOINT_STEM_PACE") != "full",
                         False if os.environ.get("COUNTERPOINT_STEM_DEVICE") == "cpu" else None)
    if len(sys.argv) > 2:
        dest = Path(sys.argv[2])
        temp = dest.with_suffix(".partial")
        try:
            with temp.open("wb") as output:
                if len(sys.argv) > 3:
                    with Path(sys.argv[3]).open("xb") as extra:
                        profile = curves(separate, sys.argv[1], output, extra)
                else:
                    profile = curves(separate, sys.argv[1], output)
            temp.replace(dest)
        finally:
            temp.unlink(missing_ok=True)
    else:
        profile = curves(separate, sys.argv[1], None)
    print(f"disagreed {separate.disagreed}, processor blocks {separate.processor}", file=sys.stderr)
    print(json.dumps(profile, allow_nan=False))
