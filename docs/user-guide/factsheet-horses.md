# Horses Factsheet

Horses are the longest-lived and most valuable animals in Realistic Livestock RM. They produce no milk, wool, or eggs - their value comes from sell price, which is uniquely influenced by riding, fitness, and cleanliness. All 8 colour variants have identical stats, so colour is purely cosmetic.

> **Note:** This documentation was generated with AI assistance and may contain inaccuracies. If you spot an error, please [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues).

---

## Breeds at a Glance

All horse breeds share identical stats. The only difference is appearance:

| Colour Variants |
|----------------|
| Bay, Black, Chestnut, Dun, Gray, Palomino, Pinto, Seal Brown |

| Stat | Mare | Stallion |
|------|------|----------|
| **Target Weight** | 500 kg | 530 kg |
| **Typical Sell Price (peak)** | $6,500 | $7,500 |

*Stallions are heavier and sell for more than mares. Sell price varies enormously based on genetics, health, riding, fitness, and cleanliness - a well-maintained horse in its prime is worth about twice as much as a neglected one.*

---

## Output

Horses produce **manure only** - no milk, wool, or eggs.

| Age | Manure (both genders) |
|-----|----------------------|
| Newborn | 20 |
| 18+ mo | 200 |

*Food, water, straw and production figures are per in-game month, whatever your month length. The animal's info box shows them per day, so with 3 days per month it shows a third of these figures.*

---

## Sell Prices

Horse prices rise until 5 years, hold until 10 years and then fall as the horse ages. An old horse of average quality sells for its meat value, while a well-bred one can still sell for more.

### Typical Sell Prices ($)

| Age | Mare | Stallion |
|-----|------|----------|
| Newborn | 400 | 450 |
| 24 mo | 3,800 | 4,400 |
| 36 mo | 4,800 | 5,500 |
| 5-10 yr | **6,500** | **7,500** |
| 15 yr | 3,800 | 4,400 |
| 20+ yr | 1,750 | 1,850 |

*Each price is for an average horse: every gene average, full health, the normal weight for its age, clean, ridden that day and fully fit. The newborn price is for a foal that has not been ridden. A horse that is not ridden sells for considerably less until old age. Actual prices vary widely - well-bred healthy horses sell for significantly more, poor-quality horses can sell for far less, and a sick horse cannot be sold at the dealer until it recovers.*

### What Makes Horse Prices Special

Horse sell prices use a unique system heavily influenced by genetics and the animal's condition:

| Factor | Importance | What It Means |
|--------|------------|---------------|
| **Quality genetics** | Most important | Better genetics -> much higher value - this is the biggest factor |
| **Health** | Very important | Keep horses healthy |
| **Riding** | Very important | Only today's ride counts: riding resets at day change, so ride a horse on the day you sell it |
| **Fitness** | Important | Regular riding builds fitness, and fitness carries over from day to day |
| **Dirt** | Penalty | Dirty horses lose value |
| Weight | Multiplier | The whole price follows weight against the normal weight for the horse's age, so a young horse is not worth extra just for being young |
| Diseases | Blocks sale | A sick horse cannot be sold at the dealer until it recovers |

A well-maintained horse (healthy, ridden, fit, clean) with good genetics can sell for significantly more than typical price. A neglected horse can sell for little more than its meat value.

A horse sells for the higher of its production value, which these factors set, and its meat value. Both show in its details pane. A horse that dies in an accident pays only a third of its meat value.

### Buy Prices

