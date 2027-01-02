# Goblin Vendor Shrinker

Goblin Vendor Shrinker is a World of Warcraft addon that replaces the vendor window with a compact, scrolling list. It shows one item per line, so there is no paging, and a search box helps you find what you're after on vendors with hundreds of items.

It is inspired by [Gnomish Vendor Shrinker](https://github.com/TekNoLogic/GnomishVendorShrinker) by [Tekkub](https://github.com/tekkub), but is a complete rewrite with its own code.

<img width="421" height="595" alt="A Shrunken Vendor" src="screenshot.png" />

## Buying items

- **Click** to buy an item.
- **Alt-click** opens the buy window with a full stack filled in, or as many as you can buy if that is fewer. In the settings you can have it buy right away, or turn it off.
- **Shift-click** to choose how many to buy, in a box that shows the total price.
- **Ctrl-click** previews an item as usual, and shift-click links it in chat while you are typing.

Items you can't use are highlighted in red, or in a color you pick in the options. Recipes, mounts, pets, toys, cosmetics and heirlooms you already have, and house decor you own, are faded and grayed out unless you choose otherwise.

## Buying many

The quantity box takes any number you type, even several stacks:

- **+** and **-**, or the arrow keys, go up and down by the vendor's stack size.
- The stack button sets the quantity to one stack, and the arrows beside the stack count add or remove one.
- **Max** picks as many as you can afford, carry and get from the vendor.
- Large purchases are confirmed first, whether you click a row or use the quantity box. You can choose what counts as large in the options.

## Searching

Type any part of an item's name. With several words, each has to be in the name, in any order.

The words `boe`, `bop`, `bou`, `boa` and `quest` find items by how they bind, and quest items, and can be combined with parts of a name.

## Sorting

The button right of the class filter sorts the vendor by name, price, item quality or usable items first.

## EllesmereUI

With EllesmereUI enabled, the vendor window takes its look. In its Blizzard window style, and without it, the window keeps the game's frame, with the dark background of the currency tab.

## Options

You can find these under **Options > AddOns > Goblin Vendor Shrinker**, or by typing `/gvs`:

- **Size:** small, medium or large rows.
- **Use Masque:** skins the item icons and the vendor's buttons with [Masque](https://www.curseforge.com/wow/addons/masque), if you have it; the Choose Skin button picks the skin.
- **Quality Borders:** outlines item icons in the color of the item's quality.
- **Money Format:** coin icons, coins without the copper from 1 gold and the silver from 100 gold, or one of two compact text formats.
- **Unavailable Items:** the highlight color for items you can't use.
- **Cosmetics and Heirlooms** (mounts, pets, toys, transmog and heirlooms), **Known Recipes** and **Owned Decor:** show them normally, mute them or hide them. Hiding known recipes only hides the ones that bind when picked up, so you can still buy the others for someone else.
- **Known Items Last:** move what you have already collected, learned or own as decor to the bottom of the list.
- **Muted Look:** gray, faded or both.
- **Large Purchases:** when to ask before buying: more than a stack, a number of items (100 by default) or a price in gold, both of which you type in, or other currencies.

## Issues

Please use the [issue tracker](https://github.com/glassleo/GoblinVendorShrinker/issues) for bugs, suggestions and feature requests.
