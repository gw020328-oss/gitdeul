"""깃들 네 구역의 빛깔표. docs/그림_방향.md 의 표와 같은 값이다. 한쪽을 고치면 다른 쪽도 고친다.

값은 눈에 보이는 색(sRGB)이다. 구역마다 몇 가지로 좁혔다.
- 물건: 물건을 칠하는 빛깔. 한 물건은 이 가운데 두세 가지만 쓴다.
- 땅: 넓은 땅의 바탕과 그 변화.
- 하늘, 안개, 그늘: 게임의 빛(world3d.js 의 KEYS)을 맞출 때 쓴다. 그늘은 반구 빛의 아래쪽 빛깔이자 그림자에 스미는 빛깔이다.
- 먼 산: 가까운 겹에서 먼 겹 차례.
"""

FIELD = {        # 겨울 들녘: 볏짚 빛 들, 따뜻한 흰 눈, 보랏빛 그늘, 연보라 먼 산
    # 땅
    'ground': '#CDA769', 'ground_dark': '#A9834D', 'ground_light': '#E2C891', 'soil': '#8C6C57',
    'snow': '#F2EDE4', 'snow_shade': '#C3BBD5', 'ice': '#B9C9D3',
    # 물건
    'bark': '#6C5548', 'bark_dark': '#4E3F38', 'wood': '#9C7759', 'wood_dark': '#6F5243',
    'pine': '#4D6E5B', 'pine_dark': '#3A5449',
    'pine_light': '#64866A', 'pine_deep': '#2A4038', 'pine_bark': '#6E5042', 'twig': '#7A6658', 'dry_leaf': '#A8885C',
    'straw': '#D7B36D', 'straw_dark': '#B48E52', 'reed': '#D3B784', 'plume': '#EEDDBD',
    'shrub': '#86705A', 'shrub_dark': '#6C5A4B',
    'stone': '#9B939C', 'stone_dark': '#7B7283', 'concrete': '#9F978F', 'wrap': '#E9E2D6',
    'roof': '#6E6371', 'accent': '#B4553F',
    # 물건 디테일용 새 빛깔(GD-0 물건 새로 빚기)
    'wrap_hi': '#F0EAE0', 'wrap_crease': '#C7BFB4', 'wrap_dirty': '#9B8A72',
    'straw_light': '#E5C986', 'straw_deep': '#87673B', 'rope': '#8C6C42',
    'wood_light': '#B8916C', 'wood_weathered': '#7A6757',
    'iron_dark': '#49474C', 'iron_rust': '#785042', 'concrete_dark': '#7B756E', 'ceramic': '#DDD7CE',
    'stone_light': '#B4ADB3', 'stone_deep': '#5C5563', 'moss_dry': '#7B7D58',
    'roof_dark': '#504756', 'roof_light': '#857A8C',
    'vinyl_frame': '#7A7974', 'vinyl_crease': '#C7CECC', 'plaster_shade': '#DEC9AE',
    # 하늘과 빛
    'sky_top': '#A9BDD8', 'sky_low': '#F1D8C0', 'sun_day': '#FFE3C1', 'sun_dusk': '#FFAE78',
    'fog_day': '#E5D5C6', 'fog_dusk': '#E2B39B', 'shade': '#7D72A0',
    'far1': '#BBA2AE', 'far2': '#A08DAA', 'far3': '#C8BBCC',
}

