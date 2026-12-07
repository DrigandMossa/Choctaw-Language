#!/usr/bin/env python3
"""Generate synthetic pronunciation audio for the app.

There is no openly licensed set of Choctaw recordings we could bundle, so this script
makes an APPROXIMATE computer voice for every letter, word and phrase used in the app.
It is a stand-in until a fluent speaker records real audio.

How it works: each Choctaw letter is turned into IPA sounds (see SOUNDS below) and an
open-source Piper voice speaks those sounds directly. Consonant letters are said with
"a" after them (b -> "ba"), so there is a vowel to hear.

Real recordings: put a WAV file in assets/audio/real/ with the same file name as the
synthetic one (see key() below) and rerun this script; real files always win and are
marked as real in the app.

Usage:
  pip install piper-tts onnxruntime numpy
  # voice: https://github.com/rhasspy/piper/releases/download/v0.0.2/voice-en-us-lessac-medium.tar.gz
  python3 tool/audio/generate_audio.py --voice path/to/en-us-lessac-medium.onnx
The list of texts comes from `dart run tool/audio/texts.dart` (needs the Flutter SDK on PATH).
"""
import argparse
import hashlib
import io
import json
import re
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'audio'
REAL = OUT / 'real'
NASAL = '̱'

# Choctaw letter -> IPA symbols the voice knows. Long vowels get a length mark; the
# short ones use the lax English-like vowels. Nasal vowels are approximated by a long
# vowel closed with a soft "ng", since the voice has no nasal vowels.
VOWELS = {
    'a': ['a', 'ː'], 'e': ['i', 'ː'], 'o': ['o', 'ː'],
    'ʋ': ['ə'], 'i': ['ɪ'], 'u': ['ʊ'],
    'a' + NASAL: ['a', 'ː', 'ŋ'], 'i' + NASAL: ['i', 'ː', 'ŋ'], 'o' + NASAL: ['o', 'ː', 'ŋ'], 'u' + NASAL: ['o', 'ː', 'ŋ'],
}
CONSONANTS = {
    'b': ['b'], 'ch': ['t', 'ʃ'], 'f': ['f'], 'h': ['h'], 'k': ['k'], 'l': ['l'], 'm': ['m'], 'n': ['n'],
    'p': ['p'], 's': ['s'], 'sh': ['ʃ'], 't': ['t'], 'w': ['w'], 'y': ['j'],
    # The breathy lateral ɬ: this voice says nothing for ɬ itself, so use h + l.
    'hl': ['h', 'l'], 'lh': ['h', 'l'],
}
SOUNDS = {**VOWELS, **CONSONANTS}

# Real speakers are slow and clear. ffmpeg's atempo slows the voice without changing pitch.
WORD_TEMPO, LETTER_TEMPO = 0.8, 0.7


def split_letters(text):
    """Same rules as splitLetters in lib/data/alphabet.dart."""
    t = text.lower().replace('v', 'ʋ')
    out, i = [], 0
    while i < len(t):
        c, nxt = t[i], t[i + 1] if i + 1 < len(t) else ''
        if c == NASAL:
            i += 1
            continue
        if nxt == NASAL:
            out.append(c + NASAL)
            i += 2
            continue
        if c + nxt in ('ch', 'sh', 'hl', 'lh'):
            out.append(c + nxt)
            i += 2
            continue
        if re.match('[a-zʋ]', c):
            out.append(c)
        i += 1
    return out


def word_ipa(word):
    letters = split_letters(word)
    if len(letters) == 1 and letters[0] in CONSONANTS:
        letters = letters + ['a']  # say a lone consonant as "ba", "cha", ...
    ph = []
    for i, l in enumerate(letters):
        if i and l == letters[i - 1] and l in CONSONANTS:
            ph.append('ː')  # doubled consonants are held longer
            continue
        ph += SOUNDS[l]
    return ['ˈ'] + ph


def text_ipa(text):
    out = []
    for i, w in enumerate(re.sub(r'[?.!,]', '', text).split()):
        if i:
            out.append(' ')
        out += word_ipa(w)
    return out + (['?'] if text.strip().endswith('?') else ['.'])


def key(text):
    """A readable, unique file name: 'chim achukma' -> chim-achukma, 'ʋm ofi' -> vm-ofi."""
    s = text.strip().lower().replace('ʋ', 'v').replace(NASAL, 'n_').replace(' ', '-')
    s = re.sub(r'[^a-z_-]', '', s)
    if text.strip() != text.strip().lower() or re.search(r'[?.!,]', text):
        s += '-' + hashlib.md5(text.encode()).hexdigest()[:4]  # keep "Chukka ia li." apart from "chukka ia li"
    return s


def collect_texts():
    out = subprocess.run(['dart', 'run', 'tool/audio/texts.dart'], cwd=ROOT, check=True, capture_output=True, text=True)
    return json.loads(out.stdout[out.stdout.index('['):])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--voice', required=True)
    ap.add_argument('--takes', type=int, default=1)
    args = ap.parse_args()
    import numpy as np
    from piper import PiperVoice
    from piper.config import SynthesisConfig
    voice = PiperVoice.load(args.voice)
    OUT.mkdir(parents=True, exist_ok=True)
    manifest, names = {}, {}
    for text in collect_texts():
        name = key(text)
        assert name not in names, f'{text!r} and {names[name]!r} would share {name}.wav'
        names[name] = text
        real = REAL / f'{name}.wav'
        if real.exists():
            manifest[text] = {'file': f'audio/real/{name}.wav', 'real': True}
            continue
        ids = voice.phonemes_to_ids(text_ipa(text))
        audio = np.asarray(voice.phoneme_ids_to_audio(ids, SynthesisConfig(length_scale=1.0)))
        buf = io.BytesIO()
        with wave.open(buf, 'wb') as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(voice.config.sample_rate)
            wf.writeframes((np.clip(audio, -1, 1) * 32767).astype('<i2').tobytes())
        single = len(split_letters(text)) == 1
        subprocess.run(
            ['ffmpeg', '-y', '-loglevel', 'error', '-i', 'pipe:0', '-af',
             'silenceremove=start_periods=1:start_threshold=-45dB,'
             f'atempo={LETTER_TEMPO if single else WORD_TEMPO},apad=pad_dur=0.15',
             '-ac', '1', '-ar', '22050', '-c:a', 'pcm_s16le', str(OUT / f'{name}.wav')],
            input=buf.getvalue(), check=True)
        manifest[text] = {'file': f'audio/{name}.wav', 'real': False}
    lines = ['// GENERATED by tool/audio/generate_audio.py. Do not edit by hand.', '//',
             '// Choctaw text -> (asset path, recorded by a real speaker?).',
             '// Synthetic entries are an approximate computer voice, not a fluent speaker.', '',
             'const audioClips = <String, (String, bool)>{']
    for t, v in sorted(manifest.items()):
        lines.append(f"  '{t}': ('{v['file']}', {str(v['real']).lower()}),")
    lines.append('};\n')
    (ROOT / 'lib' / 'data' / 'audio_manifest.dart').write_text('\n'.join(lines))
    # Drop clips nothing refers to any more, so the app doesn't ship them.
    used = {OUT / m['file'].removeprefix('audio/') for m in manifest.values()}
    for f in [*OUT.glob('*.wav'), *REAL.glob('*.wav')]:
        if f not in used:
            f.unlink()
    print(f'{len(manifest)} clips ({sum(v["real"] for v in manifest.values())} real)')


if __name__ == '__main__':
    main()
