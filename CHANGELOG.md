# Changelog

## 1.5.0.0:

### Heads up before you update
- Animals in an existing save sell above or below value until they reach their new weights, some only after many months; dealer animals keep theirs until replaced.
- Saved filters and herdsman rules with a Weight condition may need new values.
- Animal packs made before version 1.5 still load, but their breeds can sell for clearly more or less than the built-in breeds until the pack is updated.
- A singleplayer save that already uses a custom animals file keeps loading it for now, but the setting can no longer be turned off in the game.

### Breaking
- Removed the Use Custom Animals and Set Animals XML Path settings from the Settings tab.

### Added
- Added a growth curve option so animal packs and map bridges can set how heavy each breed is at every age.
- Added meat, breeding and production value data for animal packs.
- Added a supported way for animal pack mods to change an animal's meat, breeding and production values.
- Added a Sale price line to the animal details pane when another mod changes an animal's sale price without changing its values.
- Added meat, breeding and production values to the animal CSV export.

### Changed
- Changed every animal's birth weight, adult weight and growth to follow its real breed.
- Changed map breeds on Witcombe, Le Mechet, Hof Bergmann and Geistal to weigh and grow like their real breeds.
- Changed females to grow as fast as males, animals behind on weight to catch up, and newborn weights to follow the breed's birth weight.
- Changed growth to slow on too little or too poor a feed and stop when food is at or below the level where health starts to fall.
- Changed animals to lose weight when their feed is too little or too poor, more the further it falls short.
- Changed newborn lambs, piglets and chicks to be stillborn about as often as calves.
- Changed Highland and Brahman cattle to eat for their smaller size, so they cost less to feed.
- Changed animal prices to the higher of an animal's meat value and its breeding or production value, replacing the flat pregnancy, lactation and castration bonuses.
- Changed horse prices to follow real European leisure horse prices by age, so most horses sell for less and lose value from 10 years of age.
- Changed alpaca prices to follow real European prices by age, so males sell below females until old age and old alpacas sell for less.
- Changed dealer prices for uncastrated males, so buying one, castrating him and selling him right away no longer makes money.
- Changed transport fees for cattle, pigs, sheep, goat bucks, horses and roosters to follow the breed's value at each age, so most are lower.
- Changed disease culls and accident deaths to base their compensation on the animal's meat value.
- Changed animal monitors to be free, so no monthly monitor fee is charged.
- Changed the animal details pane to show condition beside production, the animal's meat, breeding and production values, and colors on values that need your attention.
- Changed the details pane and the Animals page in the ESC menu to show ? for values hidden without a monitor, with a note that explains it.
- Changed the details pane to show a sick animal's values with its disease discount and to say when your animal is too sick to sell.
- Changed the details pane to show in one Breeding row whether an animal can breed, why not, or its litter size and due date.
- Changed the Animals page in the ESC menu to show the animal details pane's facts, genetics and colors, with status icons on the animal list.
- Changed the weight shown in the details pane, the Animals page and the monitor info to compare with the normal weight for the animal's age.
- Changed the animal details pane to give long texts more room and to show them in mixed case, so fewer are cut short.
- Changed the colorblind warning and notice colors to yellow and dark orange, and genetics ratings to run from red through white to blue.
- Changed the pen's low-feed colors to follow colorblind mode.

### Removed
- Removed the breed description and the Pedigree section from the animal details pane.

### Fixed
- Fixed sheep, pigs and chickens from the dealer arriving far over their target weight.
- Fixed well-fed old animals losing weight.
- Fixed well-fed adult horses and alpacas slowly losing health.
- Fixed newborn animals growing toward an adult weight that ignored their parents' genetics until the save was reloaded.
- Fixed a full pen at birth selling its most valuable newborns as overcrowding instead of its cheapest ones.
- Fixed animal health becoming invalid when a pen runs out of food on a map whose animals never lose health from hunger.
- Fixed animals vanishing from a pasture after its fence was changed, and an error repeating every frame once one of them reached a new age stage.
- Fixed animal weight, health and prices staying outdated for multiplayer clients until something else changed in the pen.
- Fixed multiplayer clients being paid an outdated price when selling animals.
- Fixed a multiplayer sale paying again for animals that had already been sold or moved.
- Fixed the herdsman adding the transport fee to the price of animals it sells instead of taking it off.
- Fixed the Buy tab showing no Lactating row for dairy animals.
- Fixed egg output showing in litres per day in the look-at monitor info and on the Realistic Livestock monitor page.
- Fixed the breeding reason showing a health limit of 0 % instead of 75 %.

### Translations
- Updated the Russian translation (contributed by frezer89).

### Documentation
- Added a guide to the meat, breeding and production values, so you can see what moves each one and when to sell.
- Documented how to read the animal details, why an animal cannot breed, and what changes for older saves and animal packs.
- Documented the growth and value data for animal packs.
- Updated the player guide's prices, price advice and genetics colors for this version.
- Updated the Witcombe, Le Mechet, Hof Bergmann and Geistal map guides with each breed's real weights.

## 1.4.3.0:

### Added
- Added a Herdsman Vaccination task that gives matching cattle, sheep, pigs and alpacas the vaccines they are due (contributed by foketina).
- Added a Herdsman Cull task that culls matching sick animals each day, with the same compensation as the Diseases dialog.
- Added a Herdsman Treat task that starts treatment each day for matching animals with an untreated, treatable disease.
- Added saved-filter conditions for specific diseases, treatment and vaccination, so you can pick the animals to treat, cull or vaccinate.
- Added a warning on the Herdsman screen, the Filters screen and the filter chip when a saved filter is invalid.
- Added Geistal map support, with drakes, earlier rabbit breeding with larger litters, and realistic duck and rabbit weights.
- Added a supported interface other mods can use to create, list, value and move Realistic Livestock animals.

### Changed
- Changed new cattle pregnancies from 10 to 9 months, except Water Buffalo and Le Mechet's Charolais.
- Changed footrot so young calves, lambs and kids can also catch it on their own, not only from a sick pen mate.
- Changed ducks in existing Geistal saves to need a drake for natural breeding.
- Shortened the Can reproduce line in the animal look-at box to just the reason, so more of its label stays readable.

### Fixed
- Fixed pregnancies ending early or late depending on your days per month.
- Fixed pregnant dealer animals with an unusual pregnancy length always calving two months in.
- Fixed boars and rams past their breeding age keeping a pen conceiving when no younger male was there.
- Fixed castrated and infertile males showing how many females they could impregnate.
- Fixed goats the dealer sells as recent mothers giving no milk until they kid again.
- Fixed stillborn newborns throwing off a pen's birth and sale counts.
- Fixed newborns being sold as overcrowding in pens whose capacity another mod raised, such as 64-horse pens.
- Fixed goat and water buffalo births counting toward the sheep and cow breeding achievements.
- Fixed births in animal pens some maps leave without an owner logging an error.
- Fixed animals without food or water collapsing to a few kg, so they now lose weight steadily and stop at half their normal weight.
- Fixed overweight animals slimming down too fast on longer months, so fed adults settle at the same weight whatever the month length.
- Fixed herdsman moves to a butcher sending nothing when the butcher had fewer free places than the animals picked.
- Fixed a herdsman Move to a butcher picking animals the butcher refuses.
- Fixed the herdsman skipping some animals on farms with several animal types when two rules of the same task covered different pens.
- Fixed the herdsman editor's Enabled toggle reading the wrong way round in French and Spanish.
- Fixed saved filters matching too many animals, up to all of them, when one of their conditions could not be loaded.
- Fixed the Filters screen keeping the message that a condition has nothing to pick after you change the filter's animal type or edit its conditions.
- Fixed the Filters screen losing an edited condition when you create or duplicate a filter and then go back to the edited one.
- Fixed long filter conditions cutting off well before the end of their row.
- Fixed the Messages page table header showing faint icon fragments behind the column titles.
- Fixed the AI dialog's Productivity column and the Messages page's Animal column showing "N/A" instead of a dash when empty.
- Fixed the milk pallets output of cows showing "Missing" as its name in the animal info and monitor.
- Fixed the animal rename dialog cutting names longer than 20 characters the first time it opened in a session.
- Fixed a pen's animal visuals stopping with an error when the game had no room to show one more animal.
- Fixed taking a straw from a dewar with E doing nothing when some mods are installed or another farm's vehicle is nearby.
- Fixed ducks on Geistal breeding naturally with roosters and hatching chickens.
- Fixed quail on Hof Bergmann usually having a single chick per clutch.
- Fixed a future Hof Bergmann update loading the oldest map config instead of the newest.

