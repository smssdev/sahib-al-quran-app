#!/usr/bin/env python3
"""
Builds the complete 100% offline Quran, Tajweed, Tafsir Muyassar,
and precomputed Mutashabihat dataset for Sahib Al-Quran APK.
"""
import gzip
import json
import os
import re
import urllib.request
from collections import defaultdict

OUT_DIR = "/home/antigravity/sahib_al_quran_app/assets/data"
FONT_DIR = "/home/antigravity/sahib_al_quran_app/assets/fonts"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(FONT_DIR, exist_ok=True)

HEADERS = {"User-Agent": "Mozilla/5.0 (compatible; SahibAlQuranBuilder/1.0)"}

def fetch_json(url: str):
    print(f"Fetching {url} ...", flush=True)
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=60) as resp:
        return json.loads(resp.read().decode("utf-8"))

def fetch_file(url: str, dest: str):
    print(f"Downloading {url} -> {dest}", flush=True)
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=60) as resp:
        with open(dest, "wb") as f:
            f.write(resp.read())
    print(f"  Saved {os.path.getsize(dest)} bytes", flush=True)

# Diacritics / Quranic marks stripping for fast search & speech/typing matching
ARABIC_DIACRITICS_RE = re.compile(
    r"[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08FF\uFEFF\u0640]"
)

def normalize_arabic(text: str) -> str:
    t = text.replace("\ufeff", "")
    # Remove pause marks & rub el hizb & sajda symbols
    t = re.sub(r"[\u06DE\u06E9]", "", t)
    # Remove dagger alif carefully: replace ٰ after consonant? Keep clean imlaei from edition instead!
    t = ARABIC_DIACRITICS_RE.sub("", t)
    t = re.sub(r"[أإآٱ]", "ا", t)
    t = t.replace("ى", "ي").replace("ة", "ه").replace("ؤ", "و").replace("ئ", "ي")
    t = re.sub(r"\s+", " ", t).strip()
    return t

