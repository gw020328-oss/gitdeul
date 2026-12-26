"""지리 도구 없이 File Geodatabase(.gdb) 표를 읽는다. zip 안에서 바로 읽음.
형식은 GDAL의 OpenFileGDB 드라이버가 밝힌 것(Even Rouault의 형식 설명)을 따름. 점(point) 도형과 기본 열 형식만 다룸."""
import struct, zipfile, numpy as np, pandas as pd

def _varuint(b, p):
    r = 0; s = 0
    while True:
        c = b[p]; p += 1; r |= (c & 0x7F) << s; s += 7
        if c < 0x80: return r, p

def _utf16(b, p, n): return b[p:p + 2 * n].decode("utf-16-le"), p + 2 * n

class Table:
    def __init__(s, tbl, tblx):
        s.b = tbl; s.x = tblx
        s.nrows = struct.unpack("<i", tbl[4:8])[0]
        fdo = struct.unpack("<q", tbl[32:40])[0]; b = tbl; p = fdo
        hsize, ver = struct.unpack("<ii", b[p:p + 8]); p += 8
        flags = struct.unpack("<I", b[p:p + 4])[0]; p += 4; s.geomtype = flags & 0xFF
        nf = struct.unpack("<h", b[p:p + 2])[0]; p += 2
        s.fields = []
        for _ in range(nf):
            n = b[p]; p += 1; name, p = _utf16(b, p, n)
            n = b[p]; p += 1; alias, p = _utf16(b, p, n)
            t = b[p]; p += 1; f = dict(name=name, type=t, nullable=True)
            if t == 6:                                  # OBJECTID
                p += 2; f["nullable"] = False
            elif t == 7:                                # geometry
                p += 1; fl = b[p]; p += 1; f["nullable"] = bool(fl & 1)
                wl = struct.unpack("<h", b[p:p + 2])[0]; p += 2; p += wl
                gf = b[p]; p += 1; hasM = bool(gf & 2); hasZ = bool(gf & 4)
                xo, yo, xys = struct.unpack("<3d", b[p:p + 24]); p += 24
                if hasM: p += 16
                if hasZ: p += 16
                p += 8
                if hasM: p += 8
                if hasZ: p += 8
                p += 32                                 # xmin ymin xmax ymax
                for _try in range(3):                   # 뒤에 zmin zmax, mmin mmax 가 올 수 있음
                    if b[p] == 0 and 1 <= struct.unpack("<I", b[p + 1:p + 5])[0] <= 3: break
                    p += 16
                p += 1; ng = struct.unpack("<I", b[p:p + 4])[0]; p += 4 + 8 * ng
                f.update(xo=xo, yo=yo, xys=xys, hasZ=hasZ, hasM=hasM)
            elif t == 4:                                # string
                p += 4; fl = b[p]; p += 1; f["nullable"] = bool(fl & 1)
                if fl & 4: dl, p = _varuint(b, p); p += dl
            elif t in (0, 1, 2, 3, 5):
                p += 1; fl = b[p]; p += 1; f["nullable"] = bool(fl & 1); dl = b[p]; p += 1
                if fl & 4: p += dl
            elif t in (8, 10, 11, 12):
                p += 1; fl = b[p]; p += 1; f["nullable"] = bool(fl & 1)
            else:
                raise ValueError(f"열 형식 {t} ({name}) 은 다루지 않음")
            s.fields.append(f)
        s.nnull = sum(1 for f in s.fields if f["nullable"])
        # tablx: 행의 자리
        n1024, nfeat, osz = struct.unpack("<iii", tblx[4:16])
        raw = np.frombuffer(tblx, dtype=np.uint8, count=n1024 * 1024 * osz, offset=16).reshape(-1, osz)
        off = np.zeros(len(raw), np.int64)
        for k in range(osz): off |= raw[:, k].astype(np.int64) << (8 * k)
        s.offsets = off

    def rows(s, cols=None):
        b = s.b; want = set(cols) if cols else None; out = {f["name"]: [] for f in s.fields if f["type"] != 6 and (want is None or f["name"] in want)}
        nb = (s.nnull + 7) // 8; out["_oid"] = []
        for k_, o in enumerate(s.offsets):
            if o == 0: continue
            out["_oid"].append(k_ + 1)
            p = int(o) + 4; nulls = b[p:p + nb]; p += nb; ni = 0
            for f in s.fields:
                t = f["type"]
                if t == 6: continue
                isnull = False
                if f["nullable"]:
                    isnull = bool(nulls[ni >> 3] & (1 << (ni & 7))); ni += 1
                keep = f["name"] in out
                if isnull:
                    if keep: out[f["name"]].append(None)
                    continue
                if t == 0: val = struct.unpack("<h", b[p:p + 2])[0]; p += 2
                elif t == 1: val = struct.unpack("<i", b[p:p + 4])[0]; p += 4
                elif t == 2: val = struct.unpack("<f", b[p:p + 4])[0]; p += 4
                elif t in (3, 5): val = struct.unpack("<d", b[p:p + 8])[0]; p += 8
                elif t in (4, 12):
                    L, p = _varuint(b, p); val = b[p:p + L].decode("utf-8", "replace") if keep else None; p += L
                elif t == 7:
                    L, p = _varuint(b, p); g = b[p:p + L]; p += L; val = None
                    if keep:
                        gt, q = _varuint(g, 0)
                        if (gt & 0xFF) in (1, 9, 11, 21):
                            xv, q = _varuint(g, q); yv, q = _varuint(g, q)
                            val = ((xv - 1) / f["xys"] + f["xo"], (yv - 1) / f["xys"] + f["yo"])
                elif t == 8:
                    L, p = _varuint(b, p); val = None; p += L
                elif t in (10, 11): val = b[p:p + 16].hex(); p += 16
                if keep: out[f["name"]].append(val)
        return out

class GDB:
    def __init__(s, zpath):
        s.z = zipfile.ZipFile(zpath); s.names = {}
        for i in s.z.infolist():
            if i.flag_bits & 0x800: nm = i.filename
            else: nm = i.filename.encode("cp437").decode("cp949", "replace")
            s.names[nm.split("/")[-1]] = i.filename
        cat = s.table(1); r = cat.rows()
        s.catalog = dict(zip(r["Name"], r["_oid"]))   # 표 이름 -> 번호 (OBJECTID = 파일 번호)

    def table(s, num):
        base = f"a{num:08x}"
        return Table(s.z.read(s.names[base + ".gdbtable"]), s.z.read(s.names[base + ".gdbtablx"]))

    def frame(s, name, cols=None):
        t = s.table(s.catalog[name]); r = t.rows(cols); df = pd.DataFrame(r)
        for f in t.fields:
            if f["type"] == 7 and f["name"] in df:
                xy = df[f["name"]].values
                df["_gx"] = [v[0] if v else np.nan for v in xy]; df["_gy"] = [v[1] if v else np.nan for v in xy]; df = df.drop(columns=[f["name"]])
        return df
