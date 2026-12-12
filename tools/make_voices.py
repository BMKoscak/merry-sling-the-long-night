"""Generate all voice lines with free Microsoft neural voices (edge-tts). python tools/make_voices.py <out_dir>"""
import asyncio, sys, os, edge_tts
OUT = sys.argv[1]
CAST = {  # voice, rate, pitch
    "Narrator": ("en-GB-RyanNeural", "-10%", "-6Hz"),
    "Santa": ("en-US-ChristopherNeural", "-6%", "-14Hz"),
    "Perchta": ("en-GB-SoniaNeural", "-14%", "-8Hz"),
    "elf": ("en-IE-ConnorNeural", "+10%", "+28Hz"),
    "reindeer": ("en-US-EricNeural", "+4%", "-4Hz"),
    "gingerbread": ("en-US-AnaNeural", "+6%", "+6Hz"),
    "snowman": ("en-AU-WilliamNeural", "-6%", "-8Hz"),
}
LINES = {
    "narr_intro_1": ("Narrator", "Last winter, Krampus was beaten, and every stolen present went home."),
    "narr_intro_2": ("Narrator", "Then came the longest night of the year... and the sun never rose."),
    "narr_intro_3": ("Narrator", "Under the mountain, Krampus's mother woke up. Perchta, the winter witch."),
    "perchta_intro": ("Perchta", "My son was too soft. I will not be. The Star is mine... and the dawn with it."),
    "santa_intro_1": ("Santa", "Three beacons stand between that witch and a night that never ends."),
    "santa_intro_2": ("Santa", "We light them one at a time. Load the sling!"),
    "narr_pines_1": ("Narrator", "The Hearth Beacon is burning again. Past it, the pines are thick with frost."),
    "narr_pines_2": ("Narrator", "Ginger has come to help. Shades build with ice here, and ice doesn't burn."),
    "narr_peak_1": ("Narrator", "Two beacons are lit. High above the clouds, Perchta's citadel catches the moonlight."),
    "narr_peak_2": ("Narrator", "Frostbert waits on the pass. He says he isn't afraid of the cold."),
    "narr_finale_1": ("Narrator", "The witch is gone. The Solstice Star climbs back into the sky."),
    "narr_finale_2": ("Narrator", "And for the first time in a very long night... the sun came up over the valley."),
    "santa_finale": ("Santa", "Merry Christmas, everyone. Now let's get some sleep. Ho ho ho!"),
    "narr_beacon_hearth": ("Narrator", "One more light against the dark."),
    "narr_beacon_pines": ("Narrator", "Another beacon burns. The night is getting shorter."),
    "narr_beacon_peak": ("Narrator", "The last beacon burns. Perchta has nowhere left to hide."),
    "perchta_taunt_1": ("Perchta", "Little lights... gone out in my long dark."),
    "perchta_taunt_2": ("Perchta", "Every dawn ends. I am what comes after."),
    "perchta_taunt_3": ("Perchta", "Stack the ice higher, my shades!"),
    "perchta_taunt_4": ("Perchta", "You will freeze before the sun ever comes back."),
    "bark_lose": ("Santa", "The dark holds... for now."),
    "bark_santa_launch_1": ("Santa", "Ho ho, here we go!"), "bark_santa_launch_2": ("Santa", "Special delivery!"), "bark_santa_launch_3": ("Santa", "Ho ho HO!"),
    "bark_santa_ability": ("Santa", "Yule... SLAM!"),
    "bark_elf_launch_1": ("elf", "Wheeee!"), "bark_elf_launch_2": ("elf", "Tinker, away!"), "bark_elf_launch_3": ("elf", "Watch this!"),
    "bark_elf_ability": ("elf", "Split up, lads!"),
    "bark_reindeer_launch_1": ("reindeer", "Full gallop!"), "bark_reindeer_launch_2": ("reindeer", "On, Blitzen!"), "bark_reindeer_launch_3": ("reindeer", "Make way!"),
    "bark_reindeer_ability": ("reindeer", "Comet DASH!"),
    "bark_gingerbread_launch_1": ("gingerbread", "Run, run, as fast as I can!"), "bark_gingerbread_launch_2": ("gingerbread", "Hot from the oven!"), "bark_gingerbread_launch_3": ("gingerbread", "Crunch time!"),
    "bark_gingerbread_ability": ("gingerbread", "Spice... BURST!"),
    "bark_snowman_launch_1": ("snowman", "Chill out!"), "bark_snowman_launch_2": ("snowman", "Here comes the cold front!"), "bark_snowman_launch_3": ("snowman", "Brrr-illiant!"),
    "bark_snowman_ability": ("snowman", "Flash... FREEZE!"),
}
async def one(k, who, text):
    v, rate, pitch = CAST[who]
    p = os.path.join(OUT, k + ".mp3")
    if os.path.exists(p): return
    await edge_tts.Communicate(text, v, rate=rate, pitch=pitch).save(p)
async def main():
    sem = asyncio.Semaphore(6)
    async def guarded(k, w, t):
        async with sem:
            for attempt in range(3):
                try: return await one(k, w, t)
                except Exception as e: print('retry', k, e)
    await asyncio.gather(*[guarded(k, w, t) for k, (w, t) in LINES.items()])
asyncio.run(main())
print(len(os.listdir(OUT)), 'files')
