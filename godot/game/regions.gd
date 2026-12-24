extends RefCounted

const NAMES=[
    "Dewfall","Cinderwood","Opal Reef","Frostpine",
    "Amber Fen","Velvet Spires","Saffron Sea","Roseglass",
    "Saltwind","Sunroot","Cloudforge","Sporeheart",
    "Moonwell","Blackbriar","Honeystep","Verdigris",
    "Starfall","Bone Dunes","Jade Delta","Ash Crown"]
const SPECIES=[
    "Cave axolotl","Cinder fox","Pearlfin","Rime hare",
    "Bog snapper","Bell imp","Dune asp","Petal koi",
    "Storm gull","Vine cat","Cog owl","Spore toad",
    "Moon snail","Briar boar","Wax knight","Chain mole",
    "Void squid","Skull hound","Reed mantis","Magma ram"]
# Travel follows the creature's anatomy, independently of its combat family.
const FLYING=[2,5,7,8,10,14,16]
const BURROWING=[4,6,12,15]
# One member per drop family (Wing, Horn, Spore). Zero is the local
# species. The other two are fixed sprites from Run.KINDS.
const ROSTERS=[
    [0,2,3], [1,0,6], [0,5,6], [1,0,3], # Dewfall to Frostpine
    [4,0,3], [0,2,6], [1,2,0], [0,5,6],
    [0,5,3], [4,0,6], [0,2,3], [4,2,0],
    [1,5,0], [1,0,6], [0,2,6], [1,2,0],
    [0,5,3], [1,0,3], [4,0,6], [1,0,3]]
# Indexed by guardian identity, independent of the shuffled floor order.
const GUARDIANS=[-1,22,23,24,20,21]
# These paintings already have their own cavern walls and ceilings.
const INTERIORS=[0,2,5,7,10,15]
const HUE=[
    "89ede2","ff8864","75fff4","92caff",
    "e7bf73","b599ff","ffcd83","ffaacb",
    "92cae4","72f5a1","ffd697","ff8cc9",
    "8dbfff","95de97","ffd064","73e6ce",
    "b79cff","f69f87","8bf0b8","ff7663"]

# Preferred liquid and sharp terrain retain the generated jump distances.
const WATER=[0,2,0,0,1,0,2,1,0,1,2,1,0,1,1,2,0,2,1,2]
const TEETH=[5,4,5,5,4,3,3,5,5,4,3,4,5,4,4,3,5,3,4,5]
enum { MOTES, CINDERS, BUBBLES, SNOW, RAIN, PETALS, DUST }
const WEATHER=[
    MOTES,CINDERS,BUBBLES,SNOW,RAIN,MOTES,DUST,PETALS,RAIN,PETALS,
    DUST,BUBBLES,MOTES,RAIN,PETALS,CINDERS,SNOW,DUST,RAIN,CINDERS]

# Three stretches of the main path and one biome for the branches.
# A single shuffled deck covers the five floors, with a fixed opener on old saves.
static func deal(number,stage,shuffled=false):
    var rng=RandomNumberGenerator.new()
    rng.seed=number*617+41
    var cards=range(NAMES.size())
    for i in range(0 if shuffled else 1,cards.size()):
        var j=rng.randi_range(i,cards.size()-1)
        var first=cards[i]
        cards[i]=cards[j]
        cards[j]=first
    return cards.slice(4*(stage-1),4*stage)
