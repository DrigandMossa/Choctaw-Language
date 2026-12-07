"""Builds assets/speech/phones.bin for the in-app Choctaw pronunciation checker.

It takes the Allosaurus "uni2005" universal phone recogniser (Li et al. 2020,
https://github.com/xinjli/allosaurus), keeps the LSTM and only the output rows for
phones that occur in Choctaw, and stores the weights as int8 with one scale per row.

    curl -LO https://github.com/xinjli/allosaurus/releases/download/v1.0/uni2005.tar.gz
    tar xzf uni2005.tar.gz
    python3 tool/speech/export_model.py uni2005
"""
import json, struct, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import load_legacy

# Choctaw sound classes and the universal phones that count as each. Long a, e, o and
# short ʋ, i, u are separate classes; neighbouring vowels overlap on purpose, because
# learners (and speakers) vary. Nasal vowels use the class of their oral vowel.
# Keep the class names in step with ChoctawSpeech.letterTokens in lib/speech/recognizer.dart.
SETS = {
    'a': 'a aː ɑ ä ɐ ã', 'v': 'ə ɐ ʌ ɘ ɨ a', 'e': 'i iː e eː ɪ ĩ ɛ', 'i': 'ɪ i e ɨ i̞ ĩ',
    'o': 'o oː o̞ ɔ õ u', 'u': 'ʊ u uː o ɔ',
    'b': 'b β p', 'p': 'p pʰ b', 't': 't tʰ d', 'k': 'k kʰ ɡ g',
    'ch': 't͡ʃ tʃ ʃ t͡s ts d͡ʒ dʒ tɕ', 'sh': 'ʃ s ɕ ʂ ʒ', 's': 's s̪ z ʃ', 'f': 'f ɸ v',
    'h': 'h ɦ x', 'hl': 'ɬ x l ʃ h θ ç', 'm': 'm', 'n': 'n ŋ ɲ', 'l': 'l ɫ',
    'w': 'w ʊ β v', 'y': 'j ʝ i',
}


def main(model_dir, out):
    model_dir = Path(model_dir)
    sd = load_legacy.load(model_dir / 'model.pt')
    phones = ['<blk>'] + [l.split()[0] for l in open(model_dir / 'phone.txt', encoding='utf-8')]
    sets = {k: [p for p in v.split() if p in phones] for k, v in SETS.items()}
    union = sorted({p for v in sets.values() for p in v})
    rows = [0] + [phones.index(p) for p in union]
    header = {
        'source': 'allosaurus uni2005 (GPL-3.0), trimmed to Choctaw phones',
        'layers': 5,
        'phones': ['<blk>'] + union,
        'tokens': list(sets),
        'members': [[1 + union.index(p) for p in sets[t]] for t in sets],
    }
    buf = bytearray(b'TSR1')
    h = json.dumps(header, ensure_ascii=False).encode()
    buf += struct.pack('<I', len(h)) + h
    buf += b'\0' * (-len(buf) % 4)

    def mat(w):
        nonlocal buf
        w = np.asarray(w, np.float32)
        scale = np.abs(w).max(1) / 127.0
        scale[scale == 0] = 1
        q = np.clip(np.round(w / scale[:, None]), -127, 127).astype(np.int8)
        buf += struct.pack('<II', *w.shape) + scale.astype('<f4').tobytes() + q.tobytes()
        buf += b'\0' * (-len(buf) % 4)

    def vec(v):
        nonlocal buf
        buf += struct.pack('<I', len(v)) + np.asarray(v, '<f4').tobytes()

    for l in range(5):
        for suffix in ('', '_reverse'):
            k = lambda n: f'blstm_layer.{n}_l{l}{suffix}'
            mat(sd[k('weight_ih')])
            mat(sd[k('weight_hh')])
            vec(sd[k('bias_ih')] + sd[k('bias_hh')])
    mat(sd['phone_layer.weight'][rows])
    vec(sd['phone_layer.bias'][rows])
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    Path(out).write_bytes(bytes(buf))
    print(f'wrote {out}: {len(buf) / 1e6:.1f} MB, {len(union)} phones, {len(sets)} Choctaw sound classes')


if __name__ == '__main__':
    root = Path(__file__).resolve().parents[2]
    main(sys.argv[1] if len(sys.argv) > 1 else 'uni2005', root / 'assets' / 'speech' / 'phones.bin')
