#!/usr/bin/env bash
#
# Build a reviewable, verbose audio-renaming Bash script.
#
# Dependencies:
#   bash, python3, ffprobe
#
# Usage:
#   bash build-audio-renames.sh [music-directory]
#
# Output:
#   audio-rename-plan.sh       Editable rename commands; preview by default.
#   audio-rename-review.txt    Ambiguities, collisions, missing metadata.
#
# Nothing in this builder renames your audio files.
# Tags and audio contents are never modified.
#
set -euo pipefail

command -v python3 >/dev/null 2>&1 || {
  printf 'ERROR: python3 is required.\n' >&2
  exit 1
}

command -v ffprobe >/dev/null 2>&1 || {
  printf 'ERROR: ffprobe is required.\n' >&2
  exit 1
}

MUSIC_DIR="${1:-.}"

# Replace this with your custom Python-compatible regular expression.
# Applied to the filename WITHOUT its audio extension.
#
# Default:
#   - nonempty artist and title
#   - exactly spaced primary separator
#   - no leading/trailing whitespace
#   - no underscores
#   - no filesystem path separators
#
# Additional " - " inside a legitimate song title is allowed.
export AUDIO_NAME_REGEX="${AUDIO_NAME_REGEX:-^[^/\\_\s](?:[^/\\_]*[^/\\_\s])? - [^/\\_\s](?:[^/\\_]*[^/\\_\s])?$}"

python3 - "$MUSIC_DIR" <<'PYTHON'
import collections
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import unicodedata

ROOT = Path(sys.argv[1]).expanduser().resolve()

if not ROOT.is_dir():
    raise SystemExit(f"Not a directory: {ROOT}")

EXTENSIONS = {
    ".mp3", ".flac", ".m4a", ".wav", ".ogg", ".opus",
    ".aac", ".aiff", ".aif", ".wma", ".alac", ".ape",
}

NAME_REGEX = re.compile(os.environ["AUDIO_NAME_REGEX"])

# Conservative defaults:
#
# Do not indiscriminately Title Case songs. That would damage deliberate
# styles such as "cardigan", "CHIHIRO", "ByTheSkinOfMyTeeth", and "i'm yours".
#
# When a recognized artist/title filename agrees with metadata, prefer
# the metadata title to repair apostrophes, truncated titles, etc.
PREFER_METADATA_TITLE = True

# Move collaborators into the artist list when the title identifies them.
# A qualifier such as "(Remix)" or "(Acoustic)" is retained.
MOVE_FEATURES_TO_ARTISTS = True

# Producer annotations are removed; producers are not automatically treated
# as performing artists.
REMOVE_PRODUCTION_CREDITS = True

# All sources that would map to the same destination are left untouched.
# Existing destinations are also left untouched.
SKIP_COLLISIONS = True

PLAN_PATH = ROOT / "audio-rename-plan.sh"
REVIEW_PATH = ROOT / "audio-rename-review.txt"

# --------------------------------------------------------------------
# Canonical artist spellings.
#
# This is intentionally editable. Branding can vary between releases.
# Unknown artists retain their metadata/filename capitalization.
# --------------------------------------------------------------------

CANONICAL_ARTISTS = """
$uicideboy$
$uNDOWN
070 Shake
10AGE
17 SEVENTEEN
1nonly
21 Savage
2Pac
2Scratch
A$AP Ant
A$AP Ferg
A$AP Nast
A$AP Rocky
A$AP Twelvyy
Abor & Tynna
Ace Volar
Addison Rae
Adele
AFELIA
AFOURTEEN
AKA Keyz
AK
Allan Kingdom
Anderson .Paak
Angèle
Ari Abdul
Ariana Grande
Ariane Roy
Artemas
ASAL
Askjell
ATLUS Sound Team
AURORA
Ava Max
Azumi Takahashi
Bad Bunny
BANKS
Bas
Basic Boy
BCee
Beamon
Beats By Luca
BETWEEN FRIENDS
Big Baby Tape
Big Moochie Grape
Big Roshi
Billie Eilish
Billie Marten
BlagoiBlago
BLESSED MANE
BONES
Boulevard Depo
Brennan Savage
CA7RIEL & Paco Amoroso
Calvin Harris
Camila Cabello
Caroline Rose
cat soup
Cautious Clay
Cheb Rabi
CHETTA
Chief Keef
Christine and the Queens
Clairo
Clams Casino
Clou
CMH
Coals
Cö shu Nie
CREAM SODA
Crimson Apple
DaBaby
Daft Punk
Damso
David Cronenberg
DEAN
Diamond Pistols
Diplo
Dizzee Rascal
DJ Purpleberry
DJ RONWOOD
DJ Suzy
DJ YUNG VAMP
Doja Cat
Don Toliver
Dr. Dre
Drew The Architect
Dua Lipa
Duckwrth
Dwele
Eddy Baker
Elita
Eric Bellinger
Etienne de Crécy
FKA twigs
Fleetwood Mac
FLOWERBOY
Frank Ocean
Fred again..
Freddie Dredd
FRIENDLY THUG 52 NGG
Frou Frou
Future
Gabito Ballesteros
GEMINI AALIYAH
Ginger Taylor
GONE.Fludd
Gorillaz
Goto Eight
Grimes
HAARPER
Hailee Steinfeld
Henning May
HXVRMXN
IC3PEAK
Ichiko Aoba
Imanbek
Imogen Heap
INSTASAMKA
INTERWORLD
Isabel LaRosa
Isaiah Rashad
IVOXYGEN
J Balvin
JAY-Z
Jeremih
JID
JME
Joji
Joost
Julia Romana
Junior H
Justin Timberlake
K.I.Z
Kalmi
Kanye West
Khalid
Killstation
kizaru
Kylof Söze
KXLLSWXTCH
L.I.T.A.
Lady Gaga
Lana Del Rey
Landon Cube
LEILAH
Letoa
Lida
Lil Darkie
lil god dan
Lil Nas X
Lil Peep
Lil Pump
Lil Skies
Lil Tracy
Lil Uzi Vert
Lil Wayne
Lotus Juice
Lorien Testard
Alice Duport-Percier
lucidbeatz
Lumi Athena
LXST CXNTURY
Lyson
madk1d
Magdalena Bay
Mai Lan
MARA
MARINA
Mattyeux
MAVI
MAYOT
Meimuna
MESSIAH!
Metro Boomin
MilleniumKid
Mitski
Monetochka
Mustard
Nafe Smallz
NBSPLV
Nessa Barrett
Nieman J
Nile Rodgers
No_4mat
NxxxxxS
ODESZA
Offset
Olivia Rodrigo
Otto Waalkes
PANTERA BLUE
Paris Paloma
Patrick Watson
Paul McCartney
Peso Pluma
Pharrell Williams
Phoebe Bridgers
PinkPantheress
PlaqueBoyMax
Playboi Carti
Pomme
Pouya
Project Pat
RAMIREZ
Rema
remi.fr
Roger Troutman
Rosa Walton
RÜFÜS DU SOL
RXLZQ
Sabrina Carpenter
SALUKI
ScHoolboy Q
Scally Milano
scarlxrd
Sepha
Shakewell
shygirl
Sidewalks and Skeletons
Silvana Estrada
Skepta
Ski Aggu
Skrillex
Smokepurpp
SOUDIERE
Sølv
SP4K
SZA
Taylor Swift
Teenage Disaster
The-Dream
The Marías
The Neighbourhood
The Weeknd
Theophilus London
ThxSoMch
Tiësto
Timbaland
Tom Odell
Travis Scott
Trippie Redd
Ty Dolla $ign
Tyga
Tyler, The Creator
VELA
Vincent Diamante
Wavy Jone$
WILLOW
Wisp
Wiz Khalifa
XXXTENTACION
YGTUT
Young Thug
Yung Lean
Zyra
Альянс
БЦХ
Глум
Иван Дорн
Катя Лель
Лиза Громова
Луна
Монеточка
Папин Олимпос
ПОЛМАТЕРИ
Пошлая Молли
Скриптонит
Слава КПСС
Татьяна Буланова
Хаски
тёмный принц
""".strip().splitlines()