### Translations
- Updated the Russian translation (contributed by frezer89).

### Documentation
- Documented the disease filter conditions in the user guide.
- Documented invalid saved filters in the user guide.
- Documented Geistal map support in the user guide.
- Documented which Hof Bergmann versions are supported, and that 1.5 is not.

## 1.4.2.0:

### Heads up before you update
- On Hof Bergmann with the Beans and Alpacas DLC, existing alpacas may change colour and stats, so back up your save first.

### Added
- Added alpacas, with RLRM ear tags and monitors, as an animal type for players who own the Beans and Alpacas DLC.
- Added fleece and happiness to alpacas, so fleece grows daily, shows the woolly coat, and happiness raises price and health.
- Added leading alpacas out of their shed on the leash and back, and shearing them by hand in the alpaca shed.
- Made the animal worker shear and lead alpacas, filling an alpaca shed's fleece pallet and raising their happiness.
- Added Brahman cows and bulls, with RLRM ear tags and monitors, as a breed for players who own the Beans and Alpacas DLC.
- Added ear tags, monitors and bull nose rings to adult Highland cattle.

### Changed
- Gave every alpaca a name, Hof Bergmann's and existing unnamed ones included.

### Fixed
- Fixed farm members without the Trade Animals permission being able to mark, monitor, rename or castrate animals.
- Fixed the Animals page of the in-game menu showing no animals on game version 1.25.
- Fixed animal descriptions showing a "Missing" message on the Animals page and in the RL menu on game version 1.25.
- Fixed renaming an animal from the Animals page on game version 1.25, which now uses the RL menu's name dialog.
- Fixed a horse ridden back into its stable on game version 1.25 staying frozen outside instead of rejoining the herd.
- Fixed horses in multiplayer on game version 1.25 being sent to other players in a format they could not read.
- Fixed hired animal workers doing no riding or grooming of horses on game version 1.25.
- Fixed the daily summary messages for sold, bought and overcrowding newborns showing wrong money totals in many languages.
- Fixed the animal dealer never stocking an animal type that a DLC or mod adds to an existing save.
- Fixed offspring of map and bridge animals whose breed has several colours always taking the first colour.
- Fixed newborns of an animal type added by a DLC or mod sometimes becoming a different breed or animal type.
- Fixed saved semen straws, dewars, inseminations and dealer farms changing animal type when animal types from a DLC or mod are added or removed later.
- Fixed a straw held in hand becoming unusable after loading a save.
- Fixed Hof Bergmann alpacas, which now die of old age, have a lower accident risk and can catch pulpy kidney, and new ones get fleece genetics.
- Fixed some animals of a map or mod animal type with its own cluster class being given random horse names.
- Fixed the group name and descriptions of an animal type a mod adds with its own texts showing a "Missing" message.
- Fixed the saved ear tag colours of an animal type a mod adds being reset on every load.
- Fixed castrating a male lowering his overall genetics rating.

### Translations
- Added Swedish as a new language (contributed by DSK-Modding).
- Updated the Russian translation (contributed by frezer89).
- Shortened the Russian vaccinated status so it fits the Diseases dialog.

### Documentation
- Added an alpaca factsheet to the user guide.
- Corrected the user guide against the game, including buy prices, output units, breeding, dealer genetics, settings, filters, the Herdsman and the map pages.
- Documented in the overview guide that marking, monitoring, renaming and castrating need the Trade Animals permission in multiplayer.
- Corrected the guides to say no Cow Breeds Pack version works on Le Mechet, as the pack dropped Le Mechet support.

## 1.4.1.0:

### Added
- Added vaccination: from the Diseases dialog, vaccinate cattle against BRD, pigs against PED, sheep and goats against pulpy kidney, and cows and female goats against mastitis.
- Added protection from the mother: piglets, lambs and goat kids born in your pens to an immune mother start life protected against PED or pulpy kidney.
- Added footrot for cattle, sheep and goats, with treatment and a vaccine.
- Added the Filter button and saved-filter cycling to the trailer Transfer tab, so you can filter, then load or unload only the animals you want.
- Added a coloured icon to each row of the Diseases dialog, so you can see at a glance what each disease needs.

### Changed
- Changed animals that run out of food to lose health more slowly.
- Changed immunity times to show in months, and stopped the info box beside an animal showing how long a past illness lasted.
- Changed the Diseases dialog to list the disease that most needs you first.
- Changed the Diseases dialog to ask before starting, resuming or stopping a treatment.
- Changed the CSV export to list only player farms' animals, with rounded numbers and more columns.
- Changed the Message Log icons and added colour-blind support.
- Changed which Message Log entries get an icon: red for problems you can still fix, orange for deaths and other setbacks, green for births and cures.

### Fixed
- Fixed multi-second freezes when moving animals with some mod combinations.
- Fixed animals with better health genetics losing health faster, not slower, when they are short of food.
- Fixed old-age and accident deaths becoming more frequent the more days your months have.
- Fixed an animal at the dealer or in the artificial insemination catalogue occasionally missing a day of ageing and disease progress when the animal listed before it died that day.
- Fixed the Diseases dialog cutting off long disease names and misaligning its column headers.
- Fixed the pen selector not getting keyboard focus when a tab opens on an empty pen.
- Fixed the daily deaths summary showing the English word "from" in every language.
- Fixed food, water and straw rates under 1 litre a day showing as "0L / day".
- Fixed pasture pens leaving meadow grass out of the food total and feed forecast.

### Translations
- Updated the Russian translation (contributed by frezer89).

### Documentation
- Explained vaccination, footrot and protection from the mother in the disease and breeding guides, the overview, the FAQ and the cattle, pig and sheep factsheets.
- Corrected the mod compatibility and Hof Bergmann pages on what the LSFM Animal Transport Pack's herding does with Realistic Livestock.

## 1.4.0.0:

### Heads up before you update
- Every disease infection, immunity, part-way treatment and CVM carrier in your save is cleared on first load - the new disease records cannot read the old ones. Your herd starts out disease-free and CVM-free.
- The Diseases setting becomes a difficulty level: an existing save lands on Normal, or Off if diseases were off. The Disease Chance setting is gone.
- A sick animal that shows symptoms can no longer be sold or taken to a butcher, by you or by the herdsman. A herdsman sell rule for animals with any disease now sells none - switch it off or change its filter.
- Foot and mouth treatment is now a one-month course like every other disease, instead of three months.

### Added
- Added avian flu (HPAI) for chickens, BRD for cattle and pulpy kidney for sheep and goats - HPAI cannot be treated, so cull a bird that shows it straight away to stop it spreading through the flock.
- Added colic, the first horse disease: a horse can fall ill with it on its own (it never spreads), grows more slowly if it is still young, and can die of it; a $500 treatment course cures it about half the time.
- Added a hidden phase on Hard and Very hard: a newly infected animal of most diseases shows nothing until its symptoms appear, and on every level the "Contracted" message now arrives on the day symptoms show; an animal still in the hidden phase already spreads its disease.
- Added illness effects on growth and breeding - most illnesses slow weight gain while an animal shows symptoms, and mastitis and foot and mouth also lower its chance of conceiving.
- Added a Cull button to the Diseases dialog for an animal showing symptoms: it removes the animal from your herd for good and pays 33% of its current sale price, or nothing for a chicken.
- Added Choose Diseases to the RL Menu settings: switch individual diseases off so no new cases of them start; animals that already have one keep it until it runs its course.
- Added a message when a treatment course ends without curing the animal.
- Added a credit to Renfordt's Enhanced Livestock: changes to the disease system are inspired by it, with some parts converted directly from it.