The dealer's price is the horse's own sale value plus a markup that depends on the [**Dealer Animal Quality**](reference-settings.md#dealer-ai) setting, plus a transport fee per horse. So it follows the same things as the sale value: age, genetics, health, weight, riding, fitness and cleanliness. Buying into a trailer at the dealer has no transport fee. You pay the transport fee when you sell too, unless you bring the horse to the dealer in a trailer.

---

## Food & Water

All breeds and both genders consume the same amount.

### Food Consumption Range (L/month)

| Age | Range |
|-----|-------|
| Newborn | 13-88 |
| 18+ mo (adult) | **100-700** |

*Genetics cause large variation between individual animals. Most horses eat near the middle of these ranges. Food and water rise through a pregnancy: noticeably higher by the end with one foal, considerably with twins. The Food Scale setting also adjusts consumption.*

### Water & Straw (L/month)

| Age | Water | Straw |
|-----|-------|-------|
| Newborn | 10 | 5 |
| 18+ mo (adult) | 50 | 80 |

---

## Weights

| Stat | Mare | Stallion |
|------|------|----------|
| **Birth** | 49 kg | 50 kg |
| **Target** | 500 kg | 530 kg |
| **Maximum** | 900 kg | 1,000 kg |
| **Fully grown** | 54 months | 66 months |

*On a full diet a mare reaches her target weight at about 54 months and a stallion at about 66. Too little or too poor a feed slows growth, and an animal stops growing while its food is at or below the level where its health starts to fall. Below that level it also loses weight, more the further its food falls short.*

---

## Reproduction

| Parameter | Value |
|-----------|-------|
| Mare breeding age | 22+ months |
| Stallion breeding age | 24+ months |
| Stallion max breeding age | 300 months (25 years) |
| Mare fertility ends | 264 months (22 years) |
| Gestation | 11 months (longest of all species) |
| Min health to breed | 75% |

*See the [Breeding Reference](reference-breeding.md) for a side-by-side table of breeding ages, gestation, and litter sizes across all species.*

### Offspring per Birth

Horses almost always produce a single foal. Twins are uncommon and triplets are rare:

| Outcome | Likelihood |
|---------|------------|
| 1 foal | Most likely |
| Twins | Uncommon |
| Triplets | Rare |

*Litter size is mostly chance and does not depend on age. Well below average fertility rules out the largest litters; above average adds nothing.*

### Fertility by Age

A mare stays fertile across her whole breeding life. Age does not change her chance of conceiving - fertility genetics do. That chance holds until her end age of 264 months (22 years), then stops outright. Only animals with poor fertility genetics slow down in their last stretch.

*With 11 months of gestation plus recovery between pregnancies, a mare can produce roughly one foal every 14 months during her prime.*

---

## Lifespan & Death

| Event | Age |
|-------|-----|
| Mare stops breeding | 264 months (22 years) |
| Stallion stops breeding | 300 months (25 years) |
| Old age deaths begin | 300 months (25 years) |
| Maximum lifespan (rarely reached) | ~360 months (30 years) |

*Most animals die of old age well before the maximum lifespan; only the best health genetics get close. Horses live the longest of all animals. A well-cared-for horse can provide 20+ years of service. Death can be toggled off in settings.*

---

## Diseases

| Disease | Spread | Fatal? | Treatment | Impact |
|---------|--------|--------|-----------|--------|
| **Colic** | None | Moderate | 1 month, $500 (works about half the time) | Major price loss, considerably less manure, slower growth in a horse that is still growing |

*The Fatal column holds while **Animal Death** is on. A sick animal cannot be sold at the dealer; the price loss shown is its value while sick. Culling pays a third of the animal's meat value, which the disease also lowers.*

> **Colic:** a horse gets it on its own rather than from other horses, and it shows at once. On a valuable horse, treat straight away - a treated horse dies less often, and a course that fails can be started again; on a low-value horse a course can cost more than it saves. See the [Disease Guide](guide-diseases.md).

---

## Tips

1. **Ride and exercise your horses.** Quality genetics are the biggest factor in sell price, but they are fixed at birth. Condition is what you control day to day - health, riding, fitness, and cleanliness - and a well-maintained horse is worth far more than a neglected one. Ride a horse on the day you sell it: only today's ride counts.

2. **Keep them clean.** Dirty horses lose noticeable value. Clean horses regularly.

3. **Long-term investment.** With 11-month gestation and single foals, horse breeding is slow. A horse is worth the most from 5 to 10 years, so sell before it grows old.

4. **Colour is cosmetic.** Don't pay extra for a specific colour - all 8 variants have identical stats. Pick whichever you like.

5. **Stallions sell for more.** Stallions sell for more than mares at every age and can breed until 25 years, while mares stop at 22. Geldings sell for the same as stallions once fully grown, which an average horse is at 66 months.
