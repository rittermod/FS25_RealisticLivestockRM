# Geistal Map Support

Realistic Livestock RM includes built-in support for the Geistal map. When you load a savegame on Geistal, the mod automatically detects the installed map version and loads the matching configuration. No manual setup required.

> **Note:** This documentation was generated with AI assistance and may contain inaccuracies. If you spot an error, please [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues).

---

## How It Works

The mod checks for Geistal at game start and reads the map's version number. If the version matches a supported configuration, everything loads automatically. If the map has been updated to a version the mod hasn't been checked with yet, you'll see a warning dialog with a link to report any problems.

You don't need to do anything - the detection and configuration loading is fully automatic.

## Supported Versions

| Map Version | Config | Status |
|-------------|--------|--------|
| 1.5 up to (not including) 1.6 | v1.5 | Checked with 1.5.1.0 |

If your version isn't listed and you see a warning dialog, please [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues) so support can be added.

---

## Ducks and drakes

Geistal keeps its ducks in the chicken barns. The mod adds a **drake**, the male duck, so ducks can breed with drakes instead of with roosters.

- **Buy a drake** at the animal dealer, as a duckling or as an adult, and put it in the barn with your ducks.
- Drakes can breed with ducks from 6 months until 3 years.
- A litter is usually 5 young and at most 12.
- Ducks have a minimum weight of 0.055 kg, a target weight of 3.4 kg and a maximum of 5.5 kg; drakes 0.058 kg, 4 kg and 6 kg. Both are fully grown at about 9 months.
- Drakes lay no eggs.
- Avian flu can infect ducks and drakes, as it does chickens.
- Ducks can conceive from 7 months until 5 years.
- A female never conceives by her own father, so add another drake or buck if you breed from daughters. After a birth she needs 3 months before she can conceive again.

## Rabbits

- Does have a minimum weight of 0.055 kg, a target weight of 4.75 kg and a maximum of 7.15 kg. Bucks have a minimum of 0.055 kg, a target of 4.5 kg and a maximum of 6.75 kg. Both are fully grown at about 7 months; New Zealand White does are the heavier sex.
- Fully grown ages are for an intact animal of average metabolism. Metabolism also moves each animal's own adult weight and how fast it gets there, and castrated animals grow faster than intact males.
- Does can conceive from 5 months until about 5 years, when a buck of at least 4 months shares the pen.
- Bucks can sire litters from 4 months.
- A pregnancy usually lasts one month.
- A litter is usually 4 young and at most 8.
- Feed is scaled to rabbits.
- Prices and models are the map's, except that a buck under 6 months looks like a young rabbit instead of a grown buck. Young bucks can be bought from the dealer.

## Country

Animals born on your farm get German ear tags, as do most dealer animals, unless you chose another map country.

## If your save is older than the bridge

- **Ducks need a drake.** They no longer breed naturally with roosters, so buy a drake for each flock.
- Chickens already born to or conceived by ducks stay chickens.
- Existing ducks and drakes keep their old weight, up to their breed's new maximum, so their prices can be far off for some months until they reach the new breed weights.
- Rabbit does of 60 months and older no longer conceive.
- Rabbit values change with the new weights and breeding ages, so prices can be off for some months until they catch up.
- Rabbits sell for their meat value.
- Saved filters and herdsman rules with a Weight condition may need new values.
- Pregnancies already under way keep their litter and due date.
- Existing animals keep their country. New births are German unless you chose another map country.

Animals already at the dealer stay for up to about 2 days. To get drakes and young bucks sooner, use Reset Animal Dealer in the settings (admins only in multiplayer).

## Known limits

- AI straws ignore breeding groups, so a rooster straw works on a duck and a drake straw on a hen.
- 'Impregnatable animals in pen' can count females the male can't breed with, or show a count for a male that is too old.
- The corrected rabbit descriptions are English in every language.
- Geistal has its own chicken and duck models, so a pack that adds chicken breeds, such as the Chicken Breeds Pack, does not work here. See [Animal Packs](guide-animal-packs.md#not-all-packs-are-safe-to-combine).