### Changed
- Rebuilt the disease system to run on the daily tick instead of once a month - catching, spreading, treatment and recovery all move day by day, and each disease's chance of striking is a monthly rate by age, so longer months no longer raise it.
- Turned the Diseases setting into a difficulty choice - Off, Easy, Normal, Hard or Very hard: on Easy and Normal, the default, diseases are rare or strike now and then and show symptoms at once, while on Hard and Very hard they strike more often, spread faster and most take a while to show.
- Changed natural recovery so an untreated animal that survives stays sick for at least its illness's minimum length and then recovers on a daily chance - some animals now stay sick longer than others.
- Changed every treatable disease to a one-month treatment course, charged day by day while it runs - foot and mouth drops from three months to one.
- Changed illness effects on production - less milk, goat milk, eggs, wool and manure, and PED raises liquid manure - to apply in full while an animal shows symptoms and about half as strongly while it is still in the hidden phase.
- Changed the lower sale price for a sick animal to apply only while it shows symptoms - a recovered animal or a CVM carrier now sells at full price.
- Stopped sick animals being sold or taken to a butcher while they show symptoms - by you or by the herdsman. A herdsman sell rule for animals with any disease now sells none, and in mark mode marks none; a herdsman move to a butcher leaves sick animals in the pen and tells you how many it skipped.
- Renamed Avian Flu to Avian Flu (LPAI) in every language, to tell it apart from the new HPAI.

### Removed
- Removed the Disease Chance setting - the difficulty level replaces it.

### Fixed
- Fixed saving while a horse is out of its pen removing vehicles from the save - one per horse out, taken from the start of the vehicle list and sometimes the horse itself.
- Fixed January and February messages appearing below the previous year's messages in the Messages tab; pregnancy due dates, birthdays and the feed forecast now use the right year in those months too.
- Fixed one bad entry in the disease definition file silently dropping every disease defined after it - an authoring mistake now warns and skips just the offending entry.

### Documentation
- Rewrote the disease guide to cover all nine diseases, the hidden phase and the difficulty levels.
- Corrected the settings reference: disease messages are not collected into daily summaries, though a death from disease still counts in the day's deaths summary.

## 1.3.2.1:
- Fixed newborn rabbits on the Witcombe map never gaining health, so many of them died at their first day change - rabbits of every age now eat and drink the amounts the Witcombe support sets.
- Corrected the disease guide's spread ratings - Foot & Mouth is the one disease that sustains an outbreak on its own, while PED and avian flu outbreaks usually burn out.
- Documented in the pack-creation guide which curves accept decimal values - food, water and straw do, every other curve reads whole numbers only.
- Enabled animal packs to set decimal food, water and straw rates, such as 0.2 - they were previously cut down to whole numbers.

## 1.3.2.0:

### Heads up before you update
- Treating a disease now costs money. Any animal already part-way through a course starts charging on the next month - Foot & Mouth bills $250 a month across its three months, mastitis $200 and PED $150.
- The old per-pen herdsman's leftover settings are cleared out of your save the first time you save after updating. It has not run since v1.3.0.0 and the Herdsman tab in RL Menu replaces it.
- The custom Mark Animal and Castrate Animal keybindings are gone, and any custom keys you had set for them are ignored.
- An animal already stuck showing "Being treated" after being cured keeps that label until its immunity expires; there is no repair pass.
- For mod authors: getAIManager on a Realistic Livestock animal pen is removed with no replacement.

### Diseases
- Changed the disease signal on animal cards from a red row to status icons, so you can tell an untreated animal from one under treatment and spot a CVM carrier at a glance.
- Fixed animals dying from a disease they had just beaten - curing an animal, by treatment or by natural recovery, now reliably saves it.
- Fixed cured animals still dying of the same disease all through the months they were meant to be immune - almost no chicken used to survive avian flu, even after recovering from it.
- Fixed every treatment curing after a single month regardless of the disease - Foot & Mouth now runs the full three-month course its treatment is meant to take.
- Fixed animals that had recovered from a disease, and CVM carriers, still being listed as diseased - they now group, sort and filter as healthy, so the Diseased Animals list only shows animals that are actually sick.
- Fixed recovered animals still spreading the disease they beat, so outbreaks now burn out instead of running for the whole immunity window.
- Fixed a sick animal not passing its disease on during the month it recovered or died - the month an infection ended counted as if the animal had never been contagious.
- Fixed the Immune label counting up from when the animal caught the disease instead of counting down the protection it has left.
- Fixed the cured notification arriving a year or two late - it now appears on the month the animal actually recovers, instead of when its immunity runs out.
- Fixed a treatment you stopped part-way reading as Not treated, so the status now agrees with the months left and the Resume button.
- Fixed disease treatment being free - the fee is now taken from your farm balance and shown as a cost, where it used to appear as income and never leave your account.
- Fixed a newly infected animal reporting its infection age as "-1 years, 11 months" in the info box until the next month began. It now reads 0 months.
- Fixed the Diseases button being usable by farm members without the Trade Animals permission - starting a treatment commits the farm to a recurring per-animal fee, so it now follows the same permission as the other animal actions.
- Fixed diseases never reaching other players in multiplayer - a client saw whatever the herd looked like when they joined, so an animal falling ill, being cured, or coming out of immunity went unnoticed until something unrelated happened in that pen. Health and treatment now update as they happen.
- Fixed an animal the server had just cured reading as "Being treated" on other players' screens when treatment was toggled.

### The animal screen and the per-pen herdsman
- Changed every route into the animal screen to open the RL Menu, including ones other mods trigger - some previously opened the old screen and others did nothing at all.
- Stopped replacing the base game's hand-tool sorting on the statistics screen - Realistic Livestock had been overriding it with code that behaved like the base game's, so nothing changes on that screen, but the mod no longer overwrites other mods that adjust it.
- Removed the old animal management screen for good. Browsing and managing animals is unchanged - the RL Menu already handled all of it. In the rare case another mod opens the animal screen in a way the RL Menu cannot take over, you now see the standard Farming Simulator screen instead of the old Realistic Livestock one.
- Removed the old per-pen herdsman, the automation you used to set up on a single animal pen - it has not run since v1.3.0.0, the Herdsman tab in RL Menu replaces it, and its leftover settings are cleared out of your save the first time you save after updating.
- Removed the leftover Mark Animal and Castrate Animal keybindings - they had stopped doing anything, and any custom keys you had set for them are simply ignored now.
- Removed the getAIManager function that other mods could call on a Realistic Livestock animal pen, with no replacement, because the per-pen herdsman it handed back no longer exists.
- Fixed being stranded on the old animal screen with no way out - not even Escape - when another mod opened the animal screen in a way Realistic Livestock could not take over. The RL Menu now opens as intended in that case.
- Fixed the R shortcut being listed as "Open Animal Screen" in the Controls settings, naming a screen that no longer exists - it now reads "Manage Animals" in every language, matching the button it triggers.

### Translations
- Added Spanish as a new language, covering the menus, filters, herdsman, settings, messages and in-game help - it arrives as one of the most complete translations the mod ships (contributed by zarvaoo_16).
- Completed the Dutch translation - the many menu, filter, herdsman, settings and message strings that were still showing in English are now translated (contributed by Nozem1982).
- Completed the Ukrainian translation - the menus, filters, herdsman, settings, messages and in-game help were still largely in English (contributed by Kalderone Daniil_ua).
- Completed the Czech translation - the menus, filters, herdsman, settings, messages and in-game help were still largely in English, and the insemination straw is now named as such rather than as bedding straw (contributed by Mapolap).
- Fixed the herdsman labels in thirteen languages still carrying wording retired two releases ago - among them a budget field that read as a share of herd value when it actually sets a share of your farm money.