def normalize_space(value):
    value = unicodedata.normalize("NFC", str(value or ""))
    return re.sub(r"\s+", " ", value).strip()


def key(value):
    return normalize_space(value).casefold()


CANON = {key(a): a for a in CANONICAL_ARTISTS}

ALIASES = {
    "suicide boys": "$uicideboy$",
    "suicideboys": "$uicideboy$",
    "suicideboy": "$uicideboy$",
    "uicideboy": "$uicideboy$",
    "suicide boy$": "$uicideboy$",
    "suicideboy$": "$uicideboy$",
    "haarper": "HAARPER",
    "bones": "BONES",
    "aurora": "AURORA",
    "kizaru": "kizaru",
    "кизару": "kizaru",
    "kizаru": "kizaru",  # Cyrillic а in the input.
    "gone.fludd": "GONE.Fludd",
    "charli xcx": "Charli XCX",
    "lilbubblegum": "lilbubblegum",
    "lil god dan": "lil god dan",
    "lil peep": "Lil Peep",
    "lil darkie": "Lil Darkie",
    "lxst cxntury": "LXST CXNTURY",
    "kxllswxtch": "KXLLSWXTCH",
    "bbnos": "bbno$",
    "bbno": "bbno$",
    "anderson paak": "Anderson .Paak",
    "jay z": "JAY-Z",
    "jay_z": "JAY-Z",
    "co shu nie": "Cö shu Nie",
    "solv": "Sølv",
    "青葉市子 [ichiko aoba]": "Ichiko Aoba",
    "пол маккартни": "Paul McCartney",
    "атласサウンドチーム": "ATLUS Sound Team",
    "アトラスサウンドチーム": "ATLUS Sound Team",
    "atlus game music": "ATLUS Sound Team",
    "poshlaya molly": "Пошлая Молли",
    "gloom": "Глум",
    "ariene roy": "Ariane Roy",
    "freddie-dredd": "Freddie Dredd",
    "boulevard_depo": "Boulevard Depo",
    "gemini_aaliyah": "GEMINI AALIYAH",
    "caroline_rose": "Caroline Rose",
    "ginger_taylor": "Ginger Taylor",
    "harrison_bdp": "Harrison BDP",
    "ace_volar": "Ace Volar",
    "no 4mat": "No_4mat",
}

# Because the requested naming rule forbids underscores, render this
# particular artist as "No 4mat" rather than keeping its underscore.
ALIASES["no_4mat"] = "No 4mat"
ALIASES["no 4mat"] = "No 4mat"

CANON.update({key(a): b for a, b in ALIASES.items()})

# --------------------------------------------------------------------
# Exact overrides for your supplied filenames.
#
# Format:
#   "original filename": ("artist / artist list", "song title")
#
# These take precedence over regex inference and metadata.
# They are also the safest place to edit questionable identifications.
# --------------------------------------------------------------------

