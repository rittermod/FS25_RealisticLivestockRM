# Cattle Factsheet

Cattle are the most diverse livestock in Realistic Livestock RM, with 8 breeds ranging from high-output dairy cows to premium beef cattle. Each breed has distinct milk output, sell value, and feed requirements.

> **Note:** This documentation was generated with AI assistance and may contain inaccuracies. If you spot an error, please [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues).

---

## Breeds at a Glance

| Breed | Type | Target Weight | Milk Range (peak, lactating) | Sell Value |
|-------|------|--------------|------------------------------|------------|
| **Holstein** | Dairy | 700 / 1,100 kg | 65 - 750 L/month | Moderate |
| **Hereford** | Dual | 675 / 975 kg | 55 - 600 L/month | High |
| **Swiss Brown** (Brown-Swiss in game) | Dual | 690 / 1,075 kg | 50 - 580 L/month | Moderate |
| **Angus** | Beef | 625 / 925 kg | 30 - 365 L/month | High |
| **Highland** (Highland Cattle in game) *(DLC)* | Beef | 475 / 750 kg | 30 - 365 L/month | Moderate |
| **Brahman** *(DLC)* | Beef | 550 / 850 kg | 30 - 365 L/month | Moderate |
| **Limousin** | Beef | 725 / 1,100 kg | 30 - 320 L/month | Highest |
| **Water Buffalo** | Special | 625 / 800 kg | 5 - 70 L/month | Low |

*Target weights shown as cow / bull. Milk range shows the full span from poor to excellent genetics. All cows produce milk when lactating - beef breeds just produce less. Highland cattle require the Highlands Fishing Expansion, and Brahman cattle require the Beans & Alpacas Expansion.*

*Food, water, straw and production figures are per in-game month, whatever your month length. The animal's info box shows them per day, so with 3 days per month it shows a third of these figures.*

> **Breed-locking:** Water Buffalo bulls can only breed with Water Buffalo cows. All other bull breeds can breed with any non-Water-Buffalo cow.

> **Hereford on Witcombe:** When playing on the [Witcombe](map-witcombe.md) map, Hereford uses a heritage profile with lower water and straw needs. It sells for the same as the standard RLRM Hereford on this page.

> **With the Cow Breeds Pack:** ConGan98's [Cow Breeds Pack](guide-animal-packs.md#available-packs) sets its own prices for the built-in breeds, except Brahman and Water Buffalo. The prices on this page do not hold with it.

> **Hereford and Brahman on Le Mechet:** When playing on the [Le Mechet](map-le-mechet.md) map, Hereford and Brahman *(DLC)* are hidden from the Animal Dealer (the map ships no Hereford or Brahman 3D model). Le Mechet adds four French breeds in the dealer instead - Charolais, Montbeliarde, Simmental, and Vosgienne - see the map page for their breed character.

---

## Milk Production by Breed

Cows produce milk **only while lactating** (10 months after giving birth). Non-lactating cows produce zero milk.

### Milk Output Range (L/month, lactating cow)

| Breed | Under 36 mo | 36 mo (peak) | 120 mo |
|-------|-------------|--------------|-------|
| **Holstein** | 40 - 445 | **65 - 750** | 35 - 410 |
| **Hereford** | 40 - 435 | **55 - 600** | 25 - 285 |
| **Swiss Brown** | 35 - 410 | **50 - 580** | 20 - 250 |
| **Angus** | 20 - 230 | **30 - 365** | 15 - 160 |
| **Highland** | 20 - 230 | **30 - 365** | 15 - 160 |
| **Brahman** | 20 - 230 | **30 - 365** | 15 - 160 |
| **Limousin** | 20 - 205 | **30 - 320** | 10 - 115 |
| **Water Buffalo** | 5 - 70 | 5 - 70 | 5 - 70 |

*Genetics and lactation phase cause large variation between individual animals. Most cows produce somewhere in the middle of these ranges. A CVM carrier cow produces considerably more than a non-carrier with the same genetics while the **Diseases** setting is on.*

*Water Buffalo produce **buffalo milk** (a separate product from regular milk) with very low output that stays flat regardless of age.*

```mermaid
%%{init: {"themeVariables": {"xyChart": {"plotColorPalette": "#2e7d32"}}}}%%
xychart-beta
    title "Swiss Brown Milk Output (average genetics, lactating)"
    x-axis "Age (months)" [24, 36, 48, 60, 72, 84, 96, 108, 120]
    y-axis "Litres / month" 0 --> 300
    line [180, 255, 255, 255, 255, 219, 183, 146, 110]
```