STREAM = {       # 봄 냇가: 새 풀빛, 맑은 청록 물, 흰 자갈, 연분홍 꽃, 푸른 그늘
    'ground': '#A7C06E', 'ground_dark': '#7F9B55', 'ground_light': '#C9D98F', 'soil': '#9A8064',
    'water': '#5FA2A3', 'water_deep': '#3C7682', 'pebble': '#C9BFAE', 'pebble_dark': '#9E9384',
    'leaf': '#7FAE5A', 'leaf_dark': '#557F45', 'willow': '#A9C46A', 'bark': '#6F5A4A',
    'flower': '#F1C3CB', 'flower2': '#F4E3A1', 'wood': '#A07B5C', 'roof': '#6F7A8C', 'accent': '#C46A4E',
    'stone': '#B7ADB8', 'stone_dark': '#958A98', 'board': '#A8754F', 'post': '#7A5038', 'roof2': '#9C5A45', 'thatch': '#C9A66B', 'thatch_dark': '#A8854F', 'jar': '#784229', 'glass': '#6E8FA8', 'grass': '#8DB35A', 'concrete': '#B9B3A8', 'plaster': '#F2E6CF', 'flower_dark': '#D99AA8',
    # 봄 냇가 물건 디테일용 새 빛깔
    'willow_light': '#C6DA82', 'willow_dark': '#6B8F45', 'leaf_deep': '#345830', 'leaf_tip': '#A2C96A',
    'bark_deep': '#44352B', 'cherry_bark': '#5B423D',
    'flower_light': '#FBE4E8', 'flower_deep': '#C4778B', 'flower2_hi': '#FAF0B8', 'flower2_dark': '#D4B648',
    'stone_light': '#CFC6D0', 'stone_deep': '#655D6B', 'stone_wet': '#5B6264',
    'pebble_light': '#DDD4C5', 'pebble_deep': '#756C60',
    'concrete_dark': '#8E8A82', 'concrete_wet': '#6E746D', 'moss_wet': '#5A7B42',
    'wood_dark': '#6C4E39', 'wood_light': '#BF9772', 'board_alt': '#946543', 'plaster_shade': '#DFD1B8',
    'roof_dark': '#4E5868', 'roof_light': '#8692A5', 'roof2_dark': '#753E2E', 'roof2_light': '#B56E56',
    'thatch_light': '#DFC086', 'thatch_deep': '#7F6237', 'rope': '#8C6C42',
    'iron_dark': '#49474C', 'jar_lid': '#5B311D', 'log_end': '#E6B97D',
    'sky_top': '#A7CBE3', 'sky_low': '#EEF0DC', 'sun_day': '#FFF1D6', 'sun_dusk': '#FFC48E',
    'fog_day': '#E6ECD9', 'fog_dusk': '#EBC9A6', 'shade': '#6F82A8',
    'far1': '#9DB89C', 'far2': '#86A39A', 'far3': '#B5C7C0',
}

FOREST = {       # 여름 숲: 짙고 옅은 두 초록, 이끼, 회갈색 바위, 청록 그늘
    'ground': '#6E9A4E', 'ground_dark': '#4E7540', 'ground_light': '#9DBE64', 'soil': '#7A6550',
    'leaf': '#4F8A4A', 'leaf_dark': '#2F5E3F', 'leaf_light': '#86B45C', 'moss': '#8AAE58',
    'bark': '#5E4B40', 'rock': '#8F8C86', 'rock_dark': '#6C6B6E', 'water': '#4F9A98',
    'flower': '#E9D27A', 'wood': '#8D6B50', 'accent': '#C0573F',
    'pine': '#3E6B4E', 'pine_dark': '#2E5240', 'pine_bark': '#8A5A44', 'bark_warm': '#6E5442', 'bark_grey': '#77604F', 'dead_warm': '#857163', 'fern': '#6FA04E', 'cut': '#D2AE7E', 'dead': '#8E8078',
    # 여름 숲 물건 디테일용 새 빛깔
    'leaf_deep': '#204230', 'leaf_tip': '#9EC868', 'pine_light': '#54845E', 'pine_deep': '#1D382B',
    'bark_deep': '#3F322A', 'hornbeam_bark': '#847468', 'pine_bark_hi': '#A36B4E',
    'dead_light': '#A99C91', 'dead_deep': '#594D46', 'cut_heart': '#B58958',
    'moss_dark': '#56783C', 'rock_light': '#ABA7A0', 'rock_deep': '#4A4B4E',
    'wood_light': '#AE8B69', 'wood_dark': '#5B4333', 'rope': '#8C6C42',
    'fungus': '#C8B088', 'hole_dark': '#241B16',
    'sky_top': '#9CC6E2', 'sky_low': '#E3EED8', 'sun_day': '#FFF4DA', 'sun_dusk': '#FFC690',
    'fog_day': '#D5E3D0', 'fog_dusk': '#E2C7A2', 'shade': '#3F5E70',
    'far1': '#6F947F', 'far2': '#5E8380', 'far3': '#97B2AA',
}