OVERRIDES = {
    "$uNDOWN - Stray.wav.flac":
        ("$uNDOWN", "Stray"),

    "01 Hunting Shadows (Assassin's Creed.mp3":
        ("AURORA", "Hunting Shadows (Assassin's Creed)"),

    "01_Daft_Punk_ft_Pharrell_Williams_Get_Lucky_Radio_Edit_feat_Pharrell.flac":
        ("Daft Punk, Pharrell Williams, Nile Rodgers", "Get Lucky (Radio Edit)"),

    "03. Drivers License.flac":
        ("Olivia Rodrigo", "drivers license"),

    "06_Lorien_Testard,_Alice_Duport_Percier_Forgotten_Battlefied_Dualliste.mp3":
        ("Lorien Testard, Alice Duport-Percier",
         "Forgotten Battlefield - Dualliste"),

    "10_“I_Really_Want_to_Stay_at_Your_House”_by_Rosa_Walton_Let’s_Eat.flac":
        ("Rosa Walton", "I Really Want to Stay at Your House"),

    # The filename says COMO UN BEBÉ, but tags identify LA CANCIÓN.
    # Metadata is selected here. This entry is flagged in the review file.
    "1_8 - COMO UN BEBÉ - J Balvin  Bad Bunny  Mr Eazi (FLAC).flac":
        ("J Balvin, Bad Bunny", "LA CANCIÓN"),

    "1-Kanye-West-All-Day-LUUMGJ.flac":
        ("Kanye West, Theophilus London, Allan Kingdom, Paul McCartney",
         "All Day"),

    "2_5210746205742584666.mp3":
        ("Vierre Cloud", "moment"),

    "2_5267096752191711491.mp3":
        ("БЦХ, Монеточка", "Последняя дискотека"),

    "2_5366471454923698007.mp3":
        ("Jker", "tonight"),

    "4_5850442637718332948.mp3":
        ("Vanille", "Suivre le soleil"),

    "40. Sirène - Robe de Jour.flac":
        ("Lorien Testard, Alice Duport-Percier", "Sirène - Robe de Jour"),

    "aarne-big-baby-tape-aarne-supersonic.mp3":
        ("Aarne, Big Baby Tape", "Supersonic"),

    "Abor   Tynna - Winx Club.mp3":
        ("Abor & Tynna", "Winx Club"),

    "Aircraft - My Baby s Got to Go.mp3":
        ("Aircraft", "My Baby's Got to Go"),

    "ANGST II (feat. MAVI) - Мессия.m4a":
        ("MESSIAH!, MAVI", "ANGST II"),

    "Audemars Piguet _ Sodomy.mp3":
        ("Inteus", "Audemars Piguet ∕∕ Sodomy"),

    "bbnos-Diamond-Pistols-help-herself-320.mp3":
        ("bbno$, Diamond Pistols", "help herself"),

    # Tags identify the EP rather than the filename's obvious song title.
    "Big Shot Cream Soda - $uicideboy$  Shakewell (320).mp3":
        ("$uicideboy$, Shakewell", "Big Shot Cream Soda"),

    "BOULEVARD_DEPO_-_Hot_Wheels_feat_Hot_Sugar_80375546.mp3":
        ("Boulevard Depo, Hot Sugar", "Hot Wheels"),

    "Boulevard Depo-uglyhot - АЧЧА.mp3":
        ("Boulevard Depo, uglyhot", "АЧЧА"),

    "Boulevard Depo - Ни много ни мало (Prod.mp3":
        ("Boulevard Depo", "Ни много ни мало"),

    "Boulevard Depo - Я+СВАЯЛ.mp3":
        ("Boulevard Depo", "Я+СВАЯЛ"),

    "Brennan_Savage_–_Look_at_me_now.mp3":
        ("Brennan Savage", "Look at Me Now"),

    "Burnout   Boulevard Depo.mp3":
        ("Boulevard Depo", "BURNOUT"),

    "Ce_nest_pas_de_la_chance.mp3":
        ("Ariane Roy", "Ce n'est pas de la chance"),

    "Dead_Body__feat._AKA_Keyz___Bas_.mp3":
        ("AKA Keyz, Bas", "Dead Body"),

    "dilla-mein-schonstes-kleid.mp3":
        ("Dilla", "Mein schönstes Kleid"),

    "Elita-Sour_Switchblade-world71.spcs.bio.mp3":
        ("Elita", "Sour Switchblade"),

    "ersona 5 - Life Will Change.mp3":
        ("Lyn", "Life Will Change"),

    "FLOWERBOY_-_Amnesia__Lyrics_x_AMV_.mp3":
        ("FLOWERBOY", "Amnesia"),

    # Keep the slowed/reverb version explicitly identified by the filename.
    "frou frou - a new kind of love (slowed + reverb).mp3":
        ("Frou Frou", "A New Kind of Love (Slowed + Reverb)"),

    "Full Moon Full Life.mp3":
        ("Azumi Takahashi, Lotus Juice", "Full Moon Full Life"),

    "AUD-20250318-WA0446.mp3":
        ("Azumi Takahashi, Lotus Juice", "It's Going Down Now"),

    "Lotus_Juice,_Azumi_Takahashi,_アトラスサウンドチーム,_ATLUS_GAME_MUSIC_Co.flac":
        ("Lotus Juice, Azumi Takahashi", "Color Your Night"),

    "grandmaster_flash_ft_grandmaster_flash_and_the_furious_five_the.mp3":
        ("Grandmaster Flash & The Furious Five", "The Message"),

    "Haarper - NOTHING IS FOREVER.mp3":
        ("HAARPER", "NOTHING IS FOREVER"),

    "Harrison BDP - I_thought_I_Would_Feel_Different_But_I_Feel_The_Same.mp3":
        ("Harrison BDP",
         "I Thought I Would Feel Different But I Feel the Same"),

    "Im_God_by_Clams_Casino_and_Imogen_Heap.mp3":
        ("Clams Casino, Imogen Heap", "I'm God"),

    "It Ain t Easy, It Ain t Easy   Beast Coast.mp3":
        ("Beast Coast", "It Ain't Easy, It Ain't Easy"),

    "Kelela - the bridge (feat. PinkPantheress).mp3":
        ("Kelela, PinkPantheress", "the bridge"),

    "kets4eki, Nosgov - party addict +nosgov (kojo).mp3":
        ("kets4eki, Nosgov", "party addict"),

    "Kizaru - Nikto ne nuzhen (feat. Pearly Pride) (feat. Pearly.mp3":
        ("kizaru, Pearly Pride", "Nikto ne nuzhen"),

    "kxllswxtch-yasopp.m4a":
        ("KXLLSWXTCH", "YASOPP"),

    "Lil God Dan - Rock With You Pt.2 (official raveisualizer).mp3":
        ("lil god dan", "Rock With You Pt.2"),

    "lil-god-dan-rock-with-you-pt-2.m4a":
        ("lil god dan", "Rock With You Pt.2"),

    "Lost in My Mind (Icarus Remix) - RÜFÜS DU SOL.m4a":
        ("RÜFÜS DU SOL", "Lost in My Mind (Icarus Remix)"),

    "lucidbeatz-something-to-you.m4a":
        ("lucidbeatz", "something to you"),

    "lucidbeatz-with-u.m4a":
        ("lucidbeatz", "with u"),

    "LXST CXNTURY - INFINITY VOLUME TWO ( 256kbps cbr ).mp3":
        ("LXST CXNTURY", "INFINITY VOLUME TWO"),

    "mentrez_music_kizaru_big_moochie_grape_midnight_blues_singl_2024.mp3":
        ("kizaru, Big Moochie Grape", "Midnight Blues"),

    "musica_letra_peso_pluma_gabito_ballesteros_junior_h_lady_gaga_pe.m4a":
        ("Peso Pluma, Gabito Ballesteros, Junior H", "LADY GAGA"),

    "Nuit Blanche (feat. Clou) - Synapson.m4a":
        ("Synapson, Clou", "Nuit Blanche"),

    "P.R2B_-_Le_film_à_lenvers__Clip_Officiel_.mp3":
        ("P.R2B", "Le film à l'envers"),

    "Qu est-ce que j aime ça   Suarez.mp3":
        ("Suarez", "Qu'est-ce que j'aime ça"),

    "Rivers_In_the_Desert.mp3":
        ("Lyn", "Rivers in the Desert"),

    "scrollren-kylof-soze-drill-drel-toriru.m4a":
        ("Kylof Söze", "DRILL"),

    "Sie_liebt_mich__nicht__-_rémi.fr__Musikvideo_.mp3":
        ("remi.fr", "Sie liebt mich (nicht)"),

    "Ski Aggu  Joost  Otto Waalkes-Friesenjung.mp3":
        ("Ski Aggu, Joost, Otto Waalkes", "Friesenjung"),

    "SonataGem_-_love_what_I_do_to_you__prod._COLDMELODY_.mp3":
        ("SonataGem", "love what I do to you"),

    "Swetsi-сладких снов.mp3":
        ("swetsi", "сладких снов (моя любовь)"),

    "The Marías - No One Noticed (Extended English).flac":
        ("The Marías", "No One Noticed (Extended English)"),

    "tobias-dray-hmu.mp3":
        ("Tobias Dray", "HMU"),

    "ukf-drum-bass-bcee-l-i-t-a-hold-me.m4a":
        ("BCee, L.I.T.A.", "Hold Me"),

    "Und_los_-_rémi.fr__Musikvideo_.mp3":
        ("remi.fr", "Und los"),

    "Vampire   Mai Lan.mp3":
        ("Mai Lan", "Vampire"),

    "Vanilla_Baby__OurVinyl_Sessions_.mp3":
        ("Billie Marten", "Vanilla Baby (OurVinyl Sessions)"),

    "Vanille fraise   L Impératrice.mp3":
        ("L'Impératrice", "Vanille fraise"),

    "VOID - RONEN.mp3":
        ("Ronen", "VOID"),

    "War With My Mind - Crimson Apple.m4a":
        ("Crimson Apple", "War With My Mind"),

    "White Gold   Labyrinth Ear.mp3":
        ("Labyrinth Ear", "White Gold"),

    "whiterosemoxie - trix.mp3":
        ("whiterosemoxie", "trix"),

    "White Trash (feat. ЛАУД)   Boulevard Depo feat. LAUD.mp3":
        ("Boulevard Depo, ЛАУД", "White Trash"),

    "whxami-rabbit_hole.mp3":
        ("whxami", "rabbit hole"),

    "why-z-music-lxst-cxntury-hxvrmxn-6extermination-surf.mp3":
        ("LXST CXNTURY, HXVRMXN, 6EXTERMINATION", "SURF"),

    "Wish_Audiomack_T [2173191678].mp3":
        ("Trippie Redd, Diplo", "Wish (Audiomack Trap Symphony Version)"),

    "YTEIXNA - FLOWERBOY.mp3":
        ("FLOWERBOY", "YTEIXNA"),

    "YuNg BrAtZ   XXXTENTACION.mp3":
        ("XXXTENTACION", "YuNg BrAtZ"),

    "Будто призрак - KIZARU.mp3":
        ("kizaru", "Будто призрак"),

    "Грустный дэнс   Луна.mp3":
        ("Луна", "Грустный дэнс"),

    "Лидeр   KIZАRU.mp3":
        ("kizaru", "Лидер"),

    "Коханка - Луна.m4a":
        ("Луна", "Коханка"),

    "Реальність - Луна.m4a":
        ("Луна", "Реальність"),

    "Рашан Моуст Уонтед   KIZARU.mp3":
        ("kizaru", "Рашан моуст уонтэд"),

    # Avoid treating members' names as extra performing artists.
    "Videoclub, Adéle Castillon, Mattyeux - Roi.mp3":
        ("Videoclub", "Roi"),

    "Sexy_Magic_from_GTAVI_The_Album_CA7RIEL_&_Paco_Amoroso.flac":
        ("CA7RIEL & Paco Amoroso, PinkPantheress, Fred again.., Etienne de Crécy",
         "Sexy Magic (from GTAVI: The Album)"),
}

