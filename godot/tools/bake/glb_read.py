"""glb 를 읽는 작은 도구(numpy 만 씀). glb_lib.py 의 짝. 받은 모형을 뼈대에 묶는 meshy_rig.py 가 간단한 모형을 읽는 데 씀."""
import json
import struct

import numpy as np

_DT = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1", 5122: "<i2", 5120: "i1"}
_N = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Read:
    def __init__(self, path):
        d = open(path, "rb").read()
        if d[:4] != b"glTF":
            raise ValueError("glb 가 아님: %s" % path)
        n = struct.unpack("<I", d[12:16])[0]
        self.j = json.loads(d[20:20 + n])
        self.bin = d[20 + n + 8:]

    def acc(self, i):
        """접근자 하나를 (개수, 요소 수) 배열로. sparse 와 정규화도 풂"""
        a = self.j["accessors"][i]
        k, dt = _N[a["type"]], np.dtype(_DT[a["componentType"]])
        if "bufferView" in a:
            v = self.j["bufferViews"][a["bufferView"]]
            off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
            step = v.get("byteStride", 0) or k * dt.itemsize
            raw = np.ndarray((a["count"], k), dt, self.bin, off, (step, dt.itemsize)).copy()
        else:
            raw = np.zeros((a["count"], k), dt)
        if "sparse" in a:
            s = a["sparse"]
            vi, vv = (self.j["bufferViews"][s[q]["bufferView"]].get("byteOffset", 0) + s[q].get("byteOffset", 0) for q in ("indices", "values"))
            at = np.frombuffer(self.bin, _DT[s["indices"]["componentType"]], s["count"], vi)
            raw[at] = np.frombuffer(self.bin, dt, s["count"] * k, vv).reshape(-1, k)
        if a.get("normalized"):
            return raw.astype(np.float64) / np.iinfo(dt).max
        return raw
