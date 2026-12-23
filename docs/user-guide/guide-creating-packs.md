# Creating Animal Packs

Technical reference for modders who want to create animal packs for Realistic Livestock RM. An animal pack is a standard FS25 mod that RLRM discovers and loads automatically -- no registration or code changes needed.

> **Note:** This documentation was generated with AI assistance and may contain inaccuracies. If you spot an error, please [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues).

---

## Overview

An animal pack is any FS25 mod that contains an `rlrm_pack.xml` file in its root directory. When RLRM starts, it scans all enabled mods for this file. If found, the mod is treated as a pack and its resources are loaded on top of RLRM's base animal definitions.

Packs can do two things:

1. **Override properties** on existing breeds -- change prices, food consumption, production rates, reproduction parameters, weights, and more
2. **Add new breeds** -- define entirely new subtypes with custom visuals, fill types, and translations

You can do either or both in a single pack.

---

## Pack Types

### Balance Pack (property overrides only)

The simplest kind of pack. It changes values on existing breeds without adding any new ones. No models, no textures, no fill types -- just an XML file with the properties you want to change.

```
FS25_RLRM_MyBalance/
├── modDesc.xml
├── rlrm_pack.xml
└── animals.xml
```

Use this when you want to adjust prices, food curves, reproduction timing, or other simulation parameters to your preference.

### Breed Pack (new breeds with visuals)

A more complex pack that adds entirely new breeds. This typically requires custom model configurations, store images, fill types, and translations.

```
FS25_RLRM_MyCowBreeds/
├── modDesc.xml
├── rlrm_pack.xml
├── animals.xml
├── fillTypes.xml
├── translations/
│   ├── translation_en.xml
│   └── translation_de.xml
├── images/
│   ├── store_myBreed.dds
│   └── store_myBreedBaby.dds
└── models/
    └── cow/
        └── animals.xml          (model config with texture atlases)
```

---

## Pack Descriptor

Every pack must have an `rlrm_pack.xml` in its mod root. This file tells RLRM what resources the pack provides.

```xml
<?xml version="1.0" encoding="utf-8" standalone="no" ?>
<rlrmPack name="My Pack Name" author="Your Name" version="1.0">
    <!-- Path to animal definitions (overrides and/or new subtypes) -->
    <animals path="animals.xml"/>

    <!-- Path to fill type definitions (only needed when adding new breeds) -->
    <fillTypes path="fillTypes.xml"/>

    <!-- Prefix for translation files (only needed for new breed names, fill type titles, etc.) -->
    <translations prefix="translations/translation"/>
</rlrmPack>
```

All paths are relative to the mod's root directory. Omit any element you don't need -- a balance pack typically only needs `<animals>`.

### Descriptor attributes

| Attribute | Required | Description |
|-----------|----------|-------------|
| `name` | No | Display name shown in the game log. Defaults to the mod name. |
| `author` | No | Pack author, shown in the game log. |
| `version` | No | Pack version, shown in the game log. |

### Resource elements

| Element | Required | Description |
|---------|----------|-------------|
| `<animals path="..."/>` | No | Animal definitions file -- property overrides and/or new subtypes |
| `<fillTypes path="..."/>` | No | Fill type definitions -- needed when adding new breeds |
| `<translations prefix="..."/>` | No | Translation file prefix -- for localized breed names and fill type titles |

---

## Animal Definitions

The `animals.xml` file is where the main work happens. It can contain:

- [Property overrides](#property-overrides) for existing breeds
- [New subtype definitions](#adding-new-subtypes) for new breeds
- [Config overrides](#config-overrides) for model replacement
- [Breed metadata](#breed-metadata) for display names and in-pen marker colours
- [Breeding groups](#breeding-groups) for breeding restrictions

### Property Overrides

Override specific properties on existing breeds. Only the properties you specify are changed -- everything else keeps RLRM's default values.

```xml
<animals>
    <animal type="COW">
        <!-- Override Holstein cow sell prices and food consumption -->
        <subType subType="COW_HOLSTEIN">
            <sellPrice>
                <key ageMonth="0" value="250"/>
                <key ageMonth="24" value="2800"/>
                <key ageMonth="36" value="3200"/>
                <key ageMonth="60" value="2000"/>
            </sellPrice>
            <input>
                <food>
                    <key ageMonth="0" value="80"/>
                    <key ageMonth="12" value="300"/>
                    <key ageMonth="18" value="420"/>
                </food>
            </input>
        </subType>

        <!-- Override pig reproduction timing -->
    </animal>

    <animal type="PIG">
        <subType subType="PIG_LANDRACE">
            <reproduction minAgeMonth="6" durationMonth="4" minHealthFactor="0.8"/>
            <!-- Half the way to the target weight by 6 months, the target at 24 -->
            <growth>
                <key ageMonth="0" value="0"/>
                <key ageMonth="6" value="0.5"/>
                <key ageMonth="24" value="1"/>
            </growth>
        </subType>
    </animal>
</animals>
```

#### Overridable subtype properties

| Property | XML | Format |
|----------|-----|--------|
| Gender | `subType#gender` | `"female"` or `"male"` |
| Breed | `subType#breed` | Breed name string (uppercase) |
| Birth weight | `subType#minWeight` | kg (float) |
| Target weight | `subType#targetWeight` | kg (float) |
| Growth curve | `<growth>` | Keys of age in months and the share of the way from birth weight to target weight, rising to 1 at the last key, which is the age a normally fed animal reaches its target. Every Realistic Livestock subtype ships with one; a pack's `<growth>` replaces it, and a pack row that sets only weights keeps the shipped curve's shape. A subtype with no curve anywhere grows in a straight line to the target at the `<reproduction>` `minAgeMonth` x 1.5. A curve with fewer than two keys, a first key other than age 0 value 0, ages that do not rise, a falling value or a last value other than 1 is ignored with a warning |
| Maximum weight | `subType#maxWeight` | kg (float). Also the most a saved animal weighs when a save loads, so keep it at least 1.5x the target weight |
| Reproduction | `<reproduction>` | `supported`, `minAgeMonth`, `durationMonth`, `minHealthFactor` |
| Health rates | `<health>` | `increasePerHour`, `decreasePerHour` (0-100) |
| Buy price curve | `<buyPrice>` | AnimCurve. No effect on what the dealer charges - see the note below |
| Sell price curve | `<sellPrice>` | AnimCurve: `<key ageMonth="X" value="Y"/>` |
| Transport price curve | `<transportPrice>` | AnimCurve |
| Food consumption | `<input><food>` | AnimCurve |
| Water consumption | `<input><water>` | AnimCurve |
| Straw consumption | `<input><straw>` | AnimCurve |
| Manure output | `<output><manure>` | AnimCurve |
| Liquid manure output | `<output><liquidManure>` | AnimCurve |
| Milk output | `<output><milk fillType="MILK">` | AnimCurve (with fill type) |
| Pallet output | `<output><pallets fillType="...">` | AnimCurve (with fill type) |
| Visual stages | `<visuals><visual>` | Override or insert by `minAge` match (see [Visual Overrides](#visual-overrides)) |
| Rideable vehicle | `<rideable filename="..."/>` | Horse rideable vehicle XML, path relative to the pack root |
| Money anchors | `<valueAnchor meat="..." herd="..."/>` | Money per head; see [Value data](#value-data) |
| Value data | `<valueMeat>`, `<valueClass>`, `<valueOldAge>`, `<valueHerdCurve>`, `<valueIndex>`, `<valueHerd>` | Overrides the type's value data for this breed; see [Value data](#value-data) |

> **`<buyPrice>` has no effect on what the dealer charges.** The dealer's price is the animal's own sale value plus a markup that depends on the **Dealer Animal Quality** setting, plus the transport fee. For a male that is not castrated, the dealer charges for what he would sell for castrated, if that is more. To change what an animal costs at the dealer, change its [value data](#value-data), and `<transportPrice>` for the fee. RLRM keeps the `<buyPrice>` curves in its own files because the base game and other mods may still read them.

#### Overridable type-level properties

These are set on the `<animal type="...">` element and affect all breeds of that type:

| Property | XML | Format |
|----------|-----|--------|
| Pregnancy | `<pregnancy average="2" max="6"/>` | Average and max offspring count |
| Fertility curve | `<fertility>` | AnimCurve: breeding probability by age. An element with no readable key is ignored with a warning, and the type keeps its curve |
| Average buy age | `animal#averageBuyAge` | Months (integer) |
| Maximum buy age | `animal#maxBuyAge` | Months (integer) |
| Pasture space | `<pasture sqmPerAnimal="X"/>` | Square metres per animal (float) |
| Value data | `<valueMeat>`, `<valueClass>`, `<valueOldAge>`, `<valueHerdCurve>`, `<valueIndex>`, `<valueHerd>` | See [Value data](#value-data) |

#### AnimCurve format

Price, production, and consumption curves use age-based keyframes. The game linearly interpolates between keyframes.

Consumption curves (`<input>`: food, water, straw), the growth curve and the type `<fertility>` curve accept decimal values such as `0.2` and decimal ages such as `1.5`. Every other curve reads whole numbers only - a decimal there is cut down to its whole part (`2.9` becomes `2`).

```xml
<sellPrice>
    <key ageMonth="0" value="200"/>     <!-- At birth: $200 -->
    <key ageMonth="24" value="2500"/>   <!-- At 24 months: $2500 -->
</sellPrice>
```

### Value data

RLRM prices every animal on two values: a **meat value** and a **herd value** (what another farmer pays to keep it as a breeder or a producer, whichever is worth more). The data for both lives in the animals XML, beside the other properties, and an animal sells for the higher of the two.

**Type-level elements** go inside `<animal type="...">`. Each can also go inside a `<subType>` to change it for that breed only:

| Element | Attributes (unit, default) | Meaning |
|---------|----------------------------|---------|
| `<valueMeat>` | `finishAgeMonth` (months), `youngExponent`, `meatAnchorShare` (share of the sell price, default from the type), `family` (`beef`, `dairy`, `pig`, `wool` or `layer`) | The age an animal is finished for meat, how young stock is valued below it, the share of `<sellPrice>` a derived meat anchor takes, and the breed family |
| `<valueClass family="...">` | `mode` (`slide` or `status`), `primeEndMonth`, `cullFromMonth` (months, `slide` only), `female`, `male`, `intactYoung` (shares), `bullFromMonth` (months, `status` only), optional `<key ageMonth value>` steps (`status` only) | When the prime price ends and the cull price starts, and the cull prices |
| `<valueOldAge>` | `mode` (`window` or `step`); window: `startMonth`, `endMonth` (months), `floor` (share); step: `fromMonth` (months), `factor` (share) | How the value falls in old age. The floor never raises a value that is already below it |
| `<valueHerdCurve sex="..." family="...">` | `sex` (`female` or `male`), `reference` (multiple of the scale), `<key ageMonth value>` keys (share of the herd value); a block may carry `reference` with no keys to change only the reference | The herd value by age. For a male, `reference` scales the value against the meat anchor; for a female, the herd anchor sets her value from `anchorAgeMonth` on, so `reference` only shapes her value on the way there |
| `<valueIndex family="...">` | `health`, `fertility`, `productivity`, `metabolism`, `quality` (weights) | How much each genetic trait counts in the herd value |
| `<valueHerd>` | `anchorAgeMonth` (months), `premium` (multiple of the meat anchor); `openFromMonth`, `openYoung`, `openCowFromMonth`, `openCow`, `openNoBidMonth` (months and shares for an open female); `youngAtFootMonths`, `youngAtFoot` (months since a birth, share); `uplift` (`ramp` or `full`) with `upliftFromMonth` (months, `ramp` only); `layingEndMonth` (months, layers); `maleHerdScale` (money, a breeding male valued like a female); `dairyMale` (share for dairy-family males); `producerShare` (share of a year's output) | The age the herd anchor describes, the multiple a derived herd anchor takes, how an open or young-at-foot female is valued, when a female reaches her full herd value, and what an animal is worth as a producer |

**Defaults.** An attribute a `<subType>` leaves out takes the type's value; one the type leaves out stays unset, and a type with no `finishAgeMonth` has no value data at all. `youngExponent`, shares, weights and `premium` are plain numbers with no unit. A sex whose herd curve has no `reference` gets no herd value at all, not even as a producer, and neither does a female without a herd anchor or `anchorAgeMonth` (a horse's or alpaca's herd value comes instead from the care price it sells for). `uplift` is `ramp` unless it says `full`, and `ramp` needs `upliftFromMonth` and a meat anchor. `producerShare` defaults to 0.558 (not for alpacas, below).

**Required fields.** RLRM works out a value only when every field it needs is there, from your block or from the type. When you change a `mode`, add the fields of the new mode:

- `<valueClass mode="slide">` needs `primeEndMonth`, a later `cullFromMonth`, `female` and `male`.
- `<valueClass mode="status">` needs `female`, `male` and `bullFromMonth`.
- `<valueOldAge mode="window">` needs `startMonth`, a later `endMonth`, and `floor`.
- `<valueOldAge mode="step">` needs `fromMonth` and `factor`.
- The herd value of cattle, pigs, sheep, goats and chickens needs a `<valueHerdCurve>` with a `reference` for the breed's sex. A female also needs `anchorAgeMonth`, and `upliftFromMonth` unless `uplift` is `full`. `maleHerdScale` needs a curve key with a value of 1 or more.

If a field is missing, the breed gets no meat value or no herd value, and the game log names the field: `ValueData: 'COW_ANGUS' has incomplete meat data (valueOldAge mode window lacks startMonth)`. A breed with no herd curve at all gets no herd value, and the log names that only for a female breed with its own `<valueAnchor herd>`. The log names one missing field at a time for each value, so check it again after a fix.

A horse or alpaca pack row takes a finish age like any other type, but it needs its own `<valueAnchor meat>`: nothing is worked out from `sellPrice` for these types, so a row without one logs a warning and gets no meat value. For an alpaca, `<valueHerd producerShare>` is the share of a year's fleece its herd value counts, with no default: without it the fleece adds nothing.

`family` on `<valueClass>`, `<valueHerdCurve>` and `<valueIndex>` is optional except on `<valueIndex>`: an element with a family applies to breeds of that family, one without applies to all. A breed's family is its own `<valueMeat family>`, else the type's.

**Money anchors** go on a `<subType>` only:

```xml
<valueAnchor meat="2041" herd="3007"/>
```

`meat` is the money value per head at the finish age; `herd` is a female's herd value at `anchorAgeMonth`. Males carry `meat` only.

**Which anchor wins.** Map bridges load before packs, and packs load alphabetically ([Load Order and Priority](#load-order-and-priority)). The last layer that touches an anchor decides it:

- A block with a `<valueAnchor>` attribute sets that anchor.
- A block that changes `<sellPrice>` marks each anchor it does not set to be worked out again from the final sell price curve, so `<sellPrice>` with only `meat` keeps that meat anchor and re-works the herd anchor.
- A breed with no anchor after all layers gets one worked out: meat anchor = `<sellPrice>` at the finish age x `meatAnchorShare`; a female's herd anchor = that x `premium`. The game log notes each one.

Every number must be above 0 (a weight, `floor`, and a curve key's age and value may be 0). A value RLRM cannot use is logged as a warning and ignored, and the rest of the block still applies.

> **Note:** a block that changes `<sellPrice>` without a `<valueAnchor>` gets its anchors from your raw curve x share, which can sit far from RLRM's own value. RLRM's Hereford cow, for example, has a meat anchor of 2244, while its sell curve at 18 months reads 1702.5. If you change a breed's sell price, add a `<valueAnchor>` to keep control of its value.

> **Note:** goat values are on the `GOAT` and `RAM_GOAT` subtype blocks, because goats are subtypes of the `SHEEP` type. A new goat breed under `SHEEP` takes the sheep values unless its own block carries the goat elements.

### Changing Values from a Script

Value data sets what a breed is worth. To change what a single animal is worth, for example by its genetics or its weight, add a Lua script to your pack (in `extraSourceFiles` in `modDesc.xml`) and override `RealisticLivestockAPI.adjustAnimalValues`. RLRM calls it every time it reads an animal's values, so sales, the dealer's asking price, cull and accident payouts, the animal details and the CSV export all show the change.

```lua
MyPackValues = {}

local function adjust(animal, superFunc, values, info)
    values = superFunc(animal, values, info)
    -- An intact Angus bull is worth 20% more as breeding stock.
    if info.subType == "BULL_ANGUS" and values.breeding ~= nil then
        values.breeding = values.breeding * 1.2
    end
    return values
end

function MyPackValues:loadMap()
    local api = RealisticLivestockAPI
    if api == nil or api.API_VERSION < 2 then
        return
    end
    api.adjustAnimalValues = Utils.overwrittenFunction(api.adjustAnimalValues, adjust)
end

addModEventListener(MyPackValues)
```

- `values` holds `meat`, `breeding` and `production`. Each is a money amount, or `nil` when the animal has no such value. Leave a `nil` as it is.
- `info` describes the animal: `type`, `subType`, `gender`, `age` (months), `weight`, `targetWeight` and `normalWeight` (kg), `health`, `pregnant`, `lactating`, `castrated`, `diseased`, and `genetics` with one multiplier per trait from 0.25 to 1.75. Changing `info` does nothing.
- Return the values before any disease discount. RLRM applies the discount afterwards, and sells the animal for the highest value.
- Install the override in `loadMap`, on every map load and on every machine in multiplayer. Call `superFunc` first, so that several packs can work together.
- A result that is not a number, or is negative, keeps RLRM's own value and logs a warning.

> **Do not wrap `Animal:getSellPrice`.** A wrapper changes the sale and the dealer's price, but not the three values, so the animal details show a separate **Sale price** line.

### Adding New Subtypes

To add a new breed, define a full subtype within the appropriate animal type. New subtypes need:

- A unique `subType` name (uppercase, e.g., `COW_CHAROLAIS`)
- A matching `fillTypeName` (defined in your `fillTypes.xml`)
- Visual stages, each with a store image, a `visualAnimalIndex` and at least one `<description>` child element. A stage missing any of these is skipped, and a subtype left with no stage does not load
- All the properties a breed needs (prices, reproduction, weights, etc.)

```xml
<animals>
    <animal type="COW">
        <subType subType="COW_MYBREED" fillTypeName="COW_MYBREED"
                 gender="female" breed="MYBREED"
                 minWeight="40.0" targetWeight="600.0" maxWeight="1200.0">
            <!-- A dairy breed; leave this out for a beef breed -->
            <valueMeat family="dairy"/>
            <!-- Worth as meat when finished (18 months for cattle), and as breeding stock at 4 years -->
            <valueAnchor meat="1750" herd="2500"/>
            <!-- The share of the way to the target weight at each age -->
            <growth>
                <key ageMonth="0" value="0"/>
                <key ageMonth="12" value="0.45"/>
                <key ageMonth="24" value="0.75"/>
                <key ageMonth="54" value="1"/>
            </growth>
            <visuals>
                <visual minAge="0" visualAnimalIndex="1"
                        image="images/store_myBreedBaby.dds"
                        canBeBought="true">
                    <description>$l10n_animal_descriptionCowMilk</description>
                    <description>$l10n_animal_descriptionCowFeed</description>
                </visual>
                <visual minAge="18" visualAnimalIndex="2"
                        image="images/store_myBreed.dds"
                        canBeBought="true">
                    <description>$l10n_animal_descriptionCowMilk</description>
                    <description>$l10n_animal_descriptionMature</description>
                </visual>
            </visuals>
            <reproduction minAgeMonth="12" durationMonth="9" minHealthFactor="0.75"/>
            <!-- No effect on the dealer's price, which follows the animal's sale value -->
            <buyPrice>
                <key ageMonth="0" value="200"/>
                <key ageMonth="24" value="2500"/>
            </buyPrice>
            <sellPrice>
                <key ageMonth="0" value="150"/>
                <key ageMonth="36" value="2800"/>
                <key ageMonth="60" value="1800"/>
            </sellPrice>
            <input>
                <food>
                    <key ageMonth="0" value="50"/>
                    <key ageMonth="18" value="400"/>
                </food>
                <water>
                    <key ageMonth="0" value="20"/>
                    <key ageMonth="18" value="80"/>
                </water>
                <straw>
                    <key ageMonth="0" value="10"/>
                    <key ageMonth="18" value="60"/>
                </straw>
            </input>
            <output>
                <milk fillType="MILK">
                    <key ageMonth="0" value="0"/>
                    <key ageMonth="12" value="0"/>
                    <key ageMonth="12" value="200"/>
                    <key ageMonth="36" value="350"/>
                    <key ageMonth="120" value="180"/>
                </milk>
                <manure>
                    <key ageMonth="0" value="50"/>
                    <key ageMonth="36" value="400"/>
                </manure>
                <liquidManure>
                    <key ageMonth="0" value="50"/>
                    <key ageMonth="36" value="200"/>
                </liquidManure>
            </output>
        </subType>
    </animal>
</animals>
```

New subtypes are loaded through the same `loadSubTypes` path RLRM's own breeds use, so pack subtypes behave identically to built-in breeds.

### Visual Overrides

Visual stages define how an animal looks at different ages (calf, juvenile, adult). Each stage is matched by `minAge`. When overriding visuals on an existing breed:

- If a stage with the same `minAge` already exists, its properties are updated
- If no stage with that `minAge` exists, a new stage is inserted (sorted by age). It must set `visualAnimalIndex`, or it is skipped with a log warning

```xml
<subType subType="COW_HOLSTEIN">
    <visuals>
        <!-- Override the adult visual (minAge=18 already exists on Holstein) -->
        <visual minAge="18" image="images/store_myHolstein.dds" canBeBought="true"/>
    </visuals>
</subType>
```

Overridable visual properties: `visualAnimalIndex`, `image`, `canBeBought`, `description`.

> **`description` format asymmetry.** In an override or insert block, `description` is read as a single **attribute** (`description="$l10n_..."`), not as the `<description>` **child** elements used when defining a brand-new subtype. If you copy the child-element form into an override block, the descriptions are silently ignored.

> **`canBeBought` is a shipped default, not the final word.** The RL Menu's Settings tab has a **Choose Animals For Sale** button that lists every breed and age stage and writes the same `canBeBought` flag at runtime. A player's selection takes precedence over what your pack shipped and is saved with their game, so ship the default you think is right but do not rely on it staying that way. Clearing a selection back to your shipped value stops overriding it, so a later pack update is picked up again.

#### Texture Filtering

When multiple breeds share the same 3D model but use different texture rows from a texture atlas, use `textureIndexes` to restrict which variations a breed displays:

```xml
<visual minAge="18" visualAnimalIndex="2" image="images/store_myBreed.dds">
    <description>$l10n_animal_descriptionMature</description>
    <textureIndexes>
        <value>3</value>
        <value>4</value>
    </textureIndexes>
</visual>
```

This tells the engine to only use texture variations 3 and 4 from the model's variation list for this breed, rather than randomly picking from all available textures. This is essential when multiple breeds share one model config but need distinct appearances.

> **Caveat:** `textureIndexes` applies when defining a new subtype and when overriding an **existing** visual stage, but it is **ignored when an override inserts a new stage** (a new `minAge`) on an existing breed. Insert the stage first, then override it if you need texture filtering on it.

### Config Overrides

Config overrides replace the **entire model configuration** for an animal type. This is needed when your pack adds new 3D models or expanded texture atlases that aren't in the base game's model config.

```xml
<animals>
    <configOverrides>
        <override type="COW" configFilename="models/cow/animals.xml"/>
    </configOverrides>

    <!-- ... subtypes and overrides below ... -->
</animals>
```

The `configFilename` path is relative to the pack's mod directory. It points to a model config file (the same format the base game uses to define animal 3D models and their texture variations).

When a config override is applied, RLRM:

1. Replaces the model config path for that animal type
2. Reloads all model data from the new config
3. Re-links all existing subtypes' visual references to the new model objects
4. Re-applies any texture filtering (`textureIndexes`) on existing subtypes

> **Important:** Config overrides are a **total replacement** -- not additive. If two packs both override the model config for the same animal type (e.g., both replace the COW config), the second one completely overwrites the first. The first pack's visual references will point to models that no longer exist, causing broken or missing visuals.
>
> **Only one pack should provide a config override per animal type.** If you're creating a balance-only pack, don't include config overrides -- you don't need them and they'll prevent breed packs from working alongside yours.

Config overrides are processed **before** subtypes are loaded, so your new subtypes can reference `visualAnimalIndex` values from your custom model config.

### Breed Metadata

When adding new breeds, register their display names and in-pen marker colours so the game shows them correctly:

```xml
<animals>
    <breeds>
        <breed name="MYBREED"
               displayName="$l10n_breed_mybreed"
               markerColour="0.8 0.3 0.1"/>
    </breeds>

    <!-- ... subtypes below ... -->
</animals>
```

| Attribute | Description |
|-----------|-------------|
| `name` | Breed identifier (uppercase, matches the `breed` attribute on subtypes) |
| `displayName` | Localized name for the GUI. Use `$l10n_` prefix to reference translations. |
| `markerColour` | RGB colour of the in-pen marker shown on marked animals of this breed, as three space-separated floats (0.0-1.0) |

The `$l10n_` references are resolved from RLRM's own text table, which includes your pack's translations (loaded before breed metadata).

### Breeding Groups

Define breeding restrictions for your breeds. Animals in a breeding group can only breed with other animals in the same group.

```xml
<animals>
    <breedingGroups>
        <group name="MYGROUP" maxFertilityAge="120">
            <subType name="COW_MYBREED"/>
            <subType name="BULL_MYBREED"/>
        </group>
    </breedingGroups>
</animals>
```

| Attribute | Description |
|-----------|-------------|
| `name` | Group identifier (uppercase) |
| `maxFertilityAge` | Maximum breeding age in months for males in this group (optional) |

---

## Translations

Translation files provide localized text for breed names, fill type titles, and store descriptions. English is the required base language -- always provide an English translation file. Additional languages are optional.

### File naming

Files use the prefix from `rlrm_pack.xml` plus `_{lang}.xml`:

```
translations/
├── translation_en.xml    (required -- English base)
├── translation_de.xml    (optional -- German)
├── translation_fr.xml    (optional -- French)
└── ...
```

RLRM tries the player's game language first, then falls back to English, then to German. Only the first matching file loads - there is no per-key merging across languages, so each translation file must be complete on its own.

### File format

Standard FS25 translation XML:

```xml
<?xml version="1.0" encoding="utf-8" standalone="no" ?>
<l10n>
    <texts>
        <!-- Fill type names (shown in transport/trading UI) -->
        <text name="fillType_cow_mybreed" text="My Breed Cow"/>
        <text name="fillType_bull_mybreed" text="My Breed Bull"/>

        <!-- Breed display names (shown in animal details) -->
        <text name="breed_mybreed" text="My Breed"/>
    </texts>
</l10n>
```

These translations are loaded into RLRM's own text table, so they work with `$l10n_` references in your animals.xml and fill types.

---

## Fill Types

Each new breed needs a fill type registered in the game's fill type system. This is how FS25 tracks animals internally.

```xml
<?xml version="1.0" encoding="utf-8" standalone="no" ?>
<map>
    <fillTypes>
        <fillType name="COW_MYBREED" title="$l10n_fillType_cow_mybreed" showOnPriceTable="false">
            <physics massPerLiter="600.0" maxPhysicalSurfaceAngle="0"/>
            <economy pricePerLiter="4000"/>
            <image hud="$dataS/menu/hud/fillTypes/hud_fill_cow.png"/>
        </fillType>
        <fillType name="BULL_MYBREED" title="$l10n_fillType_bull_mybreed" showOnPriceTable="false">
            <physics massPerLiter="750.0" maxPhysicalSurfaceAngle="0"/>
            <economy pricePerLiter="4000"/>
            <image hud="$dataS/menu/hud/fillTypes/hud_fill_cow.png"/>
        </fillType>
    </fillTypes>
</map>
```

This uses the standard FS25 fill types format. The `$l10n_` titles reference your pack's translation files. You can reuse base game HUD icons (`$dataS/...`) or provide your own.

Fill types are only needed when adding new breeds. Balance packs that only override existing breeds don't need them.

---

## Load Order and Priority

RLRM's map bridges load before every pack, so a pack can override a map breed. Packs are loaded in **alphabetical order by FS25 mod name**. This order is deterministic and reproducible.

If two packs override the same property on the same subtype, the alphabetically later mod wins. You can use naming to control priority:

- `FS25_RLRM_CowBreeds` loads before `FS25_RLRM_ZZ_MyOverrides`
- A pack named with a `ZZ_` prefix can serve as a "final word" override layer

The load sequence within each pack is:

1. **Translations** -- loaded first so `$l10n_` keys resolve in later steps
2. **Fill types** -- registered so new subtypes can reference them
3. **Config overrides** -- model configs replaced before subtypes load
4. **Model reload** -- Lua-side model data refreshed from new configs
5. **Breed metadata** -- display names and marker colours registered
6. **New subtypes** -- loaded through the engine's `loadSubTypes`
7. **Property overrides** -- applied last, patching both existing and newly added subtypes
8. **Breeding groups** -- registered after all subtypes exist

---

## The modDesc.xml

A pack's `modDesc.xml` is a standard FS25 mod descriptor. It doesn't need any special entries -- the `rlrm_pack.xml` file is what RLRM looks for.

```xml
<?xml version="1.0" encoding="utf-8" standalone="no" ?>
<modDesc descVersion="106">
    <author>Your Name</author>
    <version>1.0.0.0</version>
    <title>
        <en>RLRM My Balance Pack</en>
    </title>
    <description>
        <en><![CDATA[Description of what your pack does.

Requires Realistic Livestock - Ritter version (FS25_RealisticLivestockRM).]]></en>
    </description>
    <iconFilename>$dataS/menu/hud/fillTypes/hud_fill_cow.png</iconFilename>
    <multiplayer supported="true"/>
</modDesc>
```

Mention the RLRM dependency in the description so players know the pack requires the base mod.

---

## Tips

- **Start with a balance pack** to learn the format. Override a few prices, test it, then build up from there.
- **Test in singleplayer first.** Use the console command `rmSetLoglevel * DEBUG` for detailed loading output in the game log.
- **Check the game log** for messages starting with `MapBridge: Animal pack` -- these show exactly what was detected, loaded, and any warnings.
- **Name your mod consistently.** Use the `FS25_RLRM_` prefix so players can identify it as an RLRM pack and so load order is predictable relative to other packs.
- **Don't use config overrides unless you need them.** If you're only changing values (prices, food, reproduction), skip config overrides entirely. This keeps your pack compatible with breed packs that do need them.
- **Use RLRM's own `xml/animals.xml` as reference** for the full subtype definition format, property names, and AnimCurve structures.

---

## Limitations

- **Cannot remove breeds.** Packs can add new breeds and override properties on existing ones, but cannot remove a breed that RLRM or another pack defines. This is a limit on what a *pack* can do, not on the player: the **Choose Animals For Sale** setting lets them hide any breed or age stage from the dealer, which stops it being stocked without removing its definition.
- **Cannot add new animal types.** Packs can only add subtypes within existing types (COW, PIG, SHEEP, HORSE, CHICKEN, ALPACA while the Beans & Alpacas Expansion is active, and any types added by the map). Creating an entirely new animal type requires map-level support.
- **Cannot modify diseases.** The disease system is not exposed to packs.
- **One config override per animal type.** If two packs both override the model config for the same animal type, only the last one loaded takes effect and the other pack's visuals will break. RLRM detects this collision and warns the player - a startup dialog plus a log warning naming the packs involved. See [Config Overrides](#config-overrides).
- **No explicit priority system.** Load order is strictly alphabetical by mod name. There's no way to declare "load after pack X" -- use naming conventions to manage order.