# Overrides requiring particular attention.
OVERRIDE_WARNINGS = {
    "1_8 - COMO UN BEBÉ - J Balvin  Bad Bunny  Mr Eazi (FLAC).flac":
        "Filename and tags disagree about the actual song. Tags selected; "
        "listen before applying.",

    "06_Lorien_Testard,_Alice_Duport_Percier_Forgotten_Battlefied_Dualliste.mp3":
        "Corrected 'Battlefied' to 'Battlefield'; verify 'Dualliste' spelling.",

    "Vanilla_Baby__OurVinyl_Sessions_.mp3":
        "Artist inferred from the recognizable title/session filename; verify.",

    "YTEIXNA - FLOWERBOY.mp3":
        "Assumed title-first order with FLOWERBOY as artist; verify.",

    "Sexy_Magic_from_GTAVI_The_Album_CA7RIEL_&_Paco_Amoroso.flac":
        "Credits/title taken from supplied tags, excluding game-brand artist. "
        "Not independently verified.",
}

# These filenames do not establish a trustworthy artist/title pair.
# Add an override above after identifying them.
MANUAL_ONLY = {
    "87280508.mp3":
        "Numeric filename with no supplied title or artist.",
    "@audio_editorbot.mp3":
        "Bot filename with no supplied title or artist.",
    "spit_it_out.mp3":
        "Title-like filename, but artist unknown.",
    "Was_Ich_Kann.mp3":
        "Title-like filename, but artist unknown.",
    "When_The_Moons_Reaching_Out_Stars_-Reload-.mp3":
        "Soundtrack title is recognizable, but artist/version not established.",
    "Street_Fighter_6_OST_-_Fête_Foraine_-_Stage_Battle.mp3":
        "Soundtrack description does not establish the performing artist.",
    "01 -  - Why She Is Hiding in the Other Man's Eyes.mp3":
        "Artist tag contains only bars; no trustworthy artist identified.",
}