### Documentation
- Updated the disease guide's survival tables to match the new post-recovery rules - a cured animal faces no further risk from the disease it beat until its immunity lapses.

## 1.3.1.0:

### Heads up before you update
Things that affect existing saves:
- Dealer animal genetics follow a natural bell curve now. An "Extremely good" animal drops from roughly one in 25 to under one in 200, and "Very bad" ones from about one in 20 to about one in 160. Existing dealer stock is untouched and converges to the new curve as the dealer restocks.
- Saved genetics filters and herdsman goals keep their stored 0-99 thresholds but now cover a different share of dealer stock. A filter like "overall genetics at least 90" goes from a few percent of the dealer's animals to well under one percent. If a saved filter suddenly returns nothing at the dealer, lower its threshold.
- Changing "Dealer Animal Quality" discards the current dealer stock and restocks with new animals.

### Added
- Added "Choose Animals For Sale" in RL Menu > Settings > General - pick which animals and age groups the animal dealer offers, and the dealer restocks to match. Admins can change it in multiplayer, and every player's dealer updates to match.
- Added "Dealer Animal Quality" in RL Menu > Settings > General - choose whether the animal dealer stocks Budget, Standard or Premium animals. Budget stock is weaker and cheaper; Premium stock is stronger and costs more. Changing it discards the current dealer stock and restocks with new animals, and it does not affect the AI animals used for insemination. Admin only in multiplayer.
- Added "Horse Care" as a Herdsman task - it exercises and grooms the horses in a chosen horse pen every day so their Daily Riding and Cleanliness stay up and they hold their sale value, charging a wage for every horse it looks after.
- Added a "Select Section" control to "Choose Animals For Sale" - the S key, or its button, ticks or unticks just the animal group you are on and leaves the rest of the list alone.
- Added a note on each Herdsman task setting that is required but empty, or that holds a number outside its allowed range, so a task that will not run now tells you which field to repair instead of showing the same neutral prompt as a setting you simply have not filled in yet.

### Changed
- Changed animal dealer quality to follow a natural bell curve instead of piling animals up at the best and worst extremes. Most dealer animals are middling: an "Extremely good" one drops from roughly one in 25 to under one in 200, "Very bad" ones from about one in 20 to about one in 160, and an animal's traits now sit closer to each other. Existing dealer stock is untouched and converges to the new curve as the dealer restocks.
- Changed what saved genetics filters and herdsman goals match - they keep their stored 0-99 thresholds but now cover a different share of dealer stock because of that curve change, so a filter like "overall genetics at least 90" goes from a few percent of the dealer's animals to well under one percent. If a saved filter suddenly returns nothing at the dealer, lower its threshold.
- Changed the Herdsman task editor to put the task's on/off switch at the bottom of its settings instead of near the top - you fill in the job, filter and pens first and switch the task on last.
- Changed Space in "Choose Animals For Sale" to tick or untick the whole list at once instead of only the group you were on, matching every other multi-select list in the mod.

### Fixed
- Fixed the animal dealer's poorest stock lingering forever on established saves - listings now rotate off the shelf after at most two in-game days.
- Fixed a Herdsman task keeping a filter its new job cannot use when you change the Operation - the filter and any now-unsuitable pens are cleared, so the task can be repaired instead of being stuck with a filter the picker will not offer.
- Fixed a change to an already-enabled Herdsman task being thrown away when it left the task incomplete - the task is now switched off for you and keeps your change, ready to finish and switch back on.
- Fixed saved filters and herdsman rules being lost (and overwritten on the next save) when loading a save that has no Realistic Livestock animal data.

### Translations
- Fixed stray characters that had been shipping in ten of the translation files.

### Documentation
- Added user-guide coverage for the two new dealer controls and the Herdsman's Horse Care task, plus a FAQ entry on why a pen can show only one animal in husbandry.
- Fixed the user guide still listing a Shift + T keybind for the visual-animals control - that key was removed when the control moved into RL Menu > Settings > General.

### Compatibility
- Listed the Sheep Breeds Pack for RLRM alongside the Cow Breeds Pack as a supported animal pack.

## 1.3.0.1:
- Improved the saved-filter editor - comparison operators now read as plain English ("is at least", "is one of", "does not contain", ...) in the Compare dropdown and each condition row, instead of programmer symbols.
- Fixed the saved-filter editor showing the Gender, Breed, and Name fields as raw internal names in the field picker and condition rows.

## 1.3.0.0:

### Heads up before you update
Things that affect existing saves:
- The old herdsman automation no longer runs. Set up your automation again in the new Herdsman menu.
- The old animal screen is removed: your pens, on-foot dealers, the R key, and trailer-to-butcher deliveries all open the new RL Menu now.
- All mod settings moved into the RL Menu's Settings tab; the in-game Settings page is now a single button that opens it.
- Breeding ages were adjusted (goats from 8 months, horse stallions from 24, hens stop hatching by ~5 years, roosters retire at 6), so existing herds breed on a slightly different schedule.
- The "max visible animals" control moved to RL Menu > Settings > General (the Shift+T key was removed).

### New livestock menu
- Added the RL Menu as the mod's main animal-management interface - a standalone tabbed menu.
- Added opening it from anywhere with your own key (default Right Shift + O, set in Controls), plus from your pens, on-foot dealers, the R key, and trailers.
- Added memory of your selected pen and animal as you switch tabs, with the husbandry list sorted alphabetically.
- Added status icons on every animal card - pregnancy, recovering, infertile or castrated, lactating, producing wool, and laying eggs.
- Added a Manage tab - animal list with a detail pane (pedigree, genetics, diseases, inputs and outputs) plus per-animal actions: Mark, Monitor, Rename, Diseases, Inseminate, Castrate. Genetics shown as a 0-99 score next to each trait.
- Added a Messages tab - chronological feed with single and bulk delete.
- Added a Move tab - move animals between pens or deliver them to a butcher, one or many at a time; a feed-runway estimate shows how many months the current feed lasts.
- Added a Sell tab with a shopping-cart summary (count, price, fee, total).
- Added a Buy tab - browse dealer animals with per-row prices and a running cart total; buy one or many via a destination picker.
- Added an AI tab - browse dealer bulls by species, pick a straw quantity with live price preview, favourite bulls, and buy straws without leaving the menu.
- Added Saveable Filters - build reusable filters in-game (Settings > Filters) on age, gender, pregnancy, lactation, genetics, subtype, weight, health, marks, and name; multi-value "in / not in" via a Select Values dialog; cross-species matching when Animal type = ANY.
- Added F on the Manage/Buy/Sell/Move tabs to cycle filters (shown as a chip), with a per-filter "Show on" axis (All / Owned herd / Dealer) to keep the cycle tidy, and one-click saving of the current Quick Filter as a reusable filter.
- Added a Settings tab - all mod settings now live here instead of on the in-game settings page, including a new "Animal Country of Origin" setting that chooses the country new animals are registered in (ear tags, identifiers). New animals only.
- Added trailer handling in the menu - move animals between a pen and a parked trailer, buy into or sell from a trailer at the dealer, and load or unload horses from a standalone trailer out in the world.
- Added a Herdsman tab - create, duplicate, and delete named automation tasks; each runs one action (sell, buy, castrate, naming, AI insemination, or move) on the animals matched by a saved filter across the pens you choose. A move task can target a butcher (Extended Production Point); animals outside its age range are skipped and reported.
- Added a task editor - name, enable or disable, per-action options (animals per day, budget, naming convention, AI semen choice), and a choice to mark matching animals for review or perform the action outright, with per-row help tooltips.
- Added automatic day-change task runs, server-side, in order (sell, buy, castrate, naming, AI, move), respecting each task's cap, budget, and the destination's free space; a herdsman wage applies per farm. The herdsman reports what it did in the Messages tab (folded into daily counts when message summary mode is on).
- Added server-authoritative multiplayer for everything in the new menu - it syncs to all players, open menus refresh live, and late-joining players receive the full filter and rule set.
- Added new user guides for Saved Filters and Herdsman automation, and made the user guide site downloadable as a PDF.

