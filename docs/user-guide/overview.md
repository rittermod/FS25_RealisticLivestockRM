# Realistic Livestock RM - Overview

Realistic Livestock RM transforms the animal system in Farming Simulator 25. Instead of anonymous clusters, every animal is a unique individual with its own genetics, health history, and lifecycle.

> **Note:** This documentation was generated with AI assistance and may contain inaccuracies. If you spot an error, please [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues).

---

## What Changes

### Every Animal Is Unique

Each animal you buy or breed is tracked individually. They have a name tag, a birthday, and four or five genetic traits that make them different from every other animal in your herd. Two Holstein cows bought on the same day will produce different amounts of milk, eat different amounts of food, and sell for different prices.

### Genetics

Every animal is born with genetic traits rated from Extremely low to Extremely high - five for most species, four for pigs and horses, which have no Productivity trait:

- **Health** - Surviving a disease, daily health, and longevity
- **Fertility** - Breeding success rate
- **Productivity** - Milk, egg, wool, and fleece output (cows, sheep, goats, chickens, alpacas only)
- **Quality** - Sell price and meat value
- **Metabolism** - Food consumption, weight gain and target weight. Too little or too poor a feed slows growth, growth stops while food is at or below the level where health starts to fall, and below that level animals lose weight, more the further their food falls short

Offspring inherit traits from their parents, so selective breeding pays off over time. Dealer animals vary widely, and occasionally you'll find an exceptional one - or a dud.

See the [Genetics Guide](guide-genetics.md) for the full rating scale and breeding tips.

### Animal Values

Every animal is valued as meat, as breeding stock and as production stock, and it sells for the highest of the three. Weight, age, genetics, health and pregnancy all move the values, and the animal details show them.

See the [Animal Values Guide](guide-animal-values.md) for what moves each value and when to sell.

### Realistic Breeding

Reproduction requires a male and female of the same species in the same pen. Each species has different breeding ages, gestation periods, and litter sizes:

| Animal | Gestation | Typical Offspring |
|--------|-----------|-------------------|
| Cattle | 9 months (Water Buffalo 10) | 1 calf (twins uncommon) |
| Pigs | 4 months | ~12 piglets (up to 16) |
| Sheep / Goats | 5 months | 2 lambs (twins usual) |
| Horses | 11 months | 1 foal |
| Chickens | 2 months | ~5 chicks (up to 12) |
| Alpacas | 11 months | 1 young (twins uncommon) |

Males and females have different fertility windows - boars retire from breeding at just 4 years while sows can breed until 8 years. Cows lactate for 10 months after giving birth, during which they produce milk but need more food and water.

**Artificial Insemination** is available through the livestock menu if you don't want to keep a male.

See the [Breeding Guide](guide-breeding.md) for full details per species.

### Animal Management

Individual animals can be monitored, marked, and castrated:

- **Monitoring** - Put a monitor on an animal to see its health, weight, food, water and straw use, and production. Without one, these stay hidden on the Manage tab, on the HUD and in the CSV export. Monitors are free. A removed monitor comes off at the start of the next month. The **Monitor** page in the ESC menu lists your pens with their monitored animals, fees and totals, and can apply or remove monitors for a whole pen.
- **Marking** - Mark animals for visual identification in your herd
- **Castration** - Castrate males to stop them breeding. Castrated animals grow faster but cannot breed; castrating a male with better than average genetics removes his breeding value for good. They keep their genetics; only their fertility reads Infertile. Roosters cannot be castrated.
- **HUD boxes** - Look at an animal in a pen to see its details on the HUD, with a **Genetics** box, a **Diseases** box if it is showing symptoms, and a **Monitor** box if it has a monitor.

In multiplayer you need the **trade animals** farm permission to monitor, mark, rename or castrate an animal, or to treat, vaccinate or cull it.

### Diseases

All ten of the mod's diseases:

| Disease | Affects | Treatable? | Key Impact |
|---------|---------|------------|------------|
| Mastitis | Cows, Goats | Yes | Stops milk production (lactating animals only) |
| CVM | Cattle (genetic) | No | Carrier cows produce extra milk while **Diseases** is on, but affected animals are sick for life |
| Foot and Mouth | Cows, Sheep, Goats, Pigs | Yes | Spreads fast; milk severely reduced, major price loss |
| PED | Pigs | Yes | Worst in young piglets; drastically more liquid manure |
| Avian Flu (LPAI) | Chickens | Yes | Egg production severely reduced while a bird is sick |
| Avian Flu (HPAI) | Chickens | No | Rare but almost always fatal; cull sick birds |
| BRD | Cattle | Yes | Worst in calves; less milk |
| Pulpy Kidney | Sheep, Goats, Alpacas | Yes (cures about half the time) | Never spreads, but high fatality, worst in lambs, kids and young alpacas |
| Colic | Horses | Yes (cures about half the time) | Major price loss; never spreads |
| Footrot | Cattle, Sheep, Goats | Yes (cures about 9 times in 10) | Never fatal, but lingers for months untreated and cuts milk and wool |

