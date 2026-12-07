"""Writes the reference answers test/speech_test.dart checks the Dart port against.

    ALLOSAURUS_SRC=<unpacked allosaurus wheel> ALLOSAURUS_MODEL=<uni2005 folder> \
        python3 tool/speech/make_fixture.py test/fixtures/halito_8k.wav

It runs the full-precision Allosaurus network in numpy (allo_numpy.py), keeps the phones
export_model.py keeps, groups them into Choctaw sound classes and decodes greedily,
the same steps lib/speech/phone_net.dart and recognizer.dart take.
"""
import json, sys, wave
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import allo_numpy as A
from export_model import SETS

wav = sys.argv[1]
with wave.open(wav) as w:
    sr = w.getframerate()
    x = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(np.float64) / 32767
feat = A.features(x, sr)
z = A.logits(feat)
sets = {k: [p for p in v.split() if p in A.phones] for k, v in SETS.items()}
union = sorted({p for v in sets.values() for p in v})
rows = [0] + [A.phones.index(p) for p in union]
z = z[:, rows]
lse = np.logaddexp.reduce(z, axis=1)
em = [z[:, 0] - lse] + [np.logaddexp.reduce(z[:, [1 + union.index(p) for p in sets[t]]], axis=1) - lse for t in sets]
em = np.stack(em, 1)
tokens = list(sets)
out, prev = [], -1
for b in em.argmax(1):
    if b != prev and b != 0:
        out.append('ʋ' if tokens[b - 1] == 'v' else tokens[b - 1])
    prev = b
ref = {'frames': len(feat), 'feat0': feat[1].tolist(), 'greedy': out}
Path(wav).with_suffix('.json').write_text(json.dumps(ref, ensure_ascii=False))
print(ref['frames'], out)