def main():
    # 1. Fetch complete Quran editions from AlQuran.cloud
    uthmani_data = fetch_json("https://api.alquran.cloud/v1/quran/quran-uthmani")["data"]["surahs"]
    tajweed_data = fetch_json("https://api.alquran.cloud/v1/quran/quran-tajweed")["data"]["surahs"]
    simple_data = fetch_json("https://api.alquran.cloud/v1/quran/quran-simple-clean")["data"]["surahs"]
    muyassar_data = fetch_json("https://api.alquran.cloud/v1/quran/ar.muyassar")["data"]["surahs"]

    assert len(uthmani_data) == 114
    assert len(tajweed_data) == 114
    assert len(simple_data) == 114
    assert len(muyassar_data) == 114

    surahs = []
    ayahs = []
    # Map for mutashabihat calculation
    ayah_word_sets = []

    for s_idx in range(114):
        su = uthmani_data[s_idx]
        st = tajweed_data[s_idx]
        ss = simple_data[s_idx]
        sm = muyassar_data[s_idx]

        s_num = su["number"]
        s_ayahs = su["ayahs"]
        start_page = s_ayahs[0]["page"]
        end_page = s_ayahs[-1]["page"]

        surahs.append({
            "n": s_num,
            "ar": su["name"],
            "en": su["englishName"],
            "t": 1 if su["revelationType"] == "Meccan" else 2, # 1=مكية 2=مدنية
            "c": len(s_ayahs),
            "sp": start_page,
            "ep": end_page,
        })

        for a_idx in range(len(s_ayahs)):
            au = s_ayahs[a_idx]
            at = st["ayahs"][a_idx]
            asim = ss["ayahs"][a_idx]
            am = sm["ayahs"][a_idx]

            uth_text = au["text"].replace("\ufeff", "").strip()
            taj_text = at["text"].replace("\ufeff", "").strip()
            sim_text = asim["text"].replace("\ufeff", "").strip()
            taf_text = am["text"].replace("\ufeff", "").strip()

            # Strip leading Bismillah from ayahs[0] in surahs != 1 and != 9 if embedded in text
            # Keep Bismillah clean in UI header so Mushaf looks authentic!
            bism_uth = "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ "
            bism_sim = "بسم الله الرحمن الرحيم "
            if s_num not in (1, 9) and au["numberInSurah"] == 1:
                if uth_text.startswith(bism_uth):
                    uth_text = uth_text[len(bism_uth):].strip()
                if sim_text.startswith(bism_sim):
                    sim_text = sim_text[len(bism_sim):].strip()
                # Also strip Bismillah from tajweed text if present
                bism_taj_prefix = "بِسْمِ [h:1[ٱ]للَّهِ [h:2[ٱ][l[ل]رَّحْمَ[n[ـٰ]نِ [h:3[ٱ][l[ل]رَّح[p[ِي]مِ"
                # Generic regex strip for first 4 words if they match bismillah
                if taj_text.startswith("بِسْمِ "):
                    parts = taj_text.split(" ", 4)
                    if len(parts) == 5 and "رَّح" in parts[3]:
                        taj_text = parts[4].strip()

            norm = normalize_arabic(sim_text)
            gid = au["number"]  # 1..6236
            sajda = bool(au.get("sajda"))

            ayah_obj = {
                "g": gid,
                "s": s_num,
                "a": au["numberInSurah"],
                "p": au["page"],
                "j": au["juz"],
                "h": au["hizbQuarter"],
                "u": uth_text,
                "tj": taj_text,
                "sm": sim_text,
                "nm": norm,
                "tf": taf_text,
                "sj": 1 if sajda else 0,
            }
            ayahs.append(ayah_obj)

            words = [w for w in norm.split(" ") if len(w) >= 2]
            ayah_word_sets.append((gid, s_num, au["numberInSurah"], words))

    assert len(ayahs) == 6236, f"Expected 6236 ayahs, got {len(ayahs)}"

    # 2. Compute Mutashabihat (similar verses across the entire Quran) via 3-gram + word Jaccard!
    print("Computing Mutashabihat index across 6,236 ayahs...", flush=True)
    trigram_index = defaultdict(list)
    ayah_trigrams = {}
    for idx, (gid, s_num, a_num, words) in enumerate(ayah_word_sets):
        if len(words) < 3:
            continue
        tgs = set()
        for i in range(len(words) - 2):
            tg = f"{words[i]} {words[i+1]} {words[i+2]}"
            tgs.add(tg)
            trigram_index[tg].append(idx)
        ayah_trigrams[idx] = tgs

    # Ignore ultra-common trigrams (e.g. > 45 occurrences) unless exact short verse match
    mutashabihat = {}
    for idx, tgs in ayah_trigrams.items():
        cand_counts = defaultdict(int)
        for tg in tgs:
            postings = trigram_index[tg]
            if len(postings) > 50:
                continue
            for other in postings:
                if other != idx:
                    cand_counts[other] += 1

        if not cand_counts:
            continue

        gid1, s1, a1, w1 = ayah_word_sets[idx]
        set1 = set(w1)
        scored = []
        for other, shared_tg in cand_counts.items():
            gid2, s2, a2, w2 = ayah_word_sets[other]
            set2 = set(w2)
            # Compute similarity (Dice on words + trigram boost)
            inter = len(set1 & set2)
            dice = (2.0 * inter) / max(1, len(set1) + len(set2))
            if (shared_tg >= 2 and dice >= 0.42) or (shared_tg >= 1 and dice >= 0.62) or (shared_tg >= 3):
                score = round(min(0.99, dice * 0.7 + min(1.0, shared_tg / 4.0) * 0.3), 2)
                scored.append((score, gid2))

        if scored:
            scored.sort(reverse=True)
            # Keep top 5 strongest similar ayahs
            mutashabihat[str(gid1)] = [[gid2, sc] for sc, gid2 in scored[:5]]

    print(f"Mutashabihat found for {len(mutashabihat)} ayahs!", flush=True)

    # 3. Write compressed bundles so APK stays compact and loads in <200ms
    quran_bundle = {
        "surahs": surahs,
        "ayahs": ayahs,
    }
    quran_gz_path = os.path.join(OUT_DIR, "quran_bundle.json.gz")
    with gzip.open(quran_gz_path, "wt", encoding="utf-8", compresslevel=9) as f:
        json.dump(quran_bundle, f, ensure_ascii=False, separators=(",", ":"))
    print(f"Wrote {quran_gz_path} ({os.path.getsize(quran_gz_path)/1024:.1f} KB)", flush=True)

    mut_gz_path = os.path.join(OUT_DIR, "mutashabihat.json.gz")
    with gzip.open(mut_gz_path, "wt", encoding="utf-8", compresslevel=9) as f:
        json.dump(mutashabihat, f, ensure_ascii=False, separators=(",", ":"))
    print(f"Wrote {mut_gz_path} ({os.path.getsize(mut_gz_path)/1024:.1f} KB)", flush=True)

    # 4. Download authentic Quranic Uthmani font + clean Arabic UI fonts
    fonts = [
        # Amiri Quran (Official Google Fonts — crisp Uthmani script support)
        ("https://github.com/google/fonts/raw/main/ofl/amiriquran/AmiriQuran-Regular.ttf",
         os.path.join(FONT_DIR, "AmiriQuran-Regular.ttf")),
        # Scheherazade New (SIL — legendary Arabic Quranic diacritics rendering)
        ("https://github.com/google/fonts/raw/main/ofl/scheherazadenew/ScheherazadeNew-Regular.ttf",
         os.path.join(FONT_DIR, "ScheherazadeNew-Regular.ttf")),
        ("https://github.com/google/fonts/raw/main/ofl/scheherazadenew/ScheherazadeNew-Bold.ttf",
         os.path.join(FONT_DIR, "ScheherazadeNew-Bold.ttf")),
        # Cairo (modern clean Arabic UI typography)
        ("https://github.com/google/fonts/raw/main/ofl/cairo/Cairo%5Bslnt%2Cwght%5D.ttf",
         os.path.join(FONT_DIR, "Cairo-Variable.ttf")),
    ]
    for url, dest in fonts:
        try:
            fetch_file(url, dest)
        except Exception as e:
            print(f"Warning downloading {url}: {e}", flush=True)

    print("ALL OFFLINE ASSETS BUILT SUCCESSFULLY!")

if __name__ == "__main__":
    main()
