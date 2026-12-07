"""Reads a legacy-format PyTorch state dict (as used by Allosaurus models) with numpy only."""
import pickle, struct, numpy as np, collections
class FakeStorageType:
    def __init__(self, name): self.name = name
DT = {'FloatStorage': np.float32, 'LongStorage': np.int64, 'IntStorage': np.int32, 'DoubleStorage': np.float64, 'ByteStorage': np.uint8}
class Lazy:
    def __init__(self, key, dtype, size): self.key, self.dtype, self.size = key, dtype, size; self.data=None
class T:  # tensor placeholder
    def __init__(self, storage, offset, size, stride): self.storage, self.offset, self.size, self.stride = storage, offset, tuple(size), tuple(stride)
def rebuild(storage, offset, size, stride, *a): return T(storage, offset, size, stride)
class U(pickle.Unpickler):
    def __init__(self, f, storages): super().__init__(f); self.storages = storages
    def find_class(self, mod, name):
        if name in DT: return FakeStorageType(name)
        if name in ('_rebuild_tensor_v2', '_rebuild_tensor'): return rebuild
        if mod == 'collections' and name == 'OrderedDict': return collections.OrderedDict
        if name == '_rebuild_parameter': return lambda t, *a: t
        return super().find_class(mod, name)
    def persistent_load(self, pid):
        typ, st, key, loc, size, view = pid
        if key not in self.storages: self.storages[key] = Lazy(key, DT[st.name], size)
        return self.storages[key]
def load(path):
    f = open(path, 'rb')
    for _ in range(3): pickle.load(f)
    storages = {}
    obj = U(f, storages).load()
    keys = pickle.load(f)
    for k in keys:
        n = struct.unpack('<q', f.read(8))[0]
        s = storages[k]
        s.data = np.frombuffer(f.read(n * np.dtype(s.dtype).itemsize), dtype=s.dtype)
    def conv(t):
        a = np.lib.stride_tricks.as_strided(t.storage.data[t.offset:], shape=t.size, strides=[x * t.storage.data.itemsize for x in t.stride])
        return np.array(a)
    return collections.OrderedDict((k, conv(v)) for k, v in obj.items())
