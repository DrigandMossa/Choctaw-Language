"""Numpy-only forward pass of the Allosaurus uni2005 phone recogniser (used by tool scripts)."""
import os, sys, json, numpy as np
from types import SimpleNamespace
sys.path.insert(0, os.environ.get('ALLOSAURUS_SRC', 'allosaurus-src'))  # unpacked allosaurus wheel, for its feature code
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import types
sys.modules['resampy'] = types.ModuleType('resampy')
from allosaurus.pm.feature import mfcc
from allosaurus.pm.utils import feature_cmvn, feature_window
from scipy.signal import resample_poly
import load_legacy
M = os.environ.get('ALLOSAURUS_MODEL', 'uni2005') + '/'
pm = json.load(open(M + 'pm_config.json'))
sd = load_legacy.load(M + 'model.pt')
phones = ['<blk>'] + [l.split()[0] for l in open(M + 'phone.txt', encoding='utf-8')]
assert len(phones) == sd['phone_layer.weight'].shape[0], (len(phones), sd['phone_layer.weight'].shape)

def features(samples, sr):
    """samples: float in [-1,1]"""
    x = np.asarray(samples, dtype=np.float64)
    if sr != 8000:
        from math import gcd
        g = gcd(sr, 8000); x = resample_poly(x, 8000 // g, sr // g)
    x = x * 32767.0
    f = mfcc(x, samplerate=8000, numcep=pm['cep_size'], nfilt=pm['bank_size'], lowfreq=pm['low_freq'],
             highfreq=pm['high_freq'], useEnergy=pm.get('use_energy', False), dither=pm['dither']).astype(np.float32)
    f = feature_cmvn(f)
    return feature_window(f).astype(np.float32)

def sig(x): return 1 / (1 + np.exp(-x))
def lstm(x, wi, wh, bi, bh, reverse=False):
    T = len(x); H = wh.shape[1]
    xs = x @ wi.T + bi + bh
    h = np.zeros(H, np.float32); c = np.zeros(H, np.float32); out = np.zeros((T, H), np.float32)
    rng = range(T - 1, -1, -1) if reverse else range(T)
    for t in rng:
        z = xs[t] + wh @ h
        i, f, gg, o = np.split(z, 4)
        c = sig(f) * c + sig(i) * np.tanh(gg)
        h = sig(o) * np.tanh(c); out[t] = h
    return out

def logits(feat):
    x = feat
    for l in range(5):
        p = f'blstm_layer.%s_l{l}'
        a = lstm(x, sd[p % 'weight_ih'], sd[p % 'weight_hh'], sd[p % 'bias_ih'], sd[p % 'bias_hh'])
        b = lstm(x, sd[p % 'weight_ih' + '_reverse'], sd[p % 'weight_hh' + '_reverse'],
                 sd[p % 'bias_ih' + '_reverse'], sd[p % 'bias_hh' + '_reverse'], reverse=True)
        x = np.concatenate([a, b], 1)
    return x @ sd['phone_layer.weight'].T + sd['phone_layer.bias']

def log_softmax(z):
    z = z - z.max(-1, keepdims=True); return z - np.log(np.exp(z).sum(-1, keepdims=True))

def greedy(lg, allowed=None):
    lg = lg.copy()
    if allowed is not None:
        mask = np.full(lg.shape[1], -1e9, np.float32); mask[[0] + [phones.index(p) for p in allowed]] = 0; lg = lg + mask
    am = lg.argmax(1); out = []; prev = -1
    for a in am:
        if a != prev and a != 0: out.append(phones[a])
        prev = a
    return out
