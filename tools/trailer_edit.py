"""The edit itself: which shot goes where, for how long, and the music under it."""
import os

F = 1.0 / 30.0  # one recorded frame, in seconds


def build(M):
    flow = lambda n: os.path.join(M.FLOW, n)
    card = lambda n: os.path.join(M.REC, "cards", n + ".png")
    rec = lambda n: os.path.join(M.REC, n + ".avi")
    e = M.Edit()

    # ---- studio logo (it carries its own sound)
    e.video(M.LOGO_MP4, 0.0, 9.6, cine=False, grade=False, fade_out=0.8)
    e.music(M.LOGO_MP4, 0.0, 0.0, 9.6, vol=0.9, fade_in=0.0, fade_out=0.8)
    e.black(0.5)

    # ---- cold open: slow, letterboxed, quiet
    story_at = e.t
    e.card(card("n1"), 2.8)
    e.video(flow("Witch_steals_star_from_sky_40d0843a.mp4"), 1.2, 5.0, zoom=1.05)
    e.card(card("n2"), 3.0)
    e.video(flow("Witch_rises_from_frozen_throne_304670e0.mp4"), 0.4, 4.2, zoom=1.04)
    e.card(card("n3"), 2.6)
    e.video(rec("vista_village"), 106 * F + 0.8, 4.6)
    e.video(rec("vista_pines"), 106 * F + 1.5, 3.6)
    e.video(flow("Ice_citadel_on_mountain_peak_603f28dc.mp4"), 1.0, 3.6, zoom=1.06)
    e.video(rec("vista_citadel"), 106 * F + 3.0, 3.6, fade_out=0.6)
    e.music(os.path.join(M.MUSIC, "story.ogg"), story_at, 2.0, e.t - story_at, vol=1.0, fade_in=1.5, fade_out=1.6)

    # ---- the beat: silence, then the tagline lands with the drums
    e.black(0.7)
    hit = e.t
    e.card(card("t1"), 1.5, fade=0.15, scale_to=1.08)
    e.music(os.path.join(M.SFX, "slam.wav"), hit, 0.0, 1.5, vol=1.0, fade_in=0.0, fade_out=0.6)
    e.video(rec("raider"), 360 * F, 3.2, sfx_vol=0.9)
    e.music(os.path.join(M.SFX, "slam.wav"), e.t, 0.0, 1.2, vol=0.9, fade_in=0.0, fade_out=0.5)
    e.card(card("t2"), 1.3, fade=0.15, scale_to=1.08)

    # ---- gameplay montage on the boss theme
    e.video(rec("play_1-3_3"), 150 * F, 3.4, cine=False, sfx_vol=0.85)
    e.video(rec("play_2-2_3"), 175 * F, 2.4, cine=False, sfx_vol=0.85)
    e.video(rec("cheer"), 317 * F + 0.9, 2.4, sfx_vol=0.9)
    e.video(flow("Santa_Claus_and_elf_camping_6974b9e7.mp4"), 2.2, 3.0)
    beacons = e.t
    e.card(card("t3"), 1.7, fade=0.15, scale_to=1.08)
    e.music(os.path.join(M.SFX, "beacon_ignite.wav"), beacons, 0.0, 1.7, vol=0.9, fade_in=0.0, fade_out=0.5)
    e.video(rec("play_2-2_3"), 735 * F, 2.4, cine=False, sfx_vol=0.85)
    e.video(rec("play_3-4_4"), 190 * F, 2.4, cine=False, sfx_vol=0.85)
    e.video(rec("finish_1-4"), 190 * F, 2.6, cine=False, sfx_vol=0.85, speed=0.6)
    e.video(rec("play_1-3_3"), 1110 * F, 2.4, cine=False, sfx_vol=0.85)
    e.video(rec("play_3-4_4"), 975 * F, 2.4, cine=False, sfx_vol=0.85)
    e.video(rec("finish_1-4"), 385 * F, 2.8, cine=False, sfx_vol=0.85)
    e.video(rec("play_3-4_4"), 1470 * F, 2.8, cine=False, sfx_vol=0.9, speed=0.7)
    e.music(os.path.join(M.MUSIC, "boss.ogg"), hit, 54.0, e.t - hit + 0.2, vol=0.95, fade_in=0.05, fade_out=0.4)

    # ---- the star breaks free, the dawn comes back
    dawn = e.t
    e.video(flow("Star_bursting_from_ice_c82fc83f.mp4"), 1.0, 4.0)
    e.card(card("t4"), 2.2, fade=0.3)
    e.video(flow("Sunrise_over_snowy_Alpine_village_65d7dec0.mp4"), 0.0, 5.6, zoom=1.05)
    e.card(card("logo"), 5.6, fade=0.6, bg_clip=flow("Sunrise_over_snowy_Alpine_village_65d7dec0.mp4"), bg_start=2.4, scale_to=1.05)
    e.card(card("end"), 4.5, fade=0.6)
    e.music(os.path.join(M.MUSIC, "title.ogg"), dawn, 140.0, e.t - dawn, vol=1.0, fade_in=0.4, fade_out=2.5)

    os.makedirs(os.path.join(M.ROOT, "build"), exist_ok=True)
    e.render(os.path.join(M.ROOT, "build", "MerrySling_TheLongNight_Trailer.mp4"))