Diseases can spread between animals in the same pen, but never pass between pens. An animal that recovers from a disease is immune to it for a time. Five diseases can be prevented with a vaccine - see [Vaccination](guide-diseases.md#vaccination).

See the [Disease Guide](guide-diseases.md) for prevention and treatment strategies.

### Death

Animals can die from:

- **Old age** - Each species has a natural lifespan. Old-age deaths start at about 5 years for chickens and about 25 years for horses, and most animals die well before the maximum (8 years for chickens, 30 for horses), which only the best health genetics get close to
- **Low health** - Unhealthy animals face increasing death risk
- **Accidents** - Random events affected by weather conditions. An accident pays a third of the animal's meat value; chickens pay nothing
- **Disease** - A sick animal can die of its disease (see the [Disease Guide](guide-diseases.md#death-risk))
- **Birth** - A stillbirth can occasionally cost the mother her life too, which is only a real risk with poor health genetics (see the [Breeding Guide](guide-breeding.md#pregnancy-complications))

Death mechanics can be fully disabled or adjusted in the mod settings.

### Configurable Settings

Almost everything can be tuned to your preference:

- Toggle death on/off and set the **Diseases** difficulty (**Off** / **Easy** / **Normal** / **Hard** / **Very hard**)
- Switch individual diseases off with **Choose Diseases**, so no new cases of them start
- Scale food consumption up or down
- Adjust accident probability
- Control dealer stock size
- Choose which breeds and age groups the animal dealer offers at all
- Set how good - and how expensive - the dealer's animals are (Budget / Standard / Premium)
- Customise ear tag colours
- Display genetics values in animal names (short or detailed format)
- Export animal data to CSV
- Choose between individual event messages or daily summaries

All of these live in the RL Menu's Settings tab - the in-game menu's Game Settings page has an **Open Settings** button (under "Realistic Livestock") that takes you straight there. See the [Settings Reference](reference-settings.md) for all options.

### Livestock Menu

Open the **RL Menu** with **Right Shift + O** in-game - or, from the ESC menu's **Animals** page, select a pen and press **R** ("Manage Animals"). It has eight tabs:

- **Buy** - Purchase animals from the dealer with full genetics preview
- **Sell** - Sell animals back to the dealer
- **Move** - Transfer animals between your husbandries, or deliver them to a butcher (an Extended Production Point). A butcher refuses sick animals and animals outside its age range.
- **Manage** - The animal details show the animal's breed, or its own name if it has one, with its overall genetics beneath, then its condition (health, age, weight against the normal weight for its age, disease, offspring) beside its production (breeding, which for a pregnant animal shows the litter size and due date, then lactation and output), what it is worth as meat, as breeding stock and as production stock, its genetics, its diseases, and what it eats, drinks and produces per day. Health, weight, lactation, output and the per-day amounts show only on an animal with a monitor; the Buy and AI tabs show them all, and the Buy tab adds the asking price. When another mod changes an animal's sale price without changing its values, the other tabs also show the sale price. Values that need attention soon show in orange, and values that need action now in red; these colours and the pen's food colours follow the game's colour-blind setting. The pen pane also estimates how many months the pen's food will last, and turns orange, then red, when only a day or two of feed is left.
- **Artificial Insemination** - Browse and buy stored semen for artificial breeding without keeping males
- **Messages** - Track births, deaths, diseases, and other events. A red triangle marks a problem you can still act on, such as a disease showing, a treatment that failed or an overcrowded pen; an orange one marks a setback such as a death or a failed insemination; a green circle marks good news such as births and cures. Routine entries have no icon, and the colours follow the game's colour-blind setting.
- **Herdsman** - Automate daily herd chores with rules: sell, move, buy, cull, treat, vaccinate, castrate, name, inseminate, or look after your horses - applied to the animals a saved filter picks, in the pens you choose. See the [Herdsman guide](guide-herdsman.md).
- **Settings** - Adjust every RLRM option: the death toggle and the **Diseases** level, food scaling, dealer stock size, how good the dealer's animals are, which breeds and age groups the dealer offers, ear tag colours, genetics display, how many animals are shown in 3D per pen, CSV export, and more. This tab also hosts the **saved filter** editor.

The menu shows fewer tabs when you open it somewhere else. At the animal dealer you get **Buy**, **Sell**, **Manage** and **Insemination**. With a livestock trailer at the dealer you get **Buy** and **Sell**. With a trailer anywhere else, such as at a pen or a butcher, you get a single **Transfer** tab for loading and unloading animals.

**Saved filters** let you narrow the Buy, Sell, Move, and Manage lists to just the animals you care about - and they are how the Herdsman targets animals. Press **F** on any of those screens to cycle them. See the [Saved Filters guide](guide-saved-filters.md).

### Controls

| Key | Action | Where |
|-----|--------|-------|
| **Right Shift + O** | Open RL Menu | In-game |
| **R** | Open Manage Animals | Animal menu |
| **A** | Select / deselect | Buy, Sell and Move tabs, checklist dialogs |
| **S** | Select / deselect section | Choose Animals For Sale |
| **X** | Mark animal | Manage tab |
| **M** | Toggle monitor | Manage tab |
| **I** | Insemination | Manage tab (females only) |
| **C** | Castrate | Manage tab (males only, not roosters) |
| **D** | Disease treatment | Manage tab |
| **N** | Rename animal | Manage tab |
| **F** | Cycle saved filter | Animal lists |

*Right Shift + O, R, A, S, M, I, D, N and F can be remapped in the game's input settings. X, C and Space are fixed menu keys.*

### Map & Mod Support

RLRM works on virtually any map out of the box - it does not need to be on a list. The maps below are special only because they add their own custom animal types or breeds; for those, the mod includes built-in support and auto-detects the installed map version so the custom animals also get full breeding and reproduction. On any other map, the standard animals just work.

- **[Hof Bergmann](map-hof-bergmann.md)** - Ducks, geese, cats, rabbits, alpacas, and quail fully supported with breeding, genetics, and reproduction. See the [dedicated page](map-hof-bergmann.md) for supported versions and known limitations (pasture bulls, dogs).
- **[Witcombe](map-witcombe.md)** - UK breeds (Jersey, Gloucestershire Old Spot, Texel, Suffolk, Blue Faced Leicester) plus rabbit keeping, fully supported with breeding, genetics, and reproduction. See the [dedicated page](map-witcombe.md) for supported versions and the Hereford heritage profile.
- **[Le Mechet](map-le-mechet.md)** - French breeds (Charolais, Montbeliarde, Simmental, Vosgienne) fully supported with breeding, genetics, and reproduction, using the map's native 3D models. See the [dedicated page](map-le-mechet.md) for supported versions and caveats.
- **[Geistal](map-geistal.md)** - a drake so ducks breed with drakes instead of roosters, rabbit breeding and litters, and realistic duck and rabbit weights. See the [dedicated page](map-geistal.md) for supported versions and what an older save sees.

If a map updates to a version that hasn't been tested yet, you'll see a warning dialog when the game starts. The dialog includes a link to report any problems.

- **Extended Production Point (EPP)** - Basic support for moving animals to EPP butchers

*Looking for more breeds or animal types? See the [FAQ](faq.md#can-you-add-more-breeds-or-animal-types) for what's possible.*

---

## Species Factsheets

Each species has a detailed factsheet with breed comparisons, production ranges, and pricing:

- [Cattle Factsheet](factsheet-cattle.md) - 8 breeds from dairy Holsteins to beef Angus
- [Pigs Factsheet](factsheet-pigs.md) - 3 breeds with massive litter sizes
- [Sheep & Goats Factsheet](factsheet-sheep.md) - 4 sheep breeds + goats
- [Horses Factsheet](factsheet-horses.md) - 8 colour variants
- [Chickens Factsheet](factsheet-chickens.md) - Hens and roosters
- [Alpacas Factsheet](factsheet-alpacas.md) - Four coat colours with happiness and fleece (Beans & Alpacas Expansion)

## Guides

- [Genetics Guide](guide-genetics.md) - Trait ratings, breeding strategy, the CVM dilemma
- [Animal Values Guide](guide-animal-values.md) - Meat, breeding and production values, and when to sell
- [Disease Guide](guide-diseases.md) - Prevention, treatment, and immunity
- [Breeding Guide](guide-breeding.md) - Fertility windows, offspring tables, lactation
- [Saved Filters](guide-saved-filters.md) - Build reusable animal filters and use them in-game
- [Herdsman Automation](guide-herdsman.md) - Automate selling, buying, moving, and more with daily rules
- [Hof Bergmann Map Support](map-hof-bergmann.md) - Exotic animals, supported versions, known limitations
- [Witcombe Map Support](map-witcombe.md) - UK breeds, supported versions, and the Hereford heritage profile
- [Le Mechet Map Support](map-le-mechet.md) - French breeds, supported versions, and caveats
- [Geistal Map Support](map-geistal.md) - ducks and drakes, rabbits, supported versions, and what an older save sees
- [Animal Packs](guide-animal-packs.md) - Installing and using third-party animal packs
- [Breeding Reference](reference-breeding.md) - Per-breed breeding ages, gestation, and litter sizes
- [Settings Reference](reference-settings.md) - Every configurable option explained
- [Mod Compatibility](reference-mod-compatibility.md) - Blocking conflicts and known-working integrations
- [FAQ](faq.md) - Common questions about genetics inheritance, breeding, and more
