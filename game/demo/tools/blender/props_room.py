"""농막의 방 가구

집 세션(gitdeul_house 의 game/demo/js/room.js)이 three.js 코드로 지은 가구를 같은 크기, 같은 빛깔로 옮겼다.
무늬 그림(벽돌, 나뭇결, 이불 무늬, 깔개의 땋은 결)은 쓰지 않고 큰 빛깔 덩이로 나눴다.
모두 실제 크기(미터), 발밑 가운데가 원점, 앞(사람이 쓰는 쪽)은 블렌더의 -Y(게임의 +Z).
불빛이 나는 곳(난로 유리와 불, 등불 유리, 창유리)은 gd_glow 재질이다.
"""
import math
from mathutils import Vector
from kit import Prop
from palette import ROOM as R, FIELD as F


def stove():
    """화목난로. 무쇠 몸통(0.48 x 0.46 x 0.3m), 다리 넷, 윗판, 불이 보이는 앞 유리, 연통(1.2m 까지), 윗판의 청록 주전자, 밑의 돌판(0.95m).
    방의 왼쪽 뒤 구석에 비스듬히 놓인다(room.js 의 STOVE)."""
    p = Prop('stove', seed=301, ao=(0, 0.3, 0.8), grad=0.08)
    p.box((.95, .95, .04), loc=(0, 0, 0), bevel=.012, seg=2, color=R['slate'])            # 돌판
    for x, y in ((-.17, -.15), (.17, -.15), (-.17, .15), (.17, .15)):
        p.cyl(.022, .016, .14, loc=(x, y, .04), sides=8, bevel=.006, color=R['iron'])
    p.box((.48, .3, .46), loc=(0, .06, .14), bevel=.025, seg=2, color=R['iron'])            # 몸통
    p.box((.48, .14, .12), loc=(0, -.15, .52), bevel=.02, seg=2, color=R['iron'])           # 앞 틀 위
    p.box((.48, .14, .14), loc=(0, -.15, .18), bevel=.02, seg=2, color=R['iron'])           # 앞 틀 아래
    for sx in (-1, 1):
        p.box((.11, .14, .22), loc=(sx * .185, -.15, .31), bevel=.015, seg=2, color=R['iron'])
    p.box((.26, .03, .2), loc=(0, -.17, .32), bevel=.008, seg=1, color=R['fire'], glow=True, ao=False)    # 불이 보이는 유리
    for i in range(3):                                                                        # 유리 너머 장작
        p.cyl(.022, .022, .2, loc=(-.1, -.12 + i * .02, .34 + (i == 1) * .03), rot=(0, math.pi / 2, (i - 1) * .3), sides=7, bevel=0, color=R['ember'], glow=True, ao=False)
    p.box((.54, .48, .035), loc=(0, 0, .6), bevel=.012, seg=2, color=R['iron_edge'])        # 윗판
    p.box((.025, .025, .06), loc=(.2, -.25, .35), bevel=.008, seg=1, color=R['brass'], ao=False)          # 손잡이
    p.cyl(.065, .065, .62, loc=(0, .06, .63), sides=12, bevel=.0, color=R['iron'])          # 연통
    p.cyl(.075, .075, .04, loc=(0, .06, .64), sides=12, bevel=.01, color=R['iron_edge'])
    p.cyl(.075, .075, .03, loc=(0, .06, 1.2), sides=12, bevel=.01, color=R['iron_edge'])
    ke = Vector((-.07, -.03, .635))                                                           # 주전자
    p.lathe([(0, 0), (.07, 0), (.085, .02), (.088, .06), (.075, .1), (.045, .125), (.02, .13), (.018, .145), (0, .148)], sides=16, loc=ke, color=R['enamel'], grad=.15, ao=False)
    p.tube([ke + Vector((.07, 0, .04)), ke + Vector((.12, 0, .08)), ke + Vector((.15, 0, .13))], [.014, .011, .009], sides=6, tip=False, color=R['enamel'], ao=False)
    p.tube([ke + Vector((-.055, 0, .12)), ke + Vector((0, 0, .2)), ke + Vector((.055, 0, .12))], .007, sides=5, tip=False, color=R['iron'], ao=False)
    p.collider((.6, .55, .65))
    return p.finish(budget=1400)


