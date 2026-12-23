# Frequently Asked Questions

Common questions about Realistic Livestock RM, covering genetics, breeding, diseases, and mod scope.

> **Note:** This documentation was generated with AI assistance and may contain inaccuracies. If you spot an error, please [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues).

---

## How can offspring have worse genetics than their parents?

**Short answer:** Breeding two high-genetics animals improves your odds of good offspring, but it doesn't guarantee every single one will match the parents. Some calves will be better, some will be worse - that's how real genetics works, and the mod simulates this.

### What changed from the original mod

Arrow-kb's original version used a simple model where offspring were randomly placed somewhere between the two parents' values. No variation beyond that range and no chance of outperforming the parents. It was predictable but unrealistic.

The current version uses a more realistic genetic model: the offspring's trait value is based on the **average of both parents** plus some **random variation**. This means offspring can exceed both parents - or fall below both.

### Why it happens

Each parent carries a mix of "good" and "not so good" genes. A high-producing cow doesn't only carry great genes - she also carries some weaker ones that aren't visible in her own stats. When two parents each pass a random half of their genes to the calf, the calf might inherit an unlucky combination and end up worse than either parent.

### What the mod does

The mod calculates the average of both parents' trait values (the "mid-parent value"), then adds random variation using a bell curve. Most offspring land near that average, but some land higher and some lower - with roughly equal probability in both directions.

```mermaid
%%{init: {"themeVariables": {"xyChart": {"plotColorPalette": "#1565c0"}}}}%%
xychart-beta
    title "Offspring Trait Distribution Around Mid-Parent Value"
    x-axis "Trait Value (relative to mid-parent)" ["Much Lower", "Lower", "Slightly Lower", "Mid-Parent", "Slightly Higher", "Higher", "Much Higher"]
    y-axis "Likelihood" 0 --> 100
    bar [2, 16, 63, 100, 63, 16, 2]
```

*Most offspring cluster around the mid-parent average. A few will be noticeably better or worse. Extreme outliers in either direction are rare but possible.*

### The ceiling on top genetics

Nothing in the mod pulls animals back towards a population average: offspring always centre on their own parents. The one limit is the top of the scale. Parents up there have little room above them and plenty below.

In the mod, breeding two "Extremely high" productivity cows will produce calves that are above average - but many of them will be "Very high" rather than "Extremely high." A calf that would land above the ceiling stops there, so the calves of such a pair average a little below their parents. A mid-range herd has no such limit: its average stays where it is and the animals just spread wider.

### Where you'll notice it first

Chickens cycle through generations much faster than other animals (2-month hatching vs 9-month cattle gestation), so this variation shows up in your chicken flock first. If you're seeing unexpected drops in egg production across generations, this is likely why.

### The good news - but it takes work

Over many generations, consistently breeding your best animals **does** improve the herd average. But "consistently" is the key word - you have to actively manage who breeds with who. If you let a herd stay together through multiple generations without culling, lower-genetics offspring will breed with each other and the herd average stops improving: a mid-range herd just spreads wider, and a top herd slips a little.

To maintain a top-tier herd:

- **Cull low-genetics animals** from your breeding stock - sell or castrate them
- **Only let your best breed with your best** - don't leave it to chance
- **Check offspring genetics** each generation and remove underperformers

This is more work than the old model, but it's what real livestock farmers do - and it makes the breeding game genuinely interesting as a long-term strategy rather than a one-time setup.