# Official/stylistic corrections that should apply consistently.
TITLE_STYLES = {
    ("Taylor Swift", "cardigan"): "cardigan",
    ("Taylor Swift", "willow"): "willow",
    ("Taylor Swift", "hoax"): "hoax",
    ("Taylor Swift", "the 1"): "the 1",
    ("Taylor Swift", "the last great american dynasty"):
        "the last great american dynasty",
    ("Taylor Swift", "my tears ricochet"): "my tears ricochet",
    ("Taylor Swift", "invisible string"): "invisible string",
    ("Taylor Swift", "ivy"): "ivy",
    ("Taylor Swift", "cowboy like me"): "cowboy like me",
    ("Taylor Swift", "no body, no crime"): "no body, no crime",
    ("Taylor Swift", "betty"): "betty",
    ("Taylor Swift", "maroon"): "Maroon",
    ("Taylor Swift", "lavender haze"): "Lavender Haze",
    ("Taylor Swift", "sweet nothing"): "Sweet Nothing",
    ("Taylor Swift", "you're on your own, kid"): "You're on Your Own, Kid",
    ("Olivia Rodrigo", "drivers license"): "drivers license",
    ("Olivia Rodrigo", "happier"): "happier",
    ("Olivia Rodrigo", "jealousy, jealousy"): "jealousy, jealousy",
    ("Olivia Rodrigo", "brutal"): "brutal",
    ("Billie Eilish", "bad guy"): "bad guy",
    ("Billie Eilish", "lovely"): "lovely",
    ("Ariana Grande", "7 rings"): "7 rings",
    ("Ariana Grande", "god is a woman"): "God is a woman",
    ("Dua Lipa", "dance the night"): "Dance the Night",
}

TITLE_STYLES = {
    (key(artist), key(title)): replacement
    for (artist, title), replacement in TITLE_STYLES.items()
}

# --------------------------------------------------------------------
# Regex cleanup.
# --------------------------------------------------------------------

WEBSITE_PATTERN = re.compile(
    r"(?i)(?:www\.)?(?:"
    r"musify\.club|musmore\.com|mp3volna\.info|kissvk\.com|"
    r"spotifydown\.com|spotify-downloader\.com|"
    r"lightaudio\.ru|hitmo\.top|ru\.muzikavsem\.org|"
    r"x2download\.com|y2mate\.com|y2meta\.com|"
    r"world71\.spcs\.bio"
    r")"
)

PRESENTATION_PATTERN = re.compile(
    r"(?ix)"
    r"\b(?:official[\s_-]+)?"
    r"(?:"
    r"lyric(?:s)?(?:[\s_-]+video)?|"
    r"music[\s_-]+video|"
    r"official[\s_-]+audio|"
    r"official[\s_-]+video|"
    r"visualizer|"
    r"raveisualizer|"
    r"clip[\s_-]+officiel|"
    r"musikvideo|"
    r"paroles|"
    r"subtitulado(?:mp3)?"
    r")\b"
)

QUALITY_PATTERN = re.compile(
    r"(?ix)"
    r"\b(?:"
    r"flac|explicit|hq|"
    r"mp3[\s_-]*\d{2,3}k|"
    r"\d{2,3}\s*kbps(?:\s*cbr)?|"
    r"\d{2,3}k"
    r")\b"
)

ARTIST_NOISE_PATTERN = re.compile(
    r"(?i)\s*[-–—]\s*Topic\s*$|"
    r"\s*\(Official Lyric Video\)\s*$|"
    r"\s*\(Taylorswifts_daily\)\s*$"
)


def remove_empty_brackets(value):
    return re.sub(r"\(\s*\)|\[\s*\]|\{\s*\}", "", value)


def strip_track_prefix(value):
    # Handles 01., 01 -, 06-, A1., 1-01, 1_12, and 31.-.
    return re.sub(
        r"^(?:[A-Za-z]\d+|"
        r"\d{1,3}(?:[_-]\d{1,2})?)"
        r"(?:\s*[.)]\s*[-.]?\s*|\s*[-_]\s*|\s+)",
        "",
        value,
    ).strip()