### Multiplayer fixes
- Fixed husbandry log messages (animal buy/sell/move, births, deaths, and daily summaries) appearing only after rejoining instead of live for connected players.
- Fixed inseminating a female from the menu silently doing nothing on dedicated servers and clients (no pregnancy, and a straw was wasted); straw counts now stay in sync across all players.
- Fixed a mother's post-birth recovery appearing stuck as "recovering" instead of counting down live, which had wrongly blocked inseminating her again until a relog.
- Fixed rapidly triggering two animal trades of the same kind (buy, sell, or move) risking the wrong animals or leaving the menu stuck - trades now run one at a time with a "trade in progress" notice and timeout recovery.
- Fixed animals from a DLC that is installed but not active in the session being loaded, which showed them as the wrong breed or gender, or corrupted them when bought, for players without the DLC.

### Fixed
- Fixed cows on Hof Bergmann v1.4 cow pastures not producing milk (all cow breeds produce milk cans again).
- Fixed the pen feed forecast under-estimating the months-of-feed range at higher days-per-month settings - it now reflects the real days of feed remaining.
- Fixed a declined semen purchase (e.g. not enough money) using up dealer spawn space, so repeated declined attempts can no longer eventually make valid purchases fail with a "no space" message.
- Fixed an FPS stutter when switching the active implement (G) - the animal-visibility settings dialog now loads once per session instead of on every switch.
- Fixed pressing Esc in an animal pen's menu opened from the in-game menu (Animals page) closing straight to the game instead of returning to the in-game menu.

### Compatibility
- Documented that the LSFM Animal Transport Pack's animal herding/driving feature does not work with RLRM (it opens the animal screen through the pack's custom transport object, which the new menu does not recognise); the rest of the pack is unaffected. Hof Bergmann bundles this pack - see the mod-compatibility guide.

## 1.2.6.0:

### Added
- Added trailer loading and unloading at a pen - walk up to a parked livestock trailer to move animals between the pen and the trailer.
- Added trailer buying and selling at the dealer - with a trailer present, the Buy tab buys animals straight into the trailer and the Sell tab sells straight from it.
- Added standalone trailer handling out in the world - walk up to a parked trailer to load loose horses into it and unload them back out.
- Added a Herdsman tab in the RL Menu - create, duplicate, and delete named automation tasks. Each task runs one action (sell, buy, castrate, naming, AI insemination, or move) on the animals matched by one of your saved filters, across the pens you choose.
- Added a herdsman task editor - set a name, enable or disable the task, configure its options (animals per day, budget, naming convention, AI semen choice), and choose whether the task marks matching animals for review or performs the action outright. Per-row help tooltips explain each option.
- Added filter and target-pen pickers inside the task editor - the filter list is scoped to the task's action (buy draws from the dealer pool; sell, castrate, and AI from your own herd) and the pen list to the filter's animal type. A task needs a filter and at least one pen to be enabled, so incomplete drafts can be saved disabled.
- Added automatic day-change task runs, server-side, in order (sell, buy, castrate, naming, AI, move), respecting each task's animal cap, budget, and the destination pen's free space. A herdsman wage is deducted per farm.
- Added day-change notifications - the herdsman posts the same per-pen messages the legacy herdsman did (sold, bought, castrated, named, inseminated, moved, or "marked for ..."), folded into daily counts when message summary mode is on.
- Added an orange banner warning when a pen still has the legacy herdsman enabled - the menu-based tasks run alongside the legacy per-pen herdsman, not instead of it, so avoid running both for the same pen or actions and wages get applied twice.
- Added multiplayer sync for herdsman tasks - create / edit / delete sync to all players and an open menu refreshes live; the day-change actions replicate to clients, including on dedicated servers.

### Changed
- Changed livestock trailers to load and unload in the RL Menu instead of the legacy animal screen.
- Changed trailer transfers to run server-side through the same events the legacy screen used, so they sync to all players, including on dedicated servers.

### Fixed
- Fixed goats showing wool instead of milk production in the animal genetics overview, across the RL Menu, the legacy info dialog, and the on-foot look-at panel.
- Fixed pregnancies not tracking each animal's configured gestation period closely, especially at higher days-per-period settings where they previously ran too long (contributed by borondy).
- Fixed young animals maturing far too fast at higher days-per-period settings - they now grow to full size over their proper age range (contributed by borondy).
- Fixed settings changed in the RL Menu (Settings > General) not syncing to the server in multiplayer - they now persist across save/reload and update live for other players, where previously these changes were silently lost on dedicated servers.
- Hardened against a possible crash when a mod or game code path looked up a missing (nil) text label - the lookup now falls back safely instead of stopping the game, and logs a warning.

### Translations
- Fixed the Danish herdsman sell tooltip to show the specific sell age again instead of a vaguer phrasing that dropped it.
- Added French translations for the new herdsman task editor, filter editor, daily-summary, mod-compatibility, and saved-filter strings that were still showing in English (contributed by squall39).
- Fixed the German animal-move confirmation showing a leftover price that the other languages never displayed.
- Updated Italian with a native-speaker refresh across the menu, settings, and help text, plus the herdsman move strings that were still showing in English (contributed by FirenzeIT).
- Added Turkish translations for the many menu, herdsman, settings, and message strings that were still showing in English (contributed by Cyber-Syntax).
- Changed new filter and herdsman labels to fall back to English instead of showing raw text codes in languages that have not translated them yet.

### Compatibility
- Changed FS25_AnimalFoodCalculator to a blocking conflict instead of a dismissible warning - it breaks RLRM's animal feeding and milk/egg/wool output, so the game stops and prompts a restart to disable it.

## 1.2.5.0:

### Added
- Added a mod compatibility bridge - RLRM can now coexist with some foreign mods that overlap its hooks, via per-mod shim files in `mod_support/<ModName>/` (same layout as the map-support bridges). The framework activates automatically when a registered foreign mod is detected; shim files self-disable cleanly when their target mod is absent, with no impact on RLRM-only setups.

### Changed
- Improved Hereford calves to use the breed-accurate red-and-white coat (adults shipped in 1.2.4.0; UV-layout tip from [MA] BavarianRedneck).
- Changed quick filter persistence to be tab-local and shown in the chip ("QF" alone or combined with a saved-filter name); it clears automatically when you leave the tab.

### Fixed
- Fixed selling or buying animals via a livestock trailer at the dealer logging `Error in AnimalSellEvent` / `Error in AnimalBuyEvent ... missing method 'addRLMessage'`. The sales themselves always completed.
- Fixed animal lists showing wrong breeds or species in multiplayer on clients missing a DLC the server has installed (e.g. Highland Cattle rendering as Water Buffalo). Server data was always correct; only the receiving client misrendered.
- Fixed player-initiated insemination from non-host clients not propagating to the server and other clients within one network frame (previously applied locally only).
- Fixed empty dewars (0 straws remaining) surviving save/load or a storage round-trip; they now self-delete on the server in every code path. Affected saves clean up on next load.
- Fixed newborns of the same farm inheriting "Children" counts from another species' male with the same identifier (e.g. a Texel ram showing 61 children due to a rooster collision). Existing bogus counts are not auto-cleaned.
- Fixed the AI insemination "not enough money" check not blocking dewar purchases priced above farm balance (both RL Menu AI tab and the legacy R-key flow).
- Fixed the Artificial Insemination dialog's Inseminate button staying latched to the first row instead of enabling and disabling per selected dewar.
- Fixed per-visual `canBeBought="false"` on animal sale stages being silently ignored at the dealer. Packs can restrict a breed to juvenile-only or adult-only sales; default bundle behavior unchanged.
- Fixed pens overflowing past capacity when multiple pregnancies mature on the same day-change. Existing overcap saves heal gradually via natural deaths or sold animals.
- Fixed defensive pregnancy backfill on legacy / orphaned saves passing nil instead of the mother's quality for offspring of mothers missing `impregnatedBy.quality`. Normal pregnancies were always correct.
- Fixed the quick filter dialog silently applying a "Healthy animals only" filter on open + OK; the disease filter now defaults to any.
- Fixed quick filter dialog polish - added a title, aligned the scrollbar inside the dialog body, stopped clamping slider ranges to a previously-applied filter, and fixed option rows drifting to the wrong segment or slider thumb after scrolling. Applies to both the new RL Menu and the legacy R-key screen.
- Fixed Settings > General not being admin-only end-to-end. Non-admin players could previously edit most rows; changes would revert or briefly affect the server.