See the [Genetics Guide](guide-genetics.md#breeding-inheritance) for practical breeding strategies.

### Further reading

For the curious, here's the real science behind the simulation:

- [The Infinitesimal Model](https://en.wikipedia.org/wiki/Infinitesimal_model) - Wikipedia - the formal genetics model behind the simulation
- [Mendel's Law of Segregation](https://www.khanacademy.org/science/ap-biology/heredity/mendelian-genetics-ap/a/the-law-of-segregation) - Khan Academy - why gene inheritance is random
- [Estimating Trait Heritability](https://www.nature.com/scitable/topicpage/estimating-trait-heritability-46889/) - Nature - how heritability works in real livestock breeding

---

## What breed will my cross-bred offspring be?

**Short answer:** Each offspring independently has a 50/50 chance of being either parent's breed. There's no visual blending - the calf, piglet, or lamb will look exactly like one parent's breed or the other.

### How it works

When a male and female of different breeds produce offspring, the mod flips a coin for each baby:

```mermaid
flowchart TD
    A["Offspring born"] --> B{"Artificial\ninsemination?"}
    B -->|Yes| C["Always mother's breed"]
    B -->|No| G{"Eligible\nfather?"}
    G -->|No| C
    G -->|Yes| D{"Coin flip\n(per offspring)"}
    D -->|50%| E["Father's breed"]
    D -->|50%| F["Mother's breed"]
```

Each offspring in a litter or set of twins rolls independently, so siblings from the same birth can be different breeds. A Berkshire sow bred by a Landrace boar might produce a litter with a mix of Berkshire and Landrace piglets.

The coin flip needs an eligible father. A male with poor fertility genetics stops fathering earlier than the age limit, so a female can still conceive with only him in the pen, but her young get no recorded father and take her breed.

### Artificial insemination is different

When using artificial insemination (AI), offspring **always** inherit the mother's breed. The straw shows the sire's breed, but only his genetics carry over at conception, so there's no coin flip - it defaults to the mother's breed every time.

If you want all offspring to match a specific breed, AI gives you that control.

### Breed is not the same as genetics

This is the most common point of confusion. Breed determines **appearance** - what the animal looks like. Genetics determine **traits** - productivity, health, fertility, quality, and metabolism.

When cross-breeding:

- **Breed:** One parent or the other (coin flip)
- **Genetic traits:** Always a blend of both parents

So an Angus calf born from an Angus bull x Holstein cow pairing will *look* Angus, but its milk productivity, health genetics, and other traits are still influenced by the Holstein mother. The breed coin flip doesn't affect genetic inheritance at all.

### What about breed-locked animals?

Water Buffalo and Goats can only mate within their own breed (see [Breed Restrictions](guide-breeding.md#breed-restrictions)), so in natural mating the question of offspring breed doesn't arise - both parents are always the same breed. AI is the exception: a straw from any breed of the same animal type can be used, so the sire's genetics can come from another breed, but the offspring still take their mother's breed.

### Quick reference

| Scenario | Offspring Breed |
|----------|----------------|
| Same-breed parents | Always that breed |
| Different breeds, natural mating | 50% chance of either breed (per offspring); mother's breed if there is no eligible father |
| Different breeds, AI | Always mother's breed |
| Breed-locked types | Always mother's breed (natural mating stays within the breed; an AI straw can be any breed of the type) |

See the [Breeding Guide](guide-breeding.md#offspring-breed) for examples and practical tips.

---

## Why do I only see one animal per pen?

**Short answer:** That is a display setting, not a broken herd. Open **RL Menu > Settings > General > Set Maximum Visual Animals** and check the value.

The setting caps how many animals are **drawn in 3D** in each pen. It does not touch your herd: every animal still exists, eats, produces, breeds and ages exactly as before, and the Manage list shows them all. It exists because rendering a hundred individual animals per pen is expensive, so the cap protects your frame rate.

Two things about it surprise people:

- **It is per machine, not per savegame.** It lives in `modSettings/FS25_RealisticLivestockRM/Settings.xml`, is not saved with your farm, and is not synced in multiplayer - every player sets their own, and any player can change it.
- **It survives a restart.** Whatever value was last applied is read back on every launch, so a low value stays low until you change it.

To fix it: open the dialog, drag the slider or use the **Recommended** button (which picks a value based on your graphics settings), then press **Apply**. Moving the slider alone does nothing - the value is only stored when you press Apply.

To check the value without opening the menu, search your `log.txt` for `Maximum number of visual animals:` - it is written once at startup.

---

## Does the mod work on my map?

Almost certainly yes. RLRM works on virtually any map - it does not need to be on a supported list. The maps listed in the docs are only the ones that add their *own* custom animal types or breeds, which need built-in support so those extras also get genetics and breeding. On any other map, the standard FS25 animals work normally.

(Rare exception: a map that heavily replaces the animal husbandry setup could clash - if something looks off, [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues).)

---

## Can you add more breeds or animal types?

**Short answer:** Yes - the mod supports **[Animal Packs](guide-animal-packs.md)**, third-party mods that can add new breeds or adjust animal balance. Modders can create packs that range from simple balance tweaks to full breed additions with custom visuals.

### Animal Packs

Animal packs are the recommended way to add breeds or customise animal properties. A pack is a standard FS25 mod that RLRM discovers and loads automatically - just enable it alongside the main mod. No manual XML editing required.

Packs can:

- **Add new breeds** with custom 3D models, textures, and store images
- **Adjust balance** on existing breeds - prices, food consumption, production rates, reproduction timing

See [Animal Packs](guide-animal-packs.md) for how to install and use them, or [Creating Animal Packs](guide-creating-packs.md) if you're a modder interested in making your own.

### Why the mod doesn't include new breeds itself

Creating animal breeds requires 3D models, textures, and animations - a completely different skill set from the scripting and game mechanics this mod focuses on. The mod works with whatever breeds the base game and DLCs provide (currently 8 cattle breeds, 3 pig breeds, 5 sheep/goat breeds, 8 horse colour variants, chickens, and alpacas).

Each breed in Realistic Livestock has detailed configuration: food consumption curves by age, production rates at different life stages, target weights, sell prices, breeding parameters, and more. Adding a breed properly is a two-part job:

1. **The 3D model** - visual appearance, textures, animations (modelling skill)
2. **The simulation data** - realistic food, production, pricing, and breeding curves (XML configuration)

Ritter can do part 2 but not part 1. The animal pack system makes it possible for modellers to handle part 1 while RLRM handles the integration.

### Map-based animals

When a map includes its own animal types or breeds, the mod can add built-in support with full breeding and reproduction. **[Witcombe](map-witcombe.md)** adds new *breeds* within the standard cow, pig, sheep, and rabbit types (Jersey, Gloucestershire Old Spot, Texel, Suffolk, Blue Faced Leicester) - and corrects Hereford on the map with a heritage profile. **[Le Mechet](map-le-mechet.md)** adds French cattle breeds (Charolais, Montbeliarde, Simmental, Vosgienne). **[Geistal](map-geistal.md)** adds a drake for its ducks and corrects rabbit breeding. **[Hof Bergmann](map-hof-bergmann.md)** instead adds exotic animal *species* (ducks, geese, cats, rabbits, alpacas, quail).

The mod uses **version-aware map support**. It detects which version of a supported map you have installed and loads the matching configuration automatically. This means:

- **Tested version** - Everything works seamlessly. No action needed.
- **Untested version** (e.g., the map author released an update before the mod was updated) - You'll see a warning dialog when the game starts. The warning includes a link to report problems so support can be added for the new version.

If you're playing a map with custom animals that aren't supported yet, [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues) and it can be considered.

### Legacy: Custom Animals setting

Before the pack system existed, the only way to add breeds was by manually merging XML files and loading them through the [Custom Animals](reference-settings.md#custom-animals) setting. That setting is no longer shown on the Settings tab, so you cannot turn it on or off in the game.

A singleplayer save that already has it on keeps loading its custom file for now, and installing an animal pack does not turn the custom file off. A custom file made before version 1.5 lacks the new value and growth data unless it was updated for it. For a new save, use an animal pack instead: packs layer on top of the mod's own animals and need no manual XML merging.

Don't confuse this with **Choose Animals For Sale**, which is a separate mechanism and neither replaces the other. Custom Animals swaps the whole animal definition file; the selector only decides which of the breeds you already have get stocked by the dealer.

### A note on unauthorized breed packs

Some breed packs floating around online are stolen copies of other mods with minor texture swaps. These are not supported and may cause conflicts. Stick to breed packs from known sources like the official [Farming Simulator mod hub](https://www.farming-simulator.com/mods.php?title=fs2025).

---

## How do I stop the dealer offering a breed or age group?

**Short answer:** RL Menu -> **Settings** -> **Choose Animals For Sale**. Untick whatever you don't want, press **OK**, and the dealer restocks without it.

The selector is grouped into sections - **one per breed and sex**, so "Holstein" and "Holstein Bull" are two separate sections. Each section lists one row per age group, labelled in months. Holstein cows, for example, show four: `0-5 months`, `6-11 months`, `12-17 months` and `18-72 months`. How many groups an animal has, and where they split, varies. A row is ticked when the dealer currently offers that group: on a clean install everything starts ticked, and once you start making changes the ticks reflect your own choices.

Handy while you are in there: **Select All / Select None** (**Space**) applies to the whole list, **Select Section / Deselect Section** (**S**) applies only to the section you are on, and you can toggle the highlighted row with **A**.

A few things worth knowing:

- **It only affects new dealer stock.** Animals you already own are untouched, keep producing, and keep breeding normally. Nothing is deleted, and artificial insemination is unaffected.
- **OK restocks the WHOLE dealer.** Not just what you changed - every animal type is re-rolled, exactly as if you had pressed Reset Animal Dealer, so your pig, sheep, horse and chicken stock is replaced too. **Back** discards your changes. Pressing OK without having actually changed anything leaves the stock alone - as does re-making a change another admin already made.
- **Tick it back to undo.** Setting a row back to the value it originally shipped with stops overriding it, so a later mod update to that default will be followed again.
- **It is saved with your game**, and in multiplayer it is server-wide and admin-only - other players see the setting but cannot change it.
- **Pack breeds work the same way.** Breeds added by an [animal pack](guide-animal-packs.md) appear in the selector alongside the built-in ones, and pack breeds may ship with some age groups already switched off. A row you unticked is remembered even if you remove the pack and add it back - as long as the pack still uses the same age groups. If a pack update shifts its age groups, the old entry is orphaned.

Hiding every age group in a section removes that section's animals from the dealer. Remember the sex split: to drop a breed completely, untick every group in **both** of its sections. Hiding every buyable animal of a type leaves that type's dealer list empty - which is allowed, if that is what you want.

---

## Why are the dealer's animals so poor - or so expensive?

**Short answer:** RL Menu -> **Settings** -> **Dealer Animal Quality**. One setting decides both how good the dealer's stock is and what it costs.

- **Budget** - the dealer stocks weaker animals and asks barely more than they are worth. Cheap to buy from, slow to build a strong herd from.
- **Standard** - the default, and exactly how the mod behaves without touching the setting: the full natural spread of animals at the usual dealer price.
- **Premium** - the dealer stocks strong animals only, and charges a steep premium for them.

A few things worth knowing:

- **Roughly one animal in thirteen ignores the setting**, in either direction. A Budget dealer can be hiding a genuinely good animal, and a Premium one can offer something ordinary at a premium price. That is deliberate - it keeps it worth actually reading the list.
- **Changing the setting restocks the dealer.** An animal's genetics are fixed when it is generated, so existing stock cannot be re-graded - it is replaced. Animals you already own are untouched, and the AI animals used for insemination are not affected at all.
- **The herdsman pays the same price you do.** If you have it buying animals for you, it budgets at the active setting's markup.
- **In multiplayer it is server-wide and admin-only** - other players see the setting but cannot change it.

Don't confuse this with **Genetics Display**, which only changes whether genetics numbers are shown in animal names. It has no effect on what the dealer offers.

---

## How do I buy many animals of the same kind?

**Short answer:** There is no order for a fixed number of one breed, but you can fill the dealer with the kind you want and buy many at once.

1. Open RL Menu -> **Settings** and set **Max Dealer Animals** to 200. The limit counts for each animal type.
2. Press **Choose Animals For Sale** and untick the breeds and age groups you don't want. When you press **OK**, the dealer restocks with only the kinds you left ticked.
3. On the **Buy** tab, tick the animals you want with **A** and buy them together.

In multiplayer, only an admin can change these settings, and they change the dealer for everyone.

To keep buying over time, give the [Herdsman](guide-herdsman.md) a **Buy** task. It buys animals that match a saved filter every day, up to the number and the budget you set.

---

## Why did my animals' weights and prices change after I updated to version 1.5?

**Short answer:** Version 1.5 gave every breed its real weight and growth, and a new way to set prices. Animals from an older save need time to reach their new weights.

- **Weights:** animals in your pens move toward the new normal weight for their age. Some take many months. Until then, those that sell for meat sell above or below what they will be worth. Animals at the dealer keep their old weight until they are sold or replaced.
- **Prices:** an animal now sells for the highest of its meat, breeding and production value. The fixed extras for pregnancy, lactation and castration are gone. See the [Animal Values Guide](guide-animal-values.md).
- **Horses and alpacas:** their prices now follow real prices by age, and fall in old age.
- **Filters and tasks:** saved filters and Herdsman tasks with a **Weight** condition may need new numbers.
- **Animal packs:** a pack made before 1.5 can give its breeds odd weights and prices - see [Packs made before version 1.5](guide-animal-packs.md#packs-made-before-version-15).

---

## How do I protect my animals from diseases?

**Short answer:** vaccinate. Open the animal's **Diseases** dialog (the Diseases button on the **Manage** tab), select the disease and press **Vaccinate**. One dose protects it at once: while protected it cannot catch that disease and does not spread it.

Five diseases have a vaccine:

| Disease | Animals | Protection | One dose |
|---------|---------|------------|----------|
| Mastitis | Female cows and female goats | 12 months | $20 |
| PED | Pigs | 6 months | $15 |
| BRD | Cattle | 12 months | $30 |
| Pulpy Kidney | Sheep, goats and alpacas | 12 months | $15 |
| Footrot | Cattle, sheep and goats | 6 months | $10 |

A few things worth knowing:

- **Newborns can be born protected.** A sow protected against PED gives her piglets 1 month of protection, and a ewe, doe or female alpaca protected against pulpy kidney gives her young 2 months - as long as her own protection still runs on the day she gives birth. Vaccinate the young ones before it runs out.
- **Recovering protects too.** An animal that recovers from a disease is immune to it for a time, and a mother immune after recovering passes protection to her newborns just as a vaccinated one does.
- **Vaccinate before the disease shows.** A dose given to an animal that has already caught the disease does nothing, and is still charged.
- **The rest have no vaccine.** For foot and mouth, treat at once and, on **Easy** and **Normal**, move a new case into an empty pen the day it shows; cull an Avian Flu (HPAI) case the day it shows; breed CVM carriers only with non-carriers.

The **Diseases** setting decides how often animals fall ill in the first place. The [Disease Guide](guide-diseases.md#vaccination) has the full details.

---

## Where are the alpacas?

Alpacas need the **Beans & Alpacas Expansion**, with one exception: **[Hof Bergmann](map-hof-bergmann.md) v1.4** has its own alpacas, which get males and breeding from Realistic Livestock but no happiness or fleece. See the [Alpacas Factsheet](factsheet-alpacas.md) for breeding ages, weights and prices.

With the expansion, Realistic Livestock adds a male for each of the four coat colours, because a female needs a male in the pen to get pregnant (an AI straw works too). Males count toward the alpaca shed's limit of 16 animals, so leave room for one.

Every alpaca from the expansion, male or female, carries **happiness** and **fleece**, shown on the **Manage** tab, its HUD box and the dealer card:

- **Fleece** grows every day. A content alpaca grows a full coat's worth faster than an unhappy one, and the growth per month is about the same whatever your month length. From 40% fleece an adult alpaca (14 months and older) shows its woolly coat; below that it looks sheared.
- **Happiness** drops a little every day. A happier alpaca sells for more and grows its fleece faster. From 14 months, when it can be led, happiness also helps keep its health up, so an adult that is never led needs hay to stay healthy; a younger alpaca's health depends on its food alone.
- Alpacas from the dealer arrive sheared, at no happiness and no fleece.

The **animal worker** shears woolly alpacas once a year and leads them every day, which raises their happiness. A sheared alpaca's fleece scales with its fleece genetics. The fleece fills a pallet only in a shed with a fleece pallet (the expansion's alpaca shed); in any other pen the alpacas are still sheared, but the fleece is not collected.

From 14 months an alpaca can be **led out of the shed on the leash** and back again. Walking it raises its happiness. A woolly alpaca led into the alpaca shed can be **sheared by hand**, and its fleece fills the shed's fleece pallet.

Any alpaca, on Hof Bergmann too, can catch [pulpy kidney](guide-diseases.md#pulpy-kidney), with the same risk, treatment, immunity, vaccine and mother's protection as sheep and goats. It slows growth and a sick alpaca cannot be sold at the dealer until it recovers, but fleece is unaffected.

---

## Does Realistic Livestock support Hof Bergmann 1.5?

**Short answer:** No. Realistic Livestock supports Hof Bergmann 1.3.0.1 to 1.4.5.0. Version 1.5 is not supported.

Hof Bergmann 1.5 differs too much from the base game and the other maps the mod supports. Supporting it would mean changing how Realistic Livestock works for this one map, which adds complexity and the risk of new bugs for everyone, so it is not planned for now.

The mod still loads on 1.5 with its Hof Bergmann 1.4 configuration, and the "not tested" warning dialog at game start is expected. Some things do not work on 1.5, including:

- bought bulls cannot be placed in any pasture or barn
- cows in the cowshed cannot be milked
- sheep cannot be sheared, by hand or automatically

The newest supported version is 1.4.5.0, which still has some known limitations - see [Known Limitations](map-hof-bergmann.md#known-limitations). See [Hof Bergmann Map Support](map-hof-bergmann.md#supported-versions) for the version table.

---

## Why don't Hof Bergmann pasture bulls breed like cattle?

**Short answer:** Hof Bergmann's pasture bulls are a completely different animal type from cattle. The game engine doesn't allow animals of different types to breed with each other, and this isn't something the mod can work around.

### The technical reason

In FS25, every animal belongs to an **animal type** - COW, PIG, SHEEP, CHICKEN, and so on. Breeding only works between animals of the same type. RLRM's cattle bulls (Holstein Bull, Angus Bull, etc.) are all subtypes of the **COW** type, which is why they can breed with cows.

Hof Bergmann adds a separate **BULL** animal type for its decorative pasture bulls. As far as the game engine is concerned, a BULL-type animal and a COW-type animal are as different as a cow and a chicken. They have separate husbandries, separate slot systems, and no mechanism to interact.

```mermaid
flowchart LR
    subgraph COW["COW Type (shared husbandry)"]
        direction TB
        HC["Holstein Cow"] ---|"can breed"| HB["Holstein Bull"]
        AC["Angus Cow"] ---|"can breed"| AB["Angus Bull"]
        HC --- AB
        AC --- HB

    end
    subgraph BULL["BULL Type (separate husbandry)"]
        PB["Pasture Bull"]
    end
    COW -.-x|"different types\ncannot interact"| BULL
```

### Why it can't be fixed in the mod

There are two theoretical approaches, neither of which is practical:

1. **Merge HB's BULL into the COW type** - This would require changing how the map assigns animals to husbandry buildings, pastures, and slot systems. That's a map-level change, not something a script mod can do.

2. **Cross-type breeding** - Letting animals of different types breed with each other would require a fundamentally new system in the game engine. FS25 simply doesn't support it.

### "Can't you just use the pasture bull models?"

This is a natural question. The base game doesn't include separate bull 3D models - RLRM's breeding bulls (Holstein Bull, Angus Bull, etc.) reuse the female cow models, so visually they look the same as cows. Meanwhile, HB's pasture bulls have their own distinct bull visuals, which is exactly what you'd want on your breeding bulls.

Unfortunately, each animal type loads its own set of 3D models from the map's configuration - the COW type has one model pool, the BULL type has a completely separate one. To use HB's bull models on COW-type animals, you'd have to rebuild the map's entire animal model loading infrastructure from a script mod and apply it on top. This is extremely brittle: any map update can shift model indices, causing wrong or missing visuals. It's not a reliable approach for a mod that needs to work across map versions.

### What you still get

The pasture bull still gets the full RLRM individual tracking treatment - it has a unique name, genetics, and identity. It just can't participate in the cattle breeding cycle.

If you want bulls that breed with your cows, use the cattle bulls available in the cow husbandry (Holstein Bull, Angus Bull, etc.) - those are COW-type animals and work normally with the breeding system.

For the full picture of what Hof Bergmann support includes, see [Hof Bergmann Map Support](map-hof-bergmann.md).

## Why doesn't the Hof Bergmann bull stable produce sperm under RLRM?

Hof Bergmann models bull sperm (BULLSPERM) as a milk output on the dedicated BULL animal type. In vanilla FS25 this works because the husbandry building generates milk from cluster-level production, regardless of subtype gender. RLRM replaces that pipeline with per-animal output that only produces milk for lactating female cows that have given birth within the last 10 months. The BULL animal type is a separate species from COW (see the previous question), so its animals never qualify and the bull stable's BULLSPERM trigger stays empty.

There is no mod-side fix that wouldn't have side effects on every other animal type, so this is a documented incompatibility rather than a patched one. With RLRM active the HB pasture bulls and their stable are essentially decorative: the animals still get individual tracking, genetics, and visuals, but the bull stable doesn't yield sperm for artificial insemination workflows that depend on it.

See [Hof Bergmann Map Support](map-hof-bergmann.md#pasture-bulls-are-not-cattle) for the full set of HB-under-RLRM caveats.
