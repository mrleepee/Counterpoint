"""Read a local stereo recording and emit activity curves and optional local stereo stems."""
import hashlib
import json
from fractions import Fraction
from pathlib import Path
import subprocess
import sys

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
    torch.set_num_threads(4)
    with torch.serialization.safe_globals([HTDemucs, Fraction]):
        return get_model("5c90dfd2", repo=REPO).eval()


def decode(path):
    cmd = [str(ROOT / "ffmpeg/ffmpeg"), "-nostdin", "-v", "error",
           "-protocol_whitelist", "file,pipe", "-i", path, "-vn", "-t", "900",
           "-ar", "44100", "-ac", "2", "-f", "f32le", "pipe:1"]
    pcm = np.frombuffer(subprocess.check_output(cmd), dtype="<f4").copy()
    return torch.from_numpy(pcm.reshape(-1, 2).T)


@torch.inference_mode()
def curves(model, path, target, extra=None):
    wave = decode(path)
    ref = wave.mean(0)
    scale = ref.std().clamp_min(1e-6)
    wave = (wave - ref.mean()) / scale
    result = {key: [] for key in ("vocals", "drums", "bass")}
    step = 11025
    for start in range(0, wave.shape[-1], step * 96):
        lo = max(0, start - step * 4)
        block = wave[:, lo:start + step * 100]
        stems = apply_model(model, block[None], shifts=0, split=True,
                            overlap=0.15, device="cpu", progress=False)[0]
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
    if len(sys.argv) > 2:
        dest = Path(sys.argv[2])
        temp = dest.with_suffix(".partial")
        try:
            with temp.open("wb") as output:
                if len(sys.argv) > 3:
                    with Path(sys.argv[3]).open("xb") as extra:
                        profile = curves(local_model(), sys.argv[1], output, extra)
                else:
                    profile = curves(local_model(), sys.argv[1], output)
            temp.replace(dest)
        finally:
            temp.unlink(missing_ok=True)
    else:
        profile = curves(local_model(), sys.argv[1], None)
    print(json.dumps(profile, allow_nan=False))