### Documentation
- Documented the Hof Bergmann support page and FAQ - the HB bull stable's BULLSPERM trigger stays empty under RLRM (HB models bull sperm as a milk output; RLRM only produces milk for lactating female cows). HB pasture bulls remain decorative.

### Compatibility
- Added Seasonal Wool Production (Argsy Gaming) compatibility - RLRM and SWP now coexist without the previous double-production of wool. SWP handles wool as a seasonal event with a single output per sheep per season; per-pen yield matches vanilla SWP based on flock size (mature sheep aged >= 8 months). Trade-off: wool yield does not reflect RLRM per-animal genetics.

### RL Menu (preview - work in progress)
- Added in-game editing of Saveable Filters from Settings > Filters. All engine field types supported (numeric, boolean, gender, subType, name); multi-value "in" / "not in" via a Select Values dialog; cross-species matching when Animal type = ANY. Out-of-range numeric values are rejected with a visible hint.
- Added a per-screen "Show on" axis (All / Owned-herd / Dealer) to Saveable Filters so the F-cycle stays uncrowded once you have several filters.
- Added a Save filter button to the Quick Filter dialog that turns the current dialog state into a new saveable filter and opens Settings > Filters on the new row. Price conditions cannot be saved and are dropped with a warning.
- Added a feed-runway estimate to the Pen Info and Move tabs in the "Total Capacity" row - a `(~N-Mm)` range shows how many in-game months the current feed lasts, accounting for lactation, gestation surge, scheduled births, and per-animal metabolism. The capacity bar and text turn red when the runway drops below 2 months.
- Changed Settings > Filters so New filter / Duplicate picks the next free suffix as max existing N + 1, so names no longer collide after deleting earlier-numbered entries. Saved-filter cards now use the dealer-card visual style so more fit on screen.
- Changed the Animal Dealer to open the new RL Menu (Buy tab) at the shop counter and on walk-up; trailer loading still uses the legacy screen.
- Fixed filter create / rename / delete not refreshing peer Info / Buy / Sell / Move tabs live in multiplayer, which needed a menu reopen.
- Fixed RL Menu tab and header icons rendering at about half base-game size.

### Herdsman automation rules (preview - backend groundwork, no in-game UI yet)
- Added the foundation for upcoming saveable Herdsman rules that pair a saved filter with an automated operation (sell, buy, castrate, naming, or AI) across chosen pens. Rules persist across save/load in rm_RlSettings.xml; a corrupt or hand-edited rule record is dropped safely on load. Multiplayer: rule add / edit / delete propagate to all players, and a player who joins mid-session receives the server's full rule set on connect.

## 1.2.4.0:

### Added
- Added map support for Le Mechet by MA7Studio (https://farming-simulator.com/mod.php?mod_id=357964) - four French cow breeds (Charolaise, Montbeliarde, Simmental, Vosgienne) with bull variants; full breeding, genetics, and reproduction; per-breed pricing, milk curves, and reproduction signatures preserved from the map's source XML.
- Added an in-game warning when two map bridges or animal packs replace the same animal type's husbandry. The second one wins and the first one's animals can become invisible (ghost animals); RLRM now shows a dismissible warning at mission start so the cause is visible instead of silent.
- Added clean loading of Witcombe Park Farm 1.3.0.0 (v4) with the existing map bridge.
- Added saveable animal filters - define filters that match on age, gender, pregnancy, lactation, genetics, subtype, weight, health, marks, and name, nested with AND/OR groups; filters persist across sessions in the savegame. For now filters are authored by hand-editing rm_RlSettings.xml - the in-game editor ships in a future release.
- Added F on the Info / Buy / Sell / Move tabs to cycle through saved filters; the active filter shows as a chip on the tab. Filter selection is shared across Info / Move / Sell; Buy keeps its own selection per dealer flow.
- Added multiplayer sync for filter create / update / delete across all connected players (admin or tradeAnimals permission required); late-joining clients receive the full filter set on connect.
- Added a Settings tab with two subtabs - [General] surfaces the existing RL settings (now editable from both the new menu and the legacy GAME SETTINGS page, reordered into thematic groups: Mortality, Health & Disease, Husbandry & Economy, Custom Animals, Message Log, Display Preferences, Tools & Admin), and [Filters] lists your saved filters (read-only view today; in-game editor in a future release). Toggling a setting on either General page reflects on the other when re-opened.

### Changed
- Improved the Hereford adult cow and bull skin to a more breed-accurate red-and-white coat. Texture contributed by [MA] BavarianRedneck.

### Fixed
- Fixed the finance overview showing the `Missing 'finance_medicine' in l10n_en.xml` fallback instead of "Medicine" for animal medicine costs.

### Translations
- Improved the French translation with a refresh by community contributor @squall39 (PR #83) - native-speaker corrections to existing strings and translations for the new RL Tabbed Menu strings (Messages, Info, Move, Sell, Buy, AI tabs).

### Documentation
- Improved the user guide cattle milk chart to reconcile with the breed-range table; a footnote spells out which factors compose into the table range (the chart is the lifetime age envelope; the table folds in lactation-phase factor and genetics multiplier).
- Added a Filter Hand-Crafting reference page in the user guide for power users authoring saveable filters in rm_RlSettings.xml until the in-game editor lands.

### Compatibility
- Documented that Le Mechet is NOT compatible with the Cow Breeds Pack for RLRM (FS25_CowBreedsRLRM) unless you use the latest development version of the Cow Breeds Pack - both replace the cow husbandry config and only one can win. Use Le Mechet alone, or pair it with the latest dev Cow Breeds Pack. The new in-game warning will fire if you load both together.
- Removed Hereford from the dealer when Le Mechet is the active map.

## 1.2.3.0:

### Added
- Added a non-blocking startup warning for known-trouble mods - a dismissible dialog at game start with a link to the new Mod Compatibility reference page; hard-conflict mods are unchanged.
- Added support-log diagnostics for lag triage and bug reports - per-pen timing summaries for day-change/cluster-update/visual-update/buy operations, an `rlDumpSettings` console command, and a one-time startup dump of active RL settings (set log level to DEBUG to see timing detail).

### Changed
- Improved bulk animal operations (move, sell, buy, AI sell) and multiplayer sync of reproduction/death cycles - large herds no longer freeze the game; clients receive a single update per affected husbandry instead of one per animal; day-change with simultaneous births collapses to one cluster-update per pen.
- Changed pregnancy food and water consumption to cap at 2x the non-pregnant baseline (previously sows with large litters reached 4-9x during late gestation; cattle and sheep with typical litters are unaffected). Builds on contributor PR #72 - thanks @borondy.

### Fixed
- Fixed the multiplayer hard-conflict dialog not firing on every peer; pure clients connecting to a host with a known-conflict mod are now returned to the main menu instead of silently entering a broken session.
- Fixed pregnant and lactating cows/goats not actually drinking more water - the multiplier was being computed but silently discarded.
- Fixed pregnancy state occasionally clearing the pregnant flag inconsistently after an internal cleanup, which affected pregnancy sync across multiplayer peers and sale animals at the dealer.
- Fixed a multiplayer error that left pig and horse pregnancies unsynced to clients (both natural conception and AI-straw insemination would appear to succeed on the host but never replicate to other players).
- Fixed a multiplayer crash on per-animal load/unload from the trailer animal screen - clicking the single-row load button crashed the client and corrupted the move packet on the server. Multi-select bulk was the only working path until now.
- Fixed rabbits on Witcombe never getting pregnant - the Witcombe bridge now ships a fertility-by-age curve for the RABBIT type.
- Fixed Witcombe Highland Cattle rendering as a small Angus calf at all ages and Witcombe Herefords rendering as Limousin-coloured Angus instead of the white-face Hereford. Witcombe's custom Hereford dealer-menu thumbnails are preserved.
- Fixed Jersey cows on Witcombe showing the marker spray and monitor collar permanently regardless of actual state; the same fix applies to Witcombe-bridge sheep and pig breeds (Texel / Suffolk / Blue-Faced Leicester rams, Gloucestershire Old Spot boar) and Hereford bulls.
- Fixed the marker tool crashing on Jersey or Highland (added cream and auburn marker colours; unregistered breeds fall back to white).
- Fixed the RL Menu Messages tab not clearing the per-pen unread flag on open; existing saves with stuck unread flags will auto-heal the first time you open the Messages tab.
- Fixed redundant "animals changed" notifications firing multiple times per mutation.

### Documentation
- Added a Breeding Reference page in the user guide - per-breed table of female and male breeding ages, gestation, and peak litter sizes across all base species.
- Fixed user guide accuracy - Witcombe Hereford peak (the value at 18 months is not the peak; the peak is at 24 months), PED disease fatality framing (time-since-infection rather than age-when-infected), and lactation-bonus wording.

## 1.2.2.0:
- Added Witcombe map support - new UK breeds (Jersey, Gloucestershire Old Spot, Texel, Suffolk, Blue Faced Leicester) with full breeding, genetics, and reproduction; rabbits get viable weights, litter sizes, and consumption rates; automatic version-aware compatibility
- Added a Buy tab to the RL Menu (preview) - browse dealer animals, see per-row prices and a running cart total, then buy one or many at a time via a destination-picker flow
- Added an Artificial Insemination tab to the RL Menu (preview) - browse dealer bulls by species, pick a straw quantity with live price preview, favourite bulls, and buy straws without leaving the menu
- Changed Hereford on Witcombe to use a heritage breed profile - 9-month gestation, premium pricing (300/3000), and an 18-month sell-price peak
- Changed Info tab genetics to show a 0-99 score next to each label (e.g. "97 - Extremely high") so animals within the same bucket can be compared at a glance
- Fixed the RL Messages tab not showing "Bought/Sold N animal(s) for €X" entries in singleplayer after buying or selling (previously these entries only appeared in multiplayer)
- Fixed a potential multiplayer crash when changing monitor, name, or disease treatment on an animal while the husbandry is being sold or demolished
- Fixed the multiplayer insemination result notification to clients reporting success when the insemination actually failed
- Fixed the RL Menu (preview) Sell and Info tabs showing a stale farm balance until the next action instead of refreshing immediately in multiplayer

## 1.2.1.0:

### Added
- Added multiplayer support for the "Reset Animal Dealer" and "Reset AI Animals" buttons (admin-only in MP, syncs to all players)
- Added a Sell tab to the RL Menu with a shopping cart summary (selected count, price, fee, total); animals marked as non-sellable are filtered out

### Changed
- Changed the husbandry selector to sort alphabetically by name
- Changed the RL Menu to remember the selected husbandry and animal when switching between Manage, Move, and Sell tabs
- Renamed the "Info" tab to "Manage" to better reflect its actions (mark, inseminate, monitor, etc.)
- Reordered the tabs to Sell, Move, Manage, Messages

### Fixed
- Fixed straw pickup from a dewar not syncing to the server in multiplayer (the dewar no longer "refills" on reconnect)
- Fixed the empty straw hand tool not being deleted from client inventory after insemination or return in multiplayer
- Fixed animal mark/unmark not updating the 3D visual marker immediately when unmarking (previously required relog)
- Fixed a potential multiplayer crash when receiving unknown mark keys from newer mod versions
- Fixed a straw hand tool crash when no player is carrying it
- Fixed a crash when selling an animal from a livestock trailer at the animal dealer
- Fixed a crash when opening the animal trailer screen near a rideable horse created by third-party mods (e.g. AdditionalContracts animal missions)
- Fixed prop horses from third-party mods being incorrectly converted to real animals when loaded onto trailers or into pens
- Fixed animals marked as non-sellable being sellable after loading onto a trailer
- Fixed single sell/move clearing other checkbox selections
- Fixed status icons jumping position when switching between tabs
- Fixed animal age not showing in the RL Menu stats area

## 1.2.0.1:
- Fixed deprecated fillUnit warning in game log for semen dewar

## 1.2.0.0:

### Added
- Added the new RL Menu (assign key in Settings > Controls) - a standalone tabbed menu. The legacy animal screen (R key) still works unchanged
- Added a Messages tab - chronological message feed with single and bulk delete
- Added an Info tab - husbandry selector, animal list with detail pane (pedigree, genetics, diseases, inputs/outputs), and action buttons (Mark, Monitor, Rename, Diseases, Inseminate, Castrate)
- Added a Move tab - move animals between husbandries or to butchers with single-move and bulk-move using checkbox multi-select
- Added status icons on animal list cards showing pregnancy, recovering, infertile/castrated, lactating, producing wool, and laying eggs at a glance

### Changed
- Rewrote the semen dewar as a vehicle/pallet - fixes game freeze when looking at the dewar, multiplayer pickup failures, and invisible dewars after mid-game purchase
- Changed dewar state (straws, bull genetics) to persist through save/load and object storage cycles

### Fixed
- Fixed a crash in third-party mods that inspect stored pallets (e.g. Time Saving Stock Check) when a semen dewar is placed in object storage
- Fixed multiplayer desync - mark, castrate, monitor toggle, rename, and disease treatment changes from a client now sync to all other connected players
- Fixed all pre-existing animals getting the same identity (e.g. "UK 1 1") when installing RL on an existing save for the first time - also self-heals saves already affected
- Fixed fillType errors in the log when third-party selling station mods reference the ANIMAL category

### Translations
- Updated the Czech translation (community contribution by Kynuska)
- Added the Hungarian translation (community contribution by Toamsz93)
- Added missing translation keys across all 16 languages

## 1.1.4.0:
- Added diagnostic logging for fillType mismatches in pallet and milk output
- Disabled four horse breeds not natively supported by Hof Bergmann (Pinto, Chestnut, Bay, Dun) from the dealer - existing savegame horses of those breeds are unaffected
- Fixed horse breed visuals on Hof Bergmann - adult horses no longer display as foals, breed colors now match correctly, and the foal-to-adult model transition now works
- Fixed horse riding and equipment on Hof Bergmann v1.4 - saddles, carriages, and tools from the Horse Addon Pack now attach correctly
- Fixed the dealer generating sale animals for breeds marked as not purchasable on the current map
- Fixed wool not spawning on Hof Bergmann v1.4 - the bridge now remaps WOOL to SHEEPWOOL_SHEARED to match HB's husbandry buildings
- Fixed chicken eggs not spawning on Hof Bergmann v1.4 - the bridge now remaps EGG to EGG_HB to match HB's husbandry buildings
- Fixed the Hof Bergmann egg incubator failing to add hatched chicks to the husbandry when RLRM is active
- Fixed a crash when an animal output curve returns nil, which could silently stop all production in a building
- Fixed bridge output overrides replacing valid production curves with empty ones when only the fillType needed remapping
- Fixed the Hof Bergmann user guide's horse breed availability, riding notes, and wild duck clarification

## 1.1.3.0:
- Added pre-validation for bulk buy - shows which animals can't be purchased and why before confirming
- Added diagnostic logging for animal loading, breeding, and pack compatibility troubleshooting
- Added warnings when animals are lost due to removed packs or breed mismatches
- Fixed bridge animals (rabbits, quail, etc.) getting duplicate IDs in multiplayer, causing animals to disappear on clients
- Fixed the bridge animal ID counter, which now tracks per-type counters with savegame persistence
- Fixed bulk buy silently failing when map husbandries reject animal breeds (e.g. Hereford in Hof Bergmann filtered pens)
- Fixed existing saves with duplicate bridge animal IDs, which are now automatically repaired on load

## 1.1.2.0:

### Added
- Added an animal pack system - third-party mods can add breeds, override animal properties, or provide custom balance via rlrm_pack.xml
- Added Hof Bergmann 1.4 support with alpacas, quail, corrected chicken visuals, and version detection
- Added cross-color alpaca breeding (any male color can breed with any female color)
- Added an exit path so the RL animal screen returns to the in-game menu's Animals tab when opened from there
- Added an Info-tab default so the RL animal screen opens on the Info tab when entered from the in-game menu's Animals tab

### Changed
- Refactored Animal.lua internally into focused modules (reproduction, health, persistence, serialization)

### Fixed
- Fixed the animal list scroll position jumping every 5 seconds in the ESC menu's Animals tab
- Fixed a click sound playing every 5 seconds while viewing the animal list
- Fixed a crash when a husbandry doesn't register a pallet or milk fillType that its animals produce
- Fixed animal model accumulation when maps redefine existing animal types
- Fixed base game reloads clobbering RLRM's superset animal configs
- Fixed random death money compensation (33% sell price) not reaching the farm balance
- Fixed bridge animal descriptions showing "Missing" in the animal info dialog
- Fixed pig ear tag errors on Hof Bergmann maps
- Fixed sale animals of non-reproductive subtypes (e.g. bulls, dogs) incorrectly becoming pregnant
- Fixed bridge animals' offspring receiving the wrong breed when using a non-standard subtype layout
- Fixed map-defined subtypes for existing animal types not loading alongside base game configs

### Translations
- Improved the Italian translation (community contribution)
- Improved the German translation (community contribution)

### Documentation
- Added user documentation for Hof Bergmann map support (exotic animals, known limitations, FAQ)

## 1.1.1.0:
- Added version-aware map support - detects installed map version and loads the matching configuration
- Added warning dialog when an untested map version is detected (with link to report issues)
- Added breed and visual override support for map-based animal subtypes
- Fixed division-by-zero risk in horse riding fitness calculation at boundary threshold values
- Fixed horse riding value not being clamped (could accept values outside 0-100 range)
- Fixed male animals could theoretically become pregnant (missing gender guard in reproduction check)
- Fixed AI herdsman castrate notifications showing "marked for castrating" instead of "castrated" when in execute mode
- Fixed AI herdsman state tracking error after auto-buying animals
- Fixed BUM ID branding on cows showing all zeros and overlapping text

## 1.1.0.3:
- Fixed selected animal jumping to a different animal in the in-game animal menu

## 1.1.0.2:
- Changed invalid messages to be discarded on savegame load and handled gracefully in the UI
- Fixed crash on Messages tab caused by unrecognized message IDs from older dev versions

## 1.1.0.1:
- Fixed crash when moving animals between pens (nil subtraction on visual animal count)

## 1.1.0.0:
- Added Move tab for transferring animals between husbandries with destination picker and bulk move
- Added custom icons for all Animal Screen tabs
- Hid the castration tab in the herdsman screen for chickens (not applicable)
- Refactored internally for code quality and testability
- Fixed visual glitch in herdsman screen when enabling castration

## 1.0.2.0:
- Added genetics display in animal names (average score, or full breakdown per trait)
- Added sort by genetics option for animal lists
- Added selection count on bulk action buttons
- Fixed move messages in husbandry message log (were silently failing due to incorrect message keys)
- Fixed move messages showing wrong direction (to/from was swapped)
- Fixed typo in move message ("1 animals" -> "1 animal")

## 1.0.1.1:
- Fixed compatibility with Hof Bergmann's subtype filter for animal pens

## 1.0.1.0:
- Added Hof Bergmann map support - exotic animals (ducks, geese, cats, rabbits) now support full breeding and reproduction
- Added basic support for butchers using Extended Production Point (EPP) mod
- Improved offspring subtype selection for maps with non-standard animal configurations
- Fixed "Manage Animals" (R) key interfering with other mods' keybindings in different menu tabs (e.g. RemoveContract)
- Fixed bulk move allowing more animals than target pen capacity
- Fixed error when moving animals to Extended Production Points (EPP butchers)
- Added missing translation keys across all languages (sourced from EnhancedLivestock where available)
- Updated Italian translation (contributed by FirenzeIT)

## 1.0.0.0:
- Added "Manage Animals" (R) button to in-game animal menu for quick access to animal management
- Added "Select" (A) action to check/uncheck selection boxes in buy and sell dialogs
- Changed the insemination button to be disabled when a female is ineligible (pregnant, too young, recovering)
- Changed the monitor button to show a "Removing..." state when removal is pending
- Fixed keybinding collisions - each action now has a unique key (D=Diseases, C=Castrate, M=Monitor, I=Insemination, X=Mark)
- Fixed info buttons (Mother/Father/Children) intercepting Mark/Castrate keypresses - now mouse-only
- Fixed insemination button incorrectly showing on male animals
- Fixed monitor visual not disappearing when removing monitor from animal
- Fixed batch "Remove All Monitors" button not reflecting pending removal state
- Fixed milk/wool/goat milk info not showing on dedicated server clients

## 0.6.1.0:
- Fixed AI dialog insemination not syncing in multiplayer
- Fixed AI dialog insemination blocked for cows that never gave birth
- Fixed server crash when client inseminates cow with straw
- Fixed stream corruption in AI auto-insemination event
- Fixed pregnancy event silently failing to match animals on client
- Fixed dewars bought mid-game not syncing to connected clients in multiplayer
- Fixed client-side error when buying semen in multiplayer
- Fixed disease treatment toggle not syncing to server in multiplayer
- Fixed settings dependency check using undefined variable
- Fixed error spam when dismounting horse outside pen in multiplayer
- Fixed black screen when multiplayer client tries to ride a horse
- Fixed multiplayer client unable to clean horses

## 0.6.0.0:
- Added daily summary mode for message log
- Added "Reset AI Animals" button to settings
- Fixed freeze when selling animals with active filter
- Fixed possible milk production loss from birth errors
- Fixed missing texture declaration causing visual glitches
- Merged community translations
- Added a user documentation site with per-species guides
- Added FS25_EnhancedLivestock as an incompatible mod

## 0.5.0.0:
- Added compatibility handling for FS25_MoreVisualAnimals conflict
- Improved pregnancy handling
- Fixed wrong text string for water/straw in monitor menu
- Added Italian (it) translation

## 0.4.2.0:
- Improved fallback handling for days per month calculation
- Improved failover for animal subtypes and breeds

## 0.4.1.0:
- Fixed wrong text for when females can reproduce
- Fixed death message count for auto-sold newborns
- Fixed crash with invalid animal root node in visual animals

## 0.4.0.0:
- Removed Font Library dependency by inlining 3D text rendering directly in the mod

## 0.3.0.0:
- Added the initial Ritter version, based on Arrow-kb's Realistic Livestock v1.2.0.5
- Added automatic savegame migration from Arrow-kb's Realistic Livestock
- Added Highland Bulls support (based on Renfordt's PR 389)