COAST = {        # 가을 바닷가: 잿빛 갯벌, 밝은 모래, 붉은 칠면초, 황금 갈대, 보랏빛 그늘
    'ground': '#8B7768', 'ground_dark': '#6E5F57', 'ground_light': '#E2C99B', 'sand': '#E5CD9E',
    'water': '#6C97A2', 'water_deep': '#4D7586', 'saltwort': '#B4544A', 'reed': '#D8B67A',
    'pine': '#4C6A57', 'bark': '#6A5446', 'rock': '#9A8F8E', 'wood': '#9B7759', 'roof': '#6B6F82', 'accent': '#C9663F',
    'rock_dark': '#6F6572', 'pine_dark': '#3A5446', 'saltwort_dark': '#8E3B3C', 'stem': '#7E7A4C', 'hole': '#463B37', 'salt_purple': '#8C3A4E', 'salt_deep': '#6C2B3D', 'salt_young': '#A0574B', 'salt_low': '#7C6B44', 'aster': '#9C8BC4', 'dune_grass': '#B9B47E', 'net': '#5F7A7E', 'float': '#E0904A',
    'salt': '#F3F1EB', 'mud': '#7A6A60', 'wood_dark': '#6E5546', 'shell': '#E8DCCB', 'glasswort': '#8EA35A',
    # 가을 바닷가 물건 디테일용 새 빛깔
    'pine_light': '#62836B', 'pine_deep': '#253A30', 'bark_deep': '#42352D', 'bark_warm': '#7C624F',
    'rock_light': '#B5AAA8', 'rock_deep': '#4A434E', 'rock_wet': '#4D4B52',
    'reed_light': '#EBD39D', 'reed_dark': '#9E824F', 'plume': '#EFE0C1', 'plume_dark': '#C4AA80',
    'dune_light': '#D4CE98', 'dune_dark': '#7F7E52',
    'salt_bright': '#C95E50', 'glasswort_light': '#A9BC6F', 'glasswort_tip': '#C86448',
    'aster_light': '#BEB0DE', 'aster_deep': '#6F5E96', 'aster_core': '#E8C55A',
    'wood_light': '#BA9572', 'wood_wet': '#4E3F37', 'rope': '#B89B6B', 'rope_dark': '#7C6542',
    'net_dark': '#3B5257', 'net_light': '#7A969A', 'float_hi': '#F2A962', 'float_dark': '#B3662B',
    'salt_shade': '#D2D0CC', 'mud_dark': '#52453E', 'mud_light': '#9A887B',
    'sky_top': '#A9B9D2', 'sky_low': '#F2CFA6', 'sun_day': '#FFE6C2', 'sun_dusk': '#FFA66E',
    'fog_day': '#EAD3B9', 'fog_dusk': '#E6AD8E', 'shade': '#6E6489',
    'far1': '#B19A9F', 'far2': '#958AA3', 'far3': '#C6BCC8',
}

ROOM = {         # 농막의 방: 집 세션(gitdeul_house 의 room.js, objects3d.js)이 고른 빛깔을 따른다. 무늬 그림 대신 큰 빛깔 덩이로
    'oak': '#9E7249', 'oak_dark': '#6B4A2E', 'iron': '#2F2C30', 'iron_edge': '#3C383A', 'brass': '#B88E52', 'enamel': '#4A7C76',
    'cushion': '#A3573A', 'sheet': '#EDE7DB', 'pillow': '#E8DDC8', 'quilt': '#4A68A0', 'quilt_light': '#E9DEC4',
    'blanket': '#C7B28A', 'blanket_red': '#8F4330', 'blanket_blue': '#505A6B', 'slate': '#5E5A62', 'curtain': '#F1E8D6',
    'glass': '#8FA3BA', 'fire': '#F2A257', 'ember': '#C9542C', 'pot': '#A8603E', 'leaf': '#5E8A55', 'cream': '#EFE6D2',
    'rug1': '#8F5C47', 'rug2': '#D6CAB0', 'rug3': '#85898F', 'rug4': '#B39A70', 'rug5': '#7A5242', 'rug6': '#CCC2A8', 'rug7': '#807F6B', 'rug8': '#A88F7A',
    # 바깥 농막 (objects3d.js 의 house)
    'plaster': '#F5E3C4', 'board': '#B3734A', 'post': '#804F33', 'trim': '#9E6640', 'roof': '#756B8C', 'stone': '#B3A8B3',
    'door': '#A86E45', 'door2': '#9A613B', 'jar': '#784229', 'log': '#855739', 'log_end': '#E6B375', 'vinyl': '#E2E7E4', 'rib': '#9C9A94',
}

ZONES = {'field': FIELD, 'stream': STREAM, 'forest': FOREST, 'coast': COAST, 'room': ROOM}