def rocking_chair():
    """흔들의자. 둥글게 휜 흔들 다리 둘, 다리 넷, 앉는 판과 붉은 방석, 뒤로 기운 등받이(기둥 둘, 살 다섯, 휜 윗살), 팔걸이. 앞이 -Y."""
    p = Prop('rocking_chair', seed=311, ao=(0, 0.25, 0.8), grad=0.1)
    for sx in (-1, 1):                                                                        # 흔들 다리: 반지름 1.25m 의 활
        pts = []
        for i in range(9):
            a = -.36 + .72 * i / 8
            pts.append((sx * .23, math.sin(a) * 1.25, 1.25 - math.cos(a) * 1.25 + .02))
        p.tube(pts, .02, sides=6, flat=1.4, tip=True, color=R['oak_dark'])
    for x, y, h in ((-.23, -.17, .3), (.23, -.17, .3), (-.23, .19, .31), (.23, .19, .31)):
        p.cyl(.019, .016, h, loc=(x, y, .03), sides=7, bevel=.006, color=R['oak'])
    p.box((.52, .46, .045), loc=(0, .01, .32), bevel=.018, seg=2, color=R['oak'])           # 앉는 판
    p.box((.46, .42, .07), loc=(0, 0, .36), bevel=.03, seg=3, color=R['cushion'])           # 방석
    tilt = .2                                                                                 # 등받이: 뒤로 기움
    base = Vector((0, .21, .34))
    up = Vector((0, math.sin(tilt), math.cos(tilt)))
    for sx in (-1, 1):
        a, b = base + Vector((sx * .22, 0, 0)), base + Vector((sx * .22, 0, 0)) + up * .66
        p.tube([a, b], [.02, .017], sides=7, tip=True, color=R['oak'])
    for i in range(5):
        x = (i - 2) * .085
        a = base + Vector((x, .004 * (i - 2) ** 2, 0)) + up * .04
        p.tube([a, a + up * .56], [.011, .009], sides=5, tip=False, color=R['oak'])
    top = base + up * .63
    pts = [top + Vector((x, .25 * x * x, 0)) for x in (-.26, -.13, 0, .13, .26)]
    p.tube(pts, .035, sides=7, flat=.5, tip=True, color=R['oak'])                             # 휜 윗살
    for sx in (-1, 1):                                                                        # 팔걸이
        p.box((.05, .44, .03), loc=(sx * .25, 0, .545), bevel=.014, seg=2, color=R['oak'])
        p.cyl(.014, .012, .19, loc=(sx * .25, -.17, .36), sides=6, bevel=.004, color=R['oak'])
    p.collider((.56, .7, .95))
    return p.finish(budget=1400)


def bed():
    """침대. 나무 틀(0.94 x 1.92m), 살이 있는 머리판(0.92m)과 발판(0.58m), 요, 쪽빛 이불, 접은 홑청, 베개, 발치의 모포.
    이불 무늬와 모포의 체크는 큰 빛깔 띠로 줄였다. 머리는 +Y(뒤), 발치가 앞(-Y)."""
    p = Prop('bed', seed=321, ao=(0, 0.2, 0.82), grad=0.08)
    bw, bl = .94, 1.92
    p.box((bw, bl, .2), loc=(0, 0, .1), bevel=.02, seg=2, color=R['oak'])                    # 틀
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((.07, .07, .2), loc=(sx * (bw / 2 - .04), sy * (bl / 2 - .04), 0), bevel=.012, seg=1, color=R['oak_dark'])
    hy = bl / 2 - .03                                                                         # 머리판
    for sx in (-1, 1):
        p.box((.07, .07, .92), loc=(sx * (bw / 2 - .035), hy, 0), bevel=.014, seg=2, color=R['oak_dark'])
    p.box((bw, .05, .07), loc=(0, hy, .845), bevel=.014, seg=2, color=R['oak'])
    p.box((bw - .1, .035, .05), loc=(0, hy, .495), bevel=.01, seg=1, color=R['oak'])
    for i in range(5):
        p.box((.05, .025, .32), loc=((i - 2) * .16, hy, .54), bevel=.008, seg=1, color=R['oak'])
    fy = -bl / 2 + .03                                                                        # 발판
    for sx in (-1, 1):
        p.box((.07, .07, .58), loc=(sx * (bw / 2 - .035), fy, 0), bevel=.014, seg=2, color=R['oak_dark'])
    p.box((bw, .05, .06), loc=(0, fy, .53), bevel=.014, seg=2, color=R['oak'])
    p.box((bw - .1, .035, .045), loc=(0, fy, .3175), bevel=.01, seg=1, color=R['oak'])
    for i in range(5):
        p.box((.045, .022, .2), loc=((i - 2) * .16, fy, .35), bevel=.007, seg=1, color=R['oak'])
    p.box((bw - .06, bl - .1, .16), loc=(0, 0, .29), bevel=.05, seg=3, color=R['sheet'])    # 요
    p.box((bw + .02, bl - .5, .1), loc=(0, -.2, .43), bevel=.045, seg=3, color=R['quilt'])  # 이불
    for k in (-1, 1):                                                                         # 이불의 누빈 줄 (넓은 띠 둘)
        p.box((bw + .03, .05, .1), loc=(0, -.2 + k * .35, .432), bevel=.02, seg=2, color=R['quilt_light'], grad=0)
    p.box((bw + .02, .26, .06), loc=(0, bl / 2 - .55, .47), bevel=.03, seg=2, color=R['sheet'])     # 접은 홑청
    p.box((bw - .08, .22, .05), loc=(0, bl / 2 - .52, .515), bevel=.025, seg=2, color=R['quilt'])
    p.box((.62, .34, .13), loc=(0, bl / 2 - .24, .455), rot=(.12, 0, 0), bevel=.06, seg=3, color=R['pillow'])   # 베개
    p.box((bw + .04, .42, .07), loc=(0, -bl / 2 + .3, .515), bevel=.035, seg=2, color=R['blanket'])            # 모포
    for k, c in ((-.1, R['blanket_red']), (.1, R['blanket_blue'])):
        p.box((bw + .05, .06, .07), loc=(0, -bl / 2 + .3 + k, .517), bevel=.02, seg=2, color=c, grad=0)
    p.collider((bw, bl, .55))
    return p.finish(budget=2000)


