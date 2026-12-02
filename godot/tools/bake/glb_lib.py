"""glb 를 쓰는 작은 도구. 바깥 라이브러리 없이 numpy 만 쓴다.

모형 굽기(json_to_glb.py, meshy_to_glb.py)가 함께 쓴다.
같은 입력이면 바이트까지 같은 파일이 나온다(시계, 난수, 사전 순서에 기대지 않는다).
"""
import json
import struct

import numpy as np

FLOAT, USHORT, UINT, UBYTE = 5126, 5123, 5125, 5121
ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER = 34962, 34963


class GLB:
    def __init__(self, generator="gitdeul-bake"):
        self.bin = bytearray()
        self.views = []
        self.accessors = []
        self.meshes = []
        self.nodes = []
        self.materials = []
        self.animations = []
        self.images = []
        self.skins = []
        self.textures = []
        self.samplers = []
        self.extensions_used = []
        self.generator = generator

    # ---- 낱말 ----
    def _pad(self):
        while len(self.bin) % 4:
            self.bin.append(0)

    def view(self, data: bytes, target=None):
        self._pad()
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.bin += data
        self.views.append(v)
        return len(self.views) - 1

    def accessor(self, arr, comp_type, kind, target=None, minmax=False, normalized=False):
        """arr: numpy 배열(행마다 한 요소). kind: SCALAR, VEC2, VEC3, VEC4"""
        dt = {FLOAT: "<f4", USHORT: "<u2", UINT: "<u4", UBYTE: "u1"}[comp_type]
        a = np.ascontiguousarray(arr, dtype=dt)
        n = a.shape[0]
        bv = self.view(a.tobytes(), target)
        acc = {"bufferView": bv, "componentType": comp_type, "count": int(n), "type": kind}
        if normalized:
            acc["normalized"] = True
        if minmax:
            acc["min"] = [float(x) for x in np.atleast_1d(a.min(axis=0))]
            acc["max"] = [float(x) for x in np.atleast_1d(a.max(axis=0))]
        self.accessors.append(acc)
        return len(self.accessors) - 1

    def sparse_accessor(self, arr, kind="VEC3"):
        """모양 키처럼 대부분 0인 값은 바뀐 줄만 적는다(sparse). 모두 0이면 None"""
        a = np.ascontiguousarray(arr, dtype="<f4")
        nz = np.nonzero(np.any(a != 0, axis=1))[0]
        n = a.shape[0]
        if len(nz) == 0:
            return None
        # 절반을 넘게 바뀌었으면 그냥 빽빽하게 적는 쪽이 작다
        if len(nz) * (12 + 4) >= n * 12:
            return self.accessor(a, FLOAT, kind, minmax=True)
        idx = nz.astype("<u4")
        iv = self.view(idx.tobytes())
        vv = self.view(np.ascontiguousarray(a[nz]).tobytes())
        acc = {"componentType": FLOAT, "count": int(n), "type": kind,
               "min": [float(x) for x in a.min(axis=0)], "max": [float(x) for x in a.max(axis=0)],
               "sparse": {"count": int(len(nz)),
                          "indices": {"bufferView": iv, "componentType": UINT},
                          "values": {"bufferView": vv}}}
        self.accessors.append(acc)
        return len(self.accessors) - 1

    def dummy_uv(self, n):
        """무늬 그림이 없는 그물에도 빈 UV 를 단다. 없으면 고도가 가져올 때 'UVs are required to generate tangents' 오류를 낸다(확인 명령이 걸림)"""
        return self.accessor(np.zeros((n, 2)), USHORT, "VEC2", ARRAY_BUFFER, normalized=True)

    # ---- 재질 ----
    def material(self, name, rough=0.93, metal=0.0, base=(1, 1, 1, 1), double_sided=True, texture=None):
        pbr = {"baseColorFactor": list(base), "metallicFactor": metal, "roughnessFactor": rough}
        if texture is not None:
            pbr["baseColorTexture"] = {"index": texture}
        m = {"name": name, "pbrMetallicRoughness": pbr}
        if double_sided:
            m["doubleSided"] = True
        self.materials.append(m)
        return len(self.materials) - 1

    def texture(self, data: bytes, mime="image/jpeg"):
        bv = self.view(data)
        self.images.append({"bufferView": bv, "mimeType": mime})
        self.samplers.append({"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071})
        self.textures.append({"source": len(self.images) - 1, "sampler": len(self.samplers) - 1})
        return len(self.textures) - 1

    # ---- 합치기 ----
    def pack(self, scene_nodes=(0,), extras=None):
        self._pad()
        j = {"asset": {"version": "2.0", "generator": self.generator},
             "scene": 0, "scenes": [{"nodes": list(scene_nodes)}],
             "nodes": self.nodes, "meshes": self.meshes, "materials": self.materials,
             "accessors": self.accessors, "bufferViews": self.views,
             "buffers": [{"byteLength": len(self.bin)}]}
        if extras:
            j["asset"]["extras"] = extras
        if self.animations:
            j["animations"] = self.animations
        if self.skins:
            j["skins"] = self.skins
        if self.images:
            j["images"], j["textures"], j["samplers"] = self.images, self.textures, self.samplers
        if self.extensions_used:
            j["extensionsUsed"] = self.extensions_used
        js = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        while len(js) % 4:
            js += b" "
        total = 12 + 8 + len(js) + 8 + len(self.bin)
        out = bytearray()
        out += struct.pack("<III", 0x46546C67, 2, total)
        out += struct.pack("<II", len(js), 0x4E4F534A) + js
        out += struct.pack("<II", len(self.bin), 0x004E4942) + bytes(self.bin)
        return bytes(out)


def count_tris(g: GLB):
    """모든 그물의 세모 수(조각마다 색인 수 / 3, 색인이 없으면 꼭짓점 수 / 3)"""
    n = 0
    for m in g.meshes:
        for p in m["primitives"]:
            if "indices" in p:
                n += g.accessors[p["indices"]]["count"] // 3
            else:
                n += g.accessors[p["attributes"]["POSITION"]]["count"] // 3
    return n


def add_animation(g: GLB, name, channels):
    """channels: [(node, path, times(1차원), values(2차원), 모양 키 수 또는 None)]"""
    samplers, chs = [], []
    for node, path, times, vals in channels:
        t = np.asarray(times, dtype="<f4")
        v = np.asarray(vals, dtype="<f4")
        ia = g.accessor(t, FLOAT, "SCALAR", minmax=True)
        if path == "rotation":
            oa = g.accessor(v.reshape(-1, 4), FLOAT, "VEC4")
        elif path == "weights":
            oa = g.accessor(v.reshape(-1), FLOAT, "SCALAR")
        else:
            oa = g.accessor(v.reshape(-1, 3), FLOAT, "VEC3")
        samplers.append({"input": ia, "output": oa, "interpolation": "LINEAR"})
        chs.append({"sampler": len(samplers) - 1, "target": {"node": node, "path": path}})
    g.animations.append({"name": name, "samplers": samplers, "channels": chs})