*Chart shows Swiss Brown as a representative mid-range breed with average genetics. Holstein produces more, beef breeds produce less - see the table above for per-breed ranges. The line is the **age** curve (the cow's lifetime production envelope while lactating); the **lactation-phase** curve within each 10-month nursing window is shown separately in the [Breeding Guide](guide-breeding.md#lactation-phase-curve), and the breed table's "50 - 580" range combines both factors with the genetics multiplier.*

---

## Sell Prices by Breed

An animal sells for the higher of its meat value and its breeding or production value. A breeding value is what the animal is worth as breeding stock; a production value is what its milk, wool, eggs or fleece are worth. Both show in the animal's details pane. A cow that is pregnant or has calved in the last 4 months usually sells for her breeding value. From about 30 months an open cow sells for her meat value, as does a bull of average genetics at every age. The meat value grows with weight, so bulls are worth more than open cows from 24 months. Limousin bulls are worth the most. A cow's milk does not set her price, because her meat or breeding value is higher. See the [Animal Values Guide](guide-animal-values.md).

### Typical Sell Prices ($)

| Breed | | Newborn | 24 mo | 36 mo | 60 mo |
|-------|---|---------|-------|-------|-------|
| **Swiss Brown** | Cow (open) | 320 | 2,090 | 2,010 | 2,040 |
| | Bull (intact) | 240 | 2,190 | 2,530 | 3,060 |
| **Holstein** | Cow (open) | 320 | 2,060 | 2,050 | 2,060 |
| | Bull (intact) | 230 | 2,150 | 2,560 | 3,020 |
| **Angus** | Cow (open) | 290 | 2,250 | 2,320 | 2,380 |
| | Bull (intact) | 270 | 2,580 | 3,060 | 3,530 |
| **Limousin** | Cow (open) | 330 | 2,430 | 2,480 | 2,450 |
| | Bull (intact) | 310 | 3,070 | 3,480 | 4,100 |
| **Hereford** | Cow (open) | 320 | 2,560 | 2,570 | 2,620 |
| | Bull (intact) | 270 | 2,660 | 3,020 | 3,550 |
| **Highland** | Cow (open) | 260 | 1,860 | 2,060 | 2,170 |
| | Bull (intact) | 230 | 1,990 | 2,730 | 3,260 |
| **Brahman** | Cow (open) | 260 | 1,840 | 2,160 | 2,200 |
| | Bull (intact) | 250 | 2,030 | 2,480 | 3,400 |
| **Water Buffalo** | Cow (open) | 200 | 1,290 | 1,280 | 1,220 |
| | Bull (intact) | 180 | 1,420 | 1,710 | 2,030 |

*Each price is for an average animal: every gene average, full health, the normal weight for its age, no disease. A female is open (not pregnant, not in milk, never given birth) and a male is intact. Actual prices vary widely - well-bred healthy animals sell for significantly more, poor-quality animals can sell for far less, and a sick animal cannot be sold at the dealer until it recovers.*

### What Affects Sell Price

| Factor | Effect |
|--------|--------|
| Weight | The meat value follows weight, so a heavier animal sells for more. Weight does not change a cow's breeding value |
| Quality genetics | Better genetics -> noticeably higher meat value, and a higher breeding value |
| Productivity genetics | Better milk production -> higher breeding value for a cow. It is the biggest genetic factor in her breeding value, above all for the dairy breeds |
| Health | Healthy animals sell for significantly more |
| Pregnancy and calving | A cow that is pregnant or has calved in the last 4 months usually sells for noticeably more than an open cow |
| Males | An intact male with better than average genetics has a breeding value; any other male sells on his meat value |
| Castration | A castrated male has no breeding value |
| Diseases | A sick animal cannot be sold at the dealer until it recovers |

### Buy Prices

The dealer's price is the animal's own sale value plus a markup that depends on the [**Dealer Animal Quality**](reference-settings.md#dealer-ai) setting, plus a transport fee per animal. So it follows the same things as the sale value: age, genetics, health, weight and pregnancy. For a male that is not castrated, the dealer charges for what he would sell for castrated, if that is more. Buying into a trailer at the dealer has no transport fee.

The transport fee follows the breed's usual value at each age. You pay it when you sell too, unless you bring the animals to the dealer in a trailer.

---

## Food & Water Consumption by Breed

Genetics significantly affect how much each animal eats - some are naturally much more efficient than others. Lactating cows eat noticeably more, and the Food Scale setting also adjusts consumption. Food and water rise through a pregnancy: noticeably higher by the end with one calf, considerably with twins.

### Food Consumption Range (L/month)

| Breed | | Newborn | 18+ mo (adult) |
|-------|---|---------|-----------------|
| **Swiss Brown** | Cow | 25 - 175 | 85 - 600 |
| | Bull | 25 - 175 | 90 - 620 |
| **Holstein** | Cow | 23 - 158 | 83 - 578 |
| | Bull | 23 - 158 | 85 - 595 |
| **Angus** | Cow | 20 - 140 | 110 - 770 |
| | Bull | 20 - 140 | 115 - 790 |
| **Limousin** | Cow | 20 - 150 | 120 - 840 |
| | Bull | 20 - 150 | 125 - 860 |
| **Hereford** | Cow | 16 - 114 | 95 - 665 |
| | Bull | 18 - 123 | 105 - 735 |
| **Highland** | Cow | 15 - 110 | 80 - 565 |
| | Bull | 15 - 110 | 80 - 550 |
| **Brahman** | Cow | 15 - 115 | 80 - 560 |
| | Bull | 15 - 115 | 80 - 550 |
| **Water Buffalo** | Cow | 10 - 70 | 90 - 615 |
| | Bull | 10 - 80 | 95 - 655 |

*Limousin is the most expensive breed to feed. Highland and Brahman eat the least as adults. Ranges show the span from the most efficient to the hungriest animals. Most animals eat near the middle of these ranges.*

### Water Consumption (L/month, newborn -> adult)

| Breed | Cow | Bull |
|-------|-----|------|
| **Swiss Brown** | 55 -> 130 | 55 -> 130 |
| **Holstein** | 45 -> 120 | 45 -> 120 |
| **Angus** | 65 -> 180 | 65 -> 180 |
| **Limousin** | 70 -> 200 | 70 -> 200 |
| **Hereford** | 60 -> 150 | 65 -> 160 |
| **Highland** | 20 -> 140 | 20 -> 140 |
| **Brahman** | 20 -> 140 | 20 -> 140 |
| **Water Buffalo** | 20 -> 140 | 20 -> 140 |

*Lactating cows drink considerably more water than usual, and water rises through a pregnancy just as food does.*

### Straw Consumption (L/month, newborn -> adult)

| Breed | Cow | Bull |
|-------|-----|------|
| **Swiss Brown** | 10 -> 95 | 10 -> 95 |
| **Holstein** | 10 -> 95 | 10 -> 95 |
| **Angus** | 15 -> 130 | 15 -> 130 |
| **Limousin** | 15 -> 130 | 15 -> 130 |
| **Hereford** | 15 -> 130 | 15 -> 130 |
| **Highland** | 15 -> 130 | 15 -> 130 |
| **Brahman** | 15 -> 130 | 15 -> 130 |
| **Water Buffalo** | 10 -> 95 | 10 -> 95 |

*Straw is not affected by genetics or lactation. Beef breeds use more straw than dairy breeds.*

---

## Weights by Breed

| Breed | | Birth | Target | Maximum | Fully grown |
|-------|---|-------|--------|---------|-------------|
| **Swiss Brown** | Cow | 39.5 kg | 690 kg | 1,200 kg | 55 months |
| | Bull | 45 kg | 1,075 kg | 1,615 kg | 54 months |
| **Holstein** | Cow | 40 kg | 700 kg | 1,200 kg | 49 months |
| | Bull | 43.5 kg | 1,100 kg | 1,650 kg | 66 months |
| **Angus** | Cow | 35 kg | 625 kg | 1,200 kg | 60 months |
| | Bull | 37.5 kg | 925 kg | 1,400 kg | 48 months |
| **Limousin** | Cow | 40.75 kg | 725 kg | 1,200 kg | 54 months |
| | Bull | 43.5 kg | 1,100 kg | 1,650 kg | 54 months |
| **Hereford** | Cow | 38 kg | 675 kg | 1,200 kg | 55 months |
| | Bull | 39 kg | 975 kg | 1,465 kg | 54 months |
| **Highland** | Cow | 25 kg | 475 kg | 715 kg | 60 months |
| | Bull | 27 kg | 750 kg | 1,125 kg | 60 months |
| **Brahman** | Cow | 31 kg | 550 kg | 825 kg | 54 months |
| | Bull | 33 kg | 850 kg | 1,600 kg | 60 months |
| **Water Buffalo** | Cow | 33 kg | 625 kg | 1,200 kg | 66 months |
| | Bull | 37 kg | 800 kg | 1,400 kg | 66 months |

*Higher metabolism animals reach target weight faster but eat more. Metabolism also moves each animal's own target weight: high-metabolism animals settle noticeably above the figure shown, low-metabolism animals noticeably below it. Castrated animals grow faster than intact males. Too little or too poor a feed slows growth, and an animal stops growing while its food is at or below the level where its health starts to fall. Below that level it also loses weight, more the further its food falls short.*

---

## Reproduction

All cattle breeds share these reproduction rules, except where a row notes otherwise:

| Parameter | Value |
|-----------|-------|
| Cow breeding age | 12+ months |
| Bull breeding age | 12+ months |
| Bull retires at | 132 months (11 years) |
| Cow fertility ends | 132 months (11 years) |
| Gestation | 9 months (Water Buffalo: 10 months) |
| Lactation duration | 10 months after birth |

*See the [Breeding Reference](reference-breeding.md) for a side-by-side table of breeding ages, gestation, and litter sizes across all species.*

### Offspring per Birth

Cattle almost always produce a single calf. Litter size is mostly chance. Well below average fertility rules out the largest litters; above average adds nothing.

| Outcome | Likelihood |
|---------|------------|
| 1 calf | Most likely |
| Twins | Uncommon |
| Triplets | Rare |

*Age does not change a cow's chance of conceiving - fertility genetics do. That chance holds until her end age of 132 months, then stops outright. Litter size does not depend on age either. A cow must be at 75% health or above to conceive.*

### Breeding Restrictions

- Water Buffalo bulls can **only** breed Water Buffalo cows
- All other bull breeds can cross-breed with any cow breed except Water Buffalo
- A bull will not breed with a cow that's already pregnant
- A bull will not breed with his own daughters

---

## Lifespan & Death

| Event | Age |
|-------|-----|
| Fertility ends | 132 months (11 years) |
| Old age deaths begin | 180 months (15 years) |
| Maximum lifespan (rarely reached) | ~240 months (20 years) |

*Most animals die of old age well before this; only the best health genetics get close. Death can be toggled off in settings. Accidents can happen at any age (affected by weather). Animals in poor health can also die at any age, the very young most easily.*

---

## Diseases

| Disease | Spread | Fatal? | Treatment | Impact on Cows |
|---------|--------|--------|-----------|----------------|
| **Mastitis** | Slowly | Rarely | 1 month, $200 | Stops all milk production |
| **CVM** | Genetic only | Affected animals almost always, within a few months | None | Carrier cows produce considerably more milk while **Diseases** is on |
| **Foot and Mouth** | Rapidly | Low to moderate | 1 month, $250 | Severe milk reduction, major price loss |
| **BRD** | Moderately | Moderate - worst in calves | 1 month, $300 | Noticeably less milk, moderate price loss |
| **Footrot** | Slowly | Never | 1 month, $100 (cures about 9 times in 10) | Noticeably less milk for at least 6 months untreated, major price loss |

*Mastitis only affects lactating cows. The Fatal column holds while **Animal Death** is on. A sick animal cannot be sold at the dealer; the price loss shown is its value while sick. Culling pays a third of the animal's meat value, which the disease also lowers. See the [Disease Guide](guide-diseases.md) for detailed prevention and treatment.*

Cattle can be vaccinated against BRD and footrot, and cows against mastitis - see [Vaccination](guide-diseases.md#vaccination).

---

## Tips

1. **Dairy farming:** Holstein cows produce the most milk by far. Keep them breeding regularly - non-lactating cows produce zero milk.

2. **Beef farming:** Limousin bulls sell for the most, followed by Hereford and Angus. Among open cows, Hereford comes first. An open cow or a bull of any breed holds its price until 10 years and then drops, so sell before that. Highland and Brahman cattle *(DLC)* sell for less than the other beef breeds, but eat the least as adults.

3. **CVM carriers:** CVM carrier cows give considerably more milk while the **Diseases** setting is on. Breed them with non-carriers: two carriers bred together give no more carrier calves than a carrier and a non-carrier, only about a quarter affected calves on top, which are sick and, with **Animal Death** on, die within a few months.

4. **Water Buffalo** are a niche choice with very low milk output. They require their own breed-specific bull. Not recommended for dairy income.