def rug():
    """땋은 타원 깔개. 고리마다 빛깔이 바뀌는 여덟 빛깔(무늬 그림 대신 고리 하나하나가 덩어리). 1.72 x 1.2m, 두께 1.5cm."""
    p = Prop('rug', seed=331, ao=(0, 0.01, 1.0), grad=0.0, tint_noise=0.02)
    cols = [R['rug%d' % i] for i in range(1, 9)]
    n = 10
    for r in range(n, 0, -1):
        f, f0 = r / n, (r - 1) / n
        h = .012 + .004 * (1 - f)
        prof = [(f0, h), (f * .985, h), (f, h * .6), (f * .995, 0), (f0, 0)] if r > 1 else [(0, h), (f * .985, h), (f, h * .6), (f * .995, 0), (0, 0)]
        p.lathe(prof, sides=40, color=cols[(n - r) % len(cols)], grad=0, ao=False)
    import bmesh
    for P in p.parts:                                                                         # 타원으로 눌러 편다 (반지름 1 의 원 -> 0.86 x 0.6m)
        bmesh.ops.scale(P['bm'], vec=Vector((.86, .6, 1)), verts=P['bm'].verts[:])
    return p.finish(budget=1000)


def window():
    """창. 뒷벽에 붙는 나무 창(폭 0.82m, 높이 0.96~1.74m), 십자 살, 창턱, 커튼 둘(묶임), 커튼 봉, 창턱의 화분과 찻잔.
    원점은 창 가운데 아래의 바닥(방 바닥 높이). 벽면이 y=0, 방 쪽이 -Y. 유리는 gd_glow(밤에 바깥이 어두워지면 끄고, 낮에는 바깥 빛)."""
    p = Prop('window', seed=341, ao=(0, 0.01, 1.0), grad=0.06)
    p.float_ok = True
    ww, y0, y1, fb, fm = .82, .96, 1.74, .055, .03
    wh, fy = y1 - y0, (y0 + y1) / 2
    p.box((ww - fb, .02, wh - fb), loc=(0, .02, y0 + fb / 2), bevel=.004, seg=1, color=R['glass'], glow=True, ao=False)
    p.box((ww, .07, fb), loc=(0, 0, y0), bevel=.008, seg=1, color=R['oak'])
    p.box((ww, .07, fb), loc=(0, 0, y1 - fb), bevel=.008, seg=1, color=R['oak'])
    for sx in (-1, 1):
        p.box((fb, .07, wh), loc=(sx * (ww / 2 - fb / 2), 0, y0), bevel=.008, seg=1, color=R['oak'])
    p.box((fm, .05, wh - fb), loc=(0, 0, y0 + fb / 2), bevel=.006, seg=1, color=R['oak'])
    p.box((ww - fb, .05, fm), loc=(0, 0, fy - fm / 2), bevel=.006, seg=1, color=R['oak'])
    p.box((ww + .16, .24, .04), loc=(0, -.03, y0 - .04), bevel=.01, seg=2, color=R['oak'])           # 창턱
    p.box((ww + .1, .02, .05), loc=(0, -.13, y0 - .09), bevel=.006, seg=1, color=R['oak_dark'])
    p.cyl(.011, .011, ww + .34, loc=(-(ww + .34) / 2, -.07, y1 + .1), rot=(0, math.pi / 2, 0), sides=8, bevel=0, color=R['oak_dark'])    # 커튼 봉
    for sx in (-1, 1):
        p.blob(.02, loc=(sx * (ww / 2 + .19), -.07, y1 + .1), subdiv=2, wobble=0, color=R['oak_dark'], ao=False)
        # 커튼: 위는 넓게, 가운데를 묶어 잘록하고, 아래로 퍼진다
        prof = [(.0, y0 - .03), (.1, y0 - .02), (.11, y0 + .15), (.05, fy - .03), (.045, fy + .02), (.09, y1 - .1), (.11, y1 + .08), (0, y1 + .09)]
        p.lathe(prof, sides=10, loc=(sx * (ww / 2 + .03), -.06, 0), color=R['curtain'], grad=.05, ao=False)
        p.cyl(.06, .06, .03, loc=(sx * (ww / 2 + .03), -.06, fy - .04), sides=10, bevel=.008, color=F['straw_dark'], ao=False)   # 묶은 끈
    pg = Vector((-.22, -.06, y0))                                                              # 화분
    p.cyl(.045, .035, .08, loc=pg, sides=10, bevel=.01, color=R['pot'], ao=False)
    for i in range(6):
        a = i * 2.4
        p.blob(.03, loc=pg + Vector((math.cos(a) * .02, math.sin(a) * .02, .1 + (i % 3) * .015)), scale=(.6, .6, 1.6), rot=(math.sin(a) * .5, math.cos(a) * .5, 0), subdiv=1, wobble=.1, color=R['leaf'], ao=False)
    cp = Vector((.24, -.06, y0))                                                               # 찻잔
    p.cyl(.03, .025, .07, loc=cp, sides=10, bevel=.008, color=R['cream'], ao=False)
    p.tube([cp + Vector((.03, 0, .055)), cp + Vector((.05, 0, .038)), cp + Vector((.03, 0, .02))], .005, sides=4, tip=False, color=R['cream'], ao=False)
    return p.finish(budget=1400)


