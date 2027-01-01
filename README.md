# Goblin Vendor Shrinker

Goblin Vendor Shrinker is a World of Warcraft addon that replaces the vendor window with a compact, scrolling list. It shows one item per line, so there is no paging, and a search box helps you find what you're after on vendors with hundreds of items.

It is inspired by [Gnomish Vendor Shrinker](https://github.com/TekNoLogic/GnomishVendorShrinker) by [Tekkub](https://github.com/tekkub), but is a complete rewrite with its own code.

<img width="421" height="595" alt="A Shrunken Vendor" src="screenshot.png" />

## Buying items

- **Click** to buy an item.
- **Alt-click** to buy a full stack, or as many as a limited-stock vendor has left.
- **Shift-right-click**, or click the arrow button next to the price, to choose how many to buy.
- **Ctrl-click** and **shift-click** work as usual, to preview an item or link it in chat.

Items you can't use are highlighted in red, or in a color you pick in the options. Recipes, mounts, pets, toys, cosmetics and heirlooms you already have are grayed out.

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

## Options

You can find these under **Options > AddOns > Goblin Vendor Shrinker**:

- **Size:** small, medium or large rows.
- **Money format:** coin icons, coins without the copper from 1 gold and the silver from 100 gold, or one of two compact text formats.
- **Large numbers:** separate thousands with a comma or a space.
- **Unavailable items:** the highlight color for items you can't use.
- **Gray out learned items:** turn off the gray names and icons for items you already have.
- **Stack splitting:** use the arrow button, shift-right-click, or both.

## Issues

Please use the [issue tracker](https://github.com/glassleo/GoblinVendorShrinker/issues) for bugs, suggestions and feature requests.
