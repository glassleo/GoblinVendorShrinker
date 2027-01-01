# Goblin Vendor Shrinker

Goblin Vendor Shrinker is a World of Warcraft addon that replaces the vendor window with a compact, scrolling list. It shows one item per line, so there is no paging, and a search box helps you find what you're after on vendors with hundreds of items.

It is inspired by [Gnomish Vendor Shrinker](https://github.com/TekNoLogic/GnomishVendorShrinker) by [Tekkub](https://github.com/tekkub), but is a complete rewrite with its own code.

<img width="421" height="595" alt="A Shrunken Vendor" src="screenshot.png" />

## Buying items

- **Click** to buy an item.
- **Alt-click** to buy a full stack, or as many as a limited-stock vendor has left.
- **Shift-right-click** to choose how many to buy, in a box that shows the total price.
- **Ctrl-click** and **shift-click** work as usual, to preview an item or link it in chat.

Items you can't use are highlighted in red, or in a color you pick in the options. Recipes, mounts, pets, toys, cosmetics and heirlooms you already have, and house decor you own, are faded and grayed out unless you choose otherwise.

## Buying many

The quantity box takes any number you type, even several stacks:

- **+** and **-**, or the arrow keys, go up and down by the vendor's stack size.
- **Stack** adds a stack, or what it takes to fill up one in your bags. Right-click to remove.
- **Max** picks as many as you can afford, carry and get from the vendor.
- Large purchases are confirmed first. You can choose what counts as large in the options.

## Searching

Type part of an item's name or type, or use one of these:

| Search | Finds |
| --- | --- |
| `n:cloth` | items with "cloth" in the name |
| `t:mail` | items of a type, subtype or slot |
| `q=epic`, `q>=3` | items by quality |
| `ilvl>600` | items by item level |
| `boe`, `bop`, `bou`, `boa`, `quest` | items by how they bind, and quest items |
| `tt:mount` | items with this text in their tooltip |
| `s:tank` | items in one of your equipment sets |

Combine them with `&` (both), `|` (either) and `!` (not).

## Sorting

The button right of the class filter sorts the vendor by name, price, item quality or usable items first.

## EllesmereUI

With EllesmereUI enabled, the vendor window takes its look. In its Blizzard window style, and without it, the window keeps the game's frame, with the dark background of the currency tab.

## Options

You can find these under **Options > AddOns > Goblin Vendor Shrinker**, or by typing `/gvs`:

- **Size:** small, medium or large rows.
- **Money Format:** coin icons, coins without the copper from 1 gold and the silver from 100 gold, or one of two compact text formats.
- **Large Numbers:** separate thousands with a comma or a space.
- **Unavailable Items:** the highlight color for items you can't use.
- **Cosmetics and Heirlooms** (mounts, pets, toys, transmog and heirlooms), **Known Recipes** and **Owned Decor:** show them normally, gray them out or hide them. Hiding known recipes only hides the ones that bind when picked up, so you can still buy the others for someone else.
- **Grayed Out Look:** gray, faded or both.
- **Large Purchases:** when to ask before buying: more than a stack, a number of items (100 by default) or a price in gold, both of which you type in, or other currencies.

## Issues

Please use the [issue tracker](https://github.com/glassleo/GoblinVendorShrinker/issues) for bugs, suggestions and feature requests.
