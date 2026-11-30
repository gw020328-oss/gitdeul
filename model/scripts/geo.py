"""지리 도구 없이 쓰는 작은 도구들: 위경도 -> TM 좌표, SHP/DBF 읽기.
좌표계: EPSG:5179 (UTM-K, 팜맵), EPSG:5186 (중부원점, 내륙습지). 둘 다 GRS80 타원체의 횡메르카토르."""
import math, struct, numpy as np

A = 6378137.0; F = 1 / 298.257222101; E2 = F * (2 - F); EP2 = E2 / (1 - E2)
TM = {5179: dict(lat0=38.0, lon0=127.5, k0=0.9996, fe=1_000_000.0, fn=2_000_000.0),
      5186: dict(lat0=38.0, lon0=127.0, k0=1.0, fe=200_000.0, fn=600_000.0)}

def _merid(phi):
    e2, e4, e6 = E2, E2 ** 2, E2 ** 3
    return A * ((1 - e2 / 4 - 3 * e4 / 64 - 5 * e6 / 256) * phi - (3 * e2 / 8 + 3 * e4 / 32 + 45 * e6 / 1024) * np.sin(2 * phi)
                + (15 * e4 / 256 + 45 * e6 / 1024) * np.sin(4 * phi) - (35 * e6 / 3072) * np.sin(6 * phi))

def to_tm(lat, lon, epsg):
    """위경도(도) -> (x, y) 미터. Snyder(1987)의 횡메르카토르 식."""
    p = TM[epsg]; phi = np.radians(np.asarray(lat, float)); lam = np.radians(np.asarray(lon, float)); lam0 = math.radians(p["lon0"])
    N = A / np.sqrt(1 - E2 * np.sin(phi) ** 2); T = np.tan(phi) ** 2; C = EP2 * np.cos(phi) ** 2; Aa = (lam - lam0) * np.cos(phi)
    M = _merid(phi); M0 = _merid(math.radians(p["lat0"]))
    x = p["k0"] * N * (Aa + (1 - T + C) * Aa ** 3 / 6 + (5 - 18 * T + T ** 2 + 72 * C - 58 * EP2) * Aa ** 5 / 120)
    y = p["k0"] * (M - M0 + N * np.tan(phi) * (Aa ** 2 / 2 + (5 - T + 9 * C + 4 * C ** 2) * Aa ** 4 / 24 + (61 - 58 * T + T ** 2 + 600 * C - 330 * EP2) * Aa ** 6 / 720))
    return x + p["fe"], y + p["fn"]

def read_dbf(buf, fields=None, encoding="cp949"):
    """DBF 바이트 -> {열 이름: 값 목록}. fields 가 있으면 그 열만."""
    nrec, hlen, rlen = struct.unpack("<IHH", buf[4:12]); fl, off = {}, 1
    for k in range((hlen - 33) // 32):
        d = buf[32 + 32 * k: 64 + 32 * k]
        if d[0] == 0x0D: break
        nm = d[:11].split(b"\x00")[0].decode(encoding, "replace"); fl[nm] = (off, d[16], chr(d[11])); off += d[16]
    rec = np.frombuffer(buf, dtype=np.uint8, count=nrec * rlen, offset=hlen).reshape(nrec, rlen)
    out = {}
    for nm, (o, L, t) in fl.items():
        if fields is not None and nm not in fields: continue
        raw = rec[:, o:o + L].tobytes(); vals = [raw[i * L:(i + 1) * L].decode(encoding, "replace").strip() for i in range(nrec)]
        if t in "NF": vals = np.array([float(v) if v not in ("", "*") else np.nan for v in vals])
        out[nm] = vals
    return out, list(fl)

def iter_polygons(buf):
    """SHP(면) 바이트 -> (번호, [고리 좌표 배열...]) 를 차례로 낸다."""
    pos = 100; i = 0; n = len(buf)
    while pos + 8 <= n:
        clen = struct.unpack(">i", buf[pos + 4:pos + 8])[0] * 2; st = struct.unpack("<i", buf[pos + 8:pos + 12])[0] if clen >= 4 else 0
        if st in (5, 15, 25):
            npart, npt = struct.unpack("<2i", buf[pos + 44:pos + 52])
            parts = list(struct.unpack(f"<{npart}i", buf[pos + 52:pos + 52 + 4 * npart])) + [npt]
            pts = np.frombuffer(buf, dtype="<f8", count=2 * npt, offset=pos + 52 + 4 * npart).reshape(npt, 2)
            yield i, [pts[a:b] for a, b in zip(parts[:-1], parts[1:])]
        else:
            yield i, []
        pos += 8 + clen; i += 1

def poly_area_centroid(rings):
    """고리들 -> (넓이 m², 중심 x, 중심 y). 구멍은 방향이 반대라 넓이가 빠진다(부호 있는 넓이의 합)."""
    At = 0.0; cx = 0.0; cy = 0.0
    for r in rings:
        x, y = r[:, 0], r[:, 1]; x1, y1 = np.roll(x, -1), np.roll(y, -1); cr = x * y1 - x1 * y
        a = cr.sum() / 2
        if a == 0: continue
        At += a; cx += ((x + x1) * cr).sum() / 6; cy += ((y + y1) * cr).sum() / 6
    if At == 0:
        r = rings[0] if rings else np.zeros((1, 2)); return 0.0, float(r[:, 0].mean()), float(r[:, 1].mean())
    return abs(At), cx / At, cy / At