def cleanup(value, *, filename=False):
    value = unicodedata.normalize("NFC", str(value or ""))

    # Website/bot annotations are not musical information.
    value = WEBSITE_PATTERN.sub("", value)
    value = re.sub(
        r"(?i)\([^)]*(?:telegram|landofrap)[^)]*\)", "", value
    )
    value = re.sub(r"(?<!\w)@[\w.]+", "", value)

    value = value.replace("_", " ")
    value = value.replace("—", " - ").replace("–", " - ")

    value = PRESENTATION_PATTERN.sub("", value)
    value = QUALITY_PATTERN.sub("", value)

    # Quality markers that lack a unit.
    value = re.sub(r"\(\s*(?:128|160|192|256|320)\s*\)", "", value)

    # Download/ISRC markers: remove only specific patterns.
    value = re.sub(r"\[[A-Z]{2}[A-Z0-9]{3}\d{7}\]", "", value)
    value = re.sub(r"\[\s*E\s*\]", "", value)

    # Bracketed YouTube IDs.
    value = re.sub(r"\[[A-Za-z0-9_-]{11}\]", "", value)

    if filename:
        value = strip_track_prefix(value)
        value = re.sub(r"[- ]+[A-Z0-9]{6}$", "", value)
        value = re.sub(r"\s+\d{7,}$", "", value)
        value = re.sub(r"\s*\(\s*\d+\s*\)\s*$", "", value)

    if REMOVE_PRODUCTION_CREDITS:
        value = re.sub(r"(?i)\(\s*prod\.?[^)]*\)", "", value)
        value = re.sub(r"(?i)\s+prod\.?\s+.*$", "", value)

    value = remove_empty_brackets(value)
    value = re.sub(r"\(\s+", "(", value)
    value = re.sub(r"\s+\)", ")", value)
    value = re.sub(r"\[\s+", "[", value)
    value = re.sub(r"\s+\]", "]", value)
    value = normalize_space(value)
    value = value.strip(" -")

    # Slash is not a valid basename character on Unix.
    # Use a readable Unicode division slash in legitimate title text.
    value = value.replace("/", "∕").replace("\\", "∕")

    return normalize_space(value)


def usable_artist(value):
    value = normalize_space(value)
    return bool(value and re.search(r"[^\W_]", value, re.UNICODE))


def canonical_artist(value):
    value = ARTIST_NOISE_PATTERN.sub("", str(value or ""))
    original_key = key(value)
    if original_key in CANON:
        return CANON[original_key]
    value = normalize_space(value.replace("_", " "))
    return CANON.get(key(value), value)


# Protect commas that are part of an artist's actual name.
COMMA_ARTISTS = [
    "Tyler, The Creator",
    "Earth, Wind & Fire",
    "Earth, Wind and Fire",
]


def split_artists(value):
    value = str(value or "")
    value = ARTIST_NOISE_PATTERN.sub("", value)

    protected = {}
    for number, artist in enumerate(COMMA_ARTISTS):
        token = f"ARTISTCOMMAPROTECTED{number}"
        if re.search(re.escape(artist), value, re.I):
            protected[token] = artist
            value = re.sub(re.escape(artist), token, value, flags=re.I)

    value = re.sub(
        r"(?i)\s+(?:feat\.?|ft\.?|featuring)\s+", ";", value
    )
    value = re.sub(r"\s+[xX]\s+", ";", value)

    # Ampersand-separated credits are treated as multiple artists except
    # for known single act names containing an ampersand.
    if key(value) in CANON:
        parts = [value]
    else:
        value = re.sub(r"\s+&\s+", ";", value)
        parts = re.split(r"[,;/]", value)

    result = []
    seen = set()

    for part in parts:
        part = normalize_space(part)
        part = protected.get(part, part)
        artist = canonical_artist(part)
        if not usable_artist(artist):
            continue
        if key(artist) not in seen:
            seen.add(key(artist))
            result.append(artist)

    return result


def dedupe_repeated_title(value):
    # Remove exact repeated halves such as:
    #   "moment, moment"
    #   "NOTHING IS FOREVER, NOTHING IS FOREVER"
    #
    # Do NOT deduplicate every comma-separated phrase: legitimate songs
    # such as "Would've, Could've, Should've" contain commas.
    pieces = re.split(r",\s*", value)
    if len(pieces) >= 2 and len(pieces) % 2 == 0:
        half = len(pieces) // 2
        if [key(p) for p in pieces[:half]] == [
            key(p) for p in pieces[half:]
        ]:
            return ", ".join(pieces[:half])
    return value


def read_tags(path):
    command = [
        "ffprobe", "-v", "error",
        "-show_entries", "format_tags:stream_tags",
        "-of", "json", str(path),
    ]
    try:
        result = subprocess.run(
            command, capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=30,
        )
        if result.returncode != 0:
            return {}, "ffprobe could not read tags"
        data = json.loads(result.stdout or "{}")
    except (OSError, ValueError, subprocess.TimeoutExpired) as exc:
        return {}, f"ffprobe error: {exc}"

    # Retrieve tags by KEY, not by output order. Your pasted nk=1 output
    # does not reliably identify which line is title versus artist.
    sources = [data.get("format", {}).get("tags", {})]
    sources.extend(s.get("tags", {}) for s in data.get("streams", []))

    tags = {}
    for source in sources:
        for name, value in source.items():
            lower = name.casefold()
            if lower not in tags and normalize_space(value):
                tags[lower] = value

    return tags, None


files = sorted(
    [
        p for p in ROOT.iterdir()
        if p.is_file()
        and not p.is_symlink()
        and p.suffix.casefold() in EXTENSIONS
    ],
    key=lambda p: p.name.casefold(),
)

records = {}
for path in files:
    tags, error = read_tags(path)
    records[path.name] = (tags, error)

# Learn additional artist names from the library.
KNOWN_ARTISTS = set(CANON)
for tags, _ in records.values():
    for artist in split_artists(tags.get("artist", "")):
        KNOWN_ARTISTS.add(key(artist))

for artist, _ in OVERRIDES.values():
    for part in split_artists(artist):
        KNOWN_ARTISTS.add(key(part))


def recognized_artists(value):
    artists = split_artists(value)
    return bool(artists) and all(key(a) in KNOWN_ARTISTS for a in artists)


def find_filename_pair(stem):
    cleaned = cleanup(stem, filename=True)

    # Check all primary separator positions. This supports titles that
    # themselves contain " - ".
    parts = cleaned.split(" - ")
    for index in range(1, len(parts)):
        left = " - ".join(parts[:index]).strip()
        right = " - ".join(parts[index:]).strip()

        left_artist = recognized_artists(left)
        right_artist = recognized_artists(right)

        if left_artist and not right_artist:
            return left, right, "filename artist-first"
        if right_artist and not left_artist:
            return right, left, "filename title-first"

    # Other supplied filenames use multiple spaces without a separator.
    raw = strip_track_prefix(unicodedata.normalize("NFC", stem))
    for left, right in [
        tuple(re.split(r"\s{2,}", raw, maxsplit=1))
    ] if re.search(r"\s{2,}", raw) else []:
        if recognized_artists(left):
            return left, cleanup(right, filename=True), "filename spacing"
        if recognized_artists(right):
            return right, cleanup(left, filename=True), "filename reversed spacing"

    return None