def oil_lamp():
    """등불. 놋쇠 받침, 유리 등피(gd_glow), 둘레의 가는 살 넷, 손잡이 고리. 높이 0.2m. 침대 옆 탁자 위에 놓인다."""
    p = Prop('oil_lamp', seed=351, ao=(0, 0.01, 1.0), grad=0.1)
    p.cyl(.055, .05, .02, sides=14, bevel=.006, color=R['brass'])
    p.cyl(.038, .032, .14, loc=(0, 0, .02), sides=14, bevel=.01, color=R['fire'], glow=True)
    p.cyl(.04, .04, .012, loc=(0, 0, .165), sides=14, bevel=.004, color=R['brass'])
    for a in (0, 1.57, 3.14, 4.71):
        p.cyl(.004, .004, .15, loc=(math.cos(a) * .043, math.sin(a) * .043, .02), sides=4, bevel=0, color=R['brass'])
    p.tube([(-.03, 0, .175), (0, 0, .21), (.03, 0, .175)], .004, sides=5, tip=False, color=R['brass'])
    return p.finish(budget=500)


def side_table():
    """침대 옆 작은 탁자. 다리 넷, 윗판(0.34 x 0.28m, 높이 0.53m), 아래 선반, 책 셋. 등불은 따로 얹는다(oil_lamp)."""
    p = Prop('side_table', seed=361, ao=(0, 0.2, 0.8), grad=0.08)
    for x, y in ((-.12, -.1), (.12, -.1), (-.12, .1), (.12, .1)):
        p.box((.035, .035, .5), loc=(x, y, 0), bevel=.008, seg=1, color=R['oak_dark'])
    p.box((.34, .28, .035), loc=(0, 0, .4975), bevel=.01, seg=2, color=R['oak'])
    p.box((.3, .24, .02), loc=(0, 0, .17), bevel=.006, seg=1, color=R['oak'])
    p.box((.2, .15, .03), loc=(0, 0, .19), bevel=.006, seg=1, color=R['blanket_red'])
    p.box((.19, .14, .025), loc=(.01, 0, .22), rot=(0, 0, .1), bevel=.006, seg=1, color=R['quilt'])
    p.box((.16, .12, .022), loc=(-.07, -.05, .533), rot=(0, 0, -.3), bevel=.005, seg=1, color=R['blanket'])
    p.collider((.34, .28, .53))
    return p.finish(budget=600)


PROPS = [
    ('stove', stove, '화목난로'),
    ('rocking_chair', rocking_chair, '흔들의자'),
    ('bed', bed, '침대'),
    ('rug', rug, '깔개'),
    ('window', window, '창'),
    ('oil_lamp', oil_lamp, '등불'),
    ('side_table', side_table, '침대 옆 탁자'),
]
