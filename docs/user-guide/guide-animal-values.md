# Animal Values Guide

Every animal in Realistic Livestock RM is valued in up to three ways: as meat, as breeding stock and as production stock. It always sells for the highest of them. This guide explains what each value is, what moves it, and when it pays to sell.

> **Note:** This documentation was generated with AI assistance and may contain inaccuracies. If you spot an error, please [open an issue](https://github.com/rittermod/FS25_RealisticLivestockRM/issues).

---

## The Three Values

| Value | In-Game Label | What It Is |
|-------|---------------|------------|
| **Meat value** | Meat | What the animal is worth for slaughter |
| **Breeding value** | Breeding stock | What another farmer would pay to breed from it |
| **Production value** | Production stock | What its milk, wool, eggs or fleece are worth. For a horse, what it is worth as a riding horse |

You find them under **Value as** in the animal details. A value of 0 means the animal is worth nothing in that way: a castrated male has no breeding value, for example, and a pig has no production value.

You never choose how an animal is sold. The Sell tab, the livestock trailer and the herdsman all use the highest value. The values are not added together.

---

## Meat Value

The meat value follows the animal's weight, so it grows as the animal grows.

- **Young animals** are worth more per kg than finished ones.
- **Overweight animals** gain less for each extra kg.
- **Older animals** of the species in the table below are worth less per kg.
- **Quality genetics** raise the meat value.
- **Poor health** lowers it.
- **Pregnancy** lowers it slightly.

| Animal | When the Price per kg Falls |
|--------|-----------------------------|
| **Cattle** | Cows at their first calving, dairy breeds the most. Bulls at 24 months. Steers and heifers that have not calved lose only a little, at 30 and 36 months |
| **Pigs** | From 7 to 10 months, boars the most |
| **Sheep** | From 12 to 24 months, rams the most |
| **Goats** | From 4 to 12 months |
| **Chickens** | From 6 to 18 months |

A lower price per kg does not always mean a lower price, because the animal may still be growing.

---

## Breeding Value

An animal has a breeding value from birth until it is past breeding age. Castrated males and infertile animals have none, and neither do horses. Good genetics and good health raise it.

An alpaca's breeding value follows its age, quality genetics, health, weight and happiness. The rules below are for the other species.

### Females

A cow, sow, ewe or goat is worth the most as breeding stock when she is pregnant or has recently given birth. An open female (not pregnant) loses breeding value as she gets older:

| Animal | Open Females Lose Value From | Lose More From | Worth 0 From |
|--------|------------------------------|----------------|--------------|
| **Cattle** | 15 months | 30 months | 8 years |
| **Pigs** | 10 months | 18 months | 3 years |
| **Sheep & goats** | 18 months | 30 months | 7 years |

A new pregnancy brings the value back while she is still young enough to breed. Hens are different: their breeding value does not depend on pregnancy, and it lasts until they stop laying at 6 years.

### Males

A bull, boar, ram or goat buck has a breeding value only if his genetics are better than average. The better they are, the more he is worth. An average male has a breeding value of 0, so he sells for his meat, or for his wool if he is a ram. A young male in his prime is worth more than an old one.

Roosters have a breeding value even with average genetics.

---

## Production Value

| Animal | What Counts |
|--------|-------------|
| **Cows & goats** | The milk left in the current lactation, so the value falls as the lactation runs out and is 0 when she is dry |
| **Sheep** | The next year's wool, for ewes and rams alike |
| **Hens** | The next year's eggs |
| **Alpacas** | The next year's fleece. A happy alpaca grows more |
| **Horses** | Age, quality genetics, health, weight, riding, fitness and cleanliness. See the [Horses Factsheet](factsheet-horses.md) |

Better productivity genetics and better health raise the value of milk, wool, eggs and fleece.

---

## When to Sell

- **Fattening for meat:** sell pigs, lambs and goat kids before their price per kg has fallen far. Steers keep a good price for longer.
- **Selling breeding females:** sell them pregnant, not open.
- **Selling a dairy cow or goat:** her production value is highest early in the lactation.
- **Selling breeding males:** sell the best ones young and intact. Castrating a male with better than average genetics removes his breeding value for good.
- **Old animals:** values fall in old age, so sell an animal you no longer need before then.

---

## Where the Values Are Used

- **Buying:** the dealer asks the animal's highest value plus a markup. For a male that is not castrated, the dealer charges for what he would sell for castrated, if that is more. The [**Dealer Animal Quality**](reference-settings.md#dealer-ai) setting decides the markup.
- **Transport:** a transport fee per animal is added when you buy and taken off when you sell. There is no fee when you trade with a livestock trailer at the dealer.
- **Sick animals:** a sick animal is worth less in all three ways, and you cannot sell it until it recovers.
- **Culls and accidents:** both pay a third of the meat value, even for a valuable breeding animal. Chickens pay nothing.
- **Other species:** the geese, rabbits and other extra species on some supported maps have a meat value only.
- **Animal packs:** a pack can change the values of its animals and the ages in this guide.

For typical prices by breed and age, see the factsheets for [cattle](factsheet-cattle.md), [pigs](factsheet-pigs.md), [sheep and goats](factsheet-sheep.md), [horses](factsheet-horses.md), [chickens](factsheet-chickens.md) and [alpacas](factsheet-alpacas.md).