def title_style(artists, title):
    title = re.sub(
        r"(?i)Taylor['’]s version", "Taylor's Version", title
    )
    for artist in artists:
        replacement = TITLE_STYLES.get((key(artist), key(title)))
        if replacement:
            return replacement
    return title


def extract_features(title):
    artists = []

    def replace(match):
        artists.extend(split_artists(match.group(1)))
        return ""

    if MOVE_FEATURES_TO_ARTISTS:
        title = re.sub(
            r"(?i)[(\[]\s*(?:feat\.?|ft\.?|with)\s+([^)\]]+)[)\]]",
            replace, title,
        )
        title = re.sub(
            r"(?i)\s+(?:featuring|feat\.?|ft\.?)\s+(.+)$",
            replace, title,
        )

    return normalize_space(title), artists


def embedded_metadata_pair(title):
    # Handle metadata titles like:
    #   "lucidbeatz - with u"
    #   "Big Baby Tape, Aarne - Supersonic"
    return find_filename_pair(title)


def keep_version_from_filename(title, stem):
    filename_title = cleanup(stem, filename=True)

    # Preserve meaningful qualifiers omitted by metadata.
    for match in re.finditer(
        r"(?i)\(([^)]*(?:"
        r"slowed|reverb|sped up|acoustic|live|remix|"
        r"radio edit|alt version|extended|instrumental|"
        r"ourvinyl|remaster"
        r")[^)]*)\)",
        filename_title,
    ):
        qualifier = match.group(0)
        if key(qualifier) not in key(title):
            title += " " + qualifier
    return title


review = []
proposals = []
unchanged = 0
unresolved = 0

for path in files:
    tags, probe_error = records[path.name]

    if path.name in MANUAL_ONLY and path.name not in OVERRIDES:
        unresolved += 1
        review.append(
            f"UNRESOLVED: {path.name}\n"
            f"  {MANUAL_ONLY[path.name]}"
        )
        continue

    filename_pair = find_filename_pair(path.stem)
    tag_artist = tags.get("artist", "")
    tag_title = tags.get("title", "")
    reason = ""

    if path.name in OVERRIDES:
        artist_text, title = OVERRIDES[path.name]
        reason = "explicit correction"
        if path.name in OVERRIDE_WARNINGS:
            review.append(
                f"VERIFY OVERRIDE: {path.name}\n"
                f"  {OVERRIDE_WARNINGS[path.name]}"
            )
    else:
        # Repair genuinely swapped tag VALUES if the title is a known artist.
        if recognized_artists(tag_title) and not recognized_artists(tag_artist):
            tag_artist, tag_title = tag_title, tag_artist

        embedded = embedded_metadata_pair(tag_title) if tag_title else None

        if filename_pair:
            artist_text, filename_title, reason = filename_pair
            title = filename_title

            if tag_title and PREFER_METADATA_TITLE:
                metadata_title = cleanup(tag_title)
                if embedded:
                    metadata_title = cleanup(embedded[1])

                # Do not use an artist-like string as a song title.
                if metadata_title and not recognized_artists(metadata_title):
                    title = metadata_title

            # Retain reliable collaborators from tags if they agree with
            # the filename's primary artist.
            filename_artists = split_artists(artist_text)
            metadata_artists = split_artists(tag_artist)
            if filename_artists and metadata_artists:
                if key(filename_artists[0]) in {
                    key(a) for a in metadata_artists
                }:
                    artist_text = ", ".join(metadata_artists)

        elif embedded:
            artist_text, title, _ = embedded
            reason = "artist/title embedded in metadata"

        elif usable_artist(tag_artist) and tag_title:
            artist_text = tag_artist
            title = tag_title
            reason = "metadata"

        else:
            unresolved += 1
            review.append(
                f"UNRESOLVED: {path.name}\n"
                f"  Artist tag: {tag_artist!r}\n"
                f"  Title tag:  {tag_title!r}\n"
                f"  No trustworthy artist/title pair."
            )
            continue

    artists = split_artists(artist_text)
    title = cleanup(title)
    title = dedupe_repeated_title(title)

    if path.name not in OVERRIDES:
        title = keep_version_from_filename(title, path.stem)

        # Features can be absent from tags but present in the filename.
        # Extract only explicit feat/ft/featuring credits, not arbitrary
        # parenthesized text.
        _, filename_features = extract_features(
            cleanup(path.stem, filename=True)
        )
    else:
        filename_features = []

    title, title_features = extract_features(title)

    artist_seen = {key(a) for a in artists}
    for artist in title_features + filename_features:
        if key(artist) not in artist_seen:
            artists.append(artist)
            artist_seen.add(key(artist))

    title = title_style(artists, title)
    title = normalize_space(title)
    artist_name = normalize_space(", ".join(artists))

    if not artist_name or not title:
        unresolved += 1
        review.append(
            f"UNRESOLVED: {path.name}\n"
            "  Cleanup produced an empty artist or title."
        )
        continue

    basename = f"{artist_name} - {title}"

    # Enforce no underscores even in an artist's branded name.
    basename = normalize_space(basename.replace("_", " "))

    if not NAME_REGEX.fullmatch(basename):
        unresolved += 1
        review.append(
            f"REGEX REJECTED: {path.name}\n"
            f"  Proposed: {basename}{path.suffix}\n"
            f"  Regex: {NAME_REGEX.pattern}"
        )
        continue

    # Preserve the existing actual audio extension, including its case.
    destination = basename + path.suffix

    try:
        name_max = os.pathconf(ROOT, "PC_NAME_MAX")
    except (OSError, ValueError):
        name_max = 255

    if len(os.fsencode(destination)) > name_max:
        unresolved += 1
        review.append(
            f"NAME TOO LONG: {path.name}\n"
            f"  Proposed: {destination}"
        )
        continue

    if path.name == destination:
        unchanged += 1
        continue

    proposals.append({
        "source": path.name,
        "destination": destination,
        "reason": reason,
    })

    if probe_error and path.name not in OVERRIDES:
        review.append(
            f"TAG WARNING: {path.name}\n"
            f"  {probe_error}; filename inference was used."
        )

# --------------------------------------------------------------------
# Collision checking.
#
# Casefold + Unicode normalization also catches conflicts that may appear
# on case-insensitive or normalization-insensitive filesystems.
# --------------------------------------------------------------------

def filesystem_key(name):
    return unicodedata.normalize("NFC", name).casefold()


destination_groups = collections.defaultdict(list)
for item in proposals:
    destination_groups[filesystem_key(item["destination"])].append(item)

existing_names = collections.defaultdict(list)
for entry in ROOT.iterdir():
    existing_names[filesystem_key(entry.name)].append(entry.name)

accepted = []
collision_count = 0

for item in proposals:
    grouped = destination_groups[filesystem_key(item["destination"])]

    conflicts = [
        name for name in existing_names[filesystem_key(item["destination"])]
        if name != item["source"]
    ]

    if len(grouped) > 1 or conflicts:
        collision_count += 1
        details = []
        if len(grouped) > 1:
            details.append(
                "Multiple sources want this destination: "
                + "; ".join(entry["source"] for entry in grouped)
            )
        if conflicts:
            details.append(
                "Destination already exists: " + "; ".join(conflicts)
            )
        review.append(
            f"COLLISION — NOT PLANNED: {item['source']}\n"
            f"  Destination: {item['destination']}\n"
            + "\n".join(f"  {detail}" for detail in details)
        )
        continue

    accepted.append(item)

# --------------------------------------------------------------------
# Write an editable Bash plan.
#
# A run of the plan WITHOUT --apply is a verbose preview.
# A run WITH --apply executes each rename without overwriting anything.
# --------------------------------------------------------------------

header = r'''#!/usr/bin/env bash
#
# Generated audio rename plan.
# Review and edit rename_one commands below.
#
# Preview:
#   bash audio-rename-plan.sh
#
# Apply:
#   bash audio-rename-plan.sh --apply
#
set -euo pipefail

MODE="${1:---preview}"
case "$MODE" in
    --preview|--apply) ;;
    *)
        printf 'Usage: %s [--preview|--apply]\n' "$0" >&2
        exit 2
        ;;
esac

changed=0
skipped=0

rename_one() {
    local source="$1"
    local destination="$2"

    if [[ ! -f "$source" || -L "$source" ]]; then
        printf 'SKIP missing/nonregular source: %q\n' "$source"
        skipped=$((skipped + 1))
        return 0
    fi

    if [[ -e "$destination" || -L "$destination" ]]; then
        printf 'SKIP existing destination: %q\n' "$destination"
        skipped=$((skipped + 1))
        return 0
    fi

    if [[ "$MODE" == "--preview" ]]; then
        printf 'WOULD RENAME: %q -> %q\n' "$source" "$destination"
        changed=$((changed + 1))
        return 0
    fi

    # -n refuses overwrite; -v prints the actual operation.
    # Relative names start with ./, so option-like filenames are safe.
    if mv -nv -- "$source" "$destination"; then
        # Some mv implementations return success when -n skipped a file.
        # Check the filesystem instead of counting the exit status alone.
        if [[ ! -e "$source" && -f "$destination" ]]; then
            changed=$((changed + 1))
        else
            printf 'SKIP rename did not occur: %q\n' "$source"
            skipped=$((skipped + 1))
        fi
    else
        printf 'ERROR renaming: %q\n' "$source" >&2
        skipped=$((skipped + 1))
    fi
}

'''

lines = [header]
lines.append("cd -- " + shlex.quote(str(ROOT)) + "\n")
lines.append(
    "printf '%s\\n' "
    + shlex.quote(
        f"Generated plan: {len(accepted)} files. "
        "Preview unless --apply was supplied."
    )
    + "\n\n"
)

for item in accepted:
    lines.append(f"# {item['reason']}\n")
    lines.append(
        "rename_one "
        + shlex.quote("./" + item["source"])
        + " "
        + shlex.quote("./" + item["destination"])
        + "\n\n"
    )

lines.append(
    """if [[ "$MODE" == "--apply" ]]; then
    printf '\\nRenamed: %d; skipped/failed: %d\\n' "$changed" "$skipped"
else
    printf '\\nWould rename: %d; skipped: %d\\n' "$changed" "$skipped"
    printf 'To apply, run this script again with --apply.\\n'
fi
"""
)

# Refuse to overwrite an existing editable plan or review report.
# This prevents accidental loss of your manual edits.
for output in (PLAN_PATH, REVIEW_PATH):
    if output.exists() or output.is_symlink():
        raise SystemExit(
            f"Refusing to overwrite {output.name}. "
            "Move/remove the old generated output first."
        )

summary = (
    f"Audio files scanned: {len(files)}\n"
    f"Files planned for rename: {len(accepted)}\n"
    f"Already correct / unchanged: {unchanged}\n"
    f"Unresolved or regex-rejected: {unresolved}\n"
    f"Blocked by collisions: {collision_count}\n"
)

with PLAN_PATH.open("x", encoding="utf-8", newline="\n") as handle:
    handle.write("".join(lines))
PLAN_PATH.chmod(0o700)

with REVIEW_PATH.open("x", encoding="utf-8", newline="\n") as handle:
    handle.write(summary + "\n")
    handle.write(
        "No files were renamed by the builder.\n"
        "Collisions were deliberately left out of the plan.\n"
        "Listen to entries marked VERIFY OVERRIDE before applying.\n\n"
    )
    handle.write("\n\n".join(review) if review else "No review warnings.")
    handle.write("\n")

print()
print(summary, end="")
print()
print(f"Editable plan: {PLAN_PATH}")
print(f"Review report: {REVIEW_PATH}")
print()
print("No audio files have been renamed.")
print("Review both outputs, then run:")
print(f"  bash {shlex.quote(str(PLAN_PATH))} --apply")
PYTHON
