# Text tables and plurals

[Engine](../engine/words.blood) · [Example](../examples/consumer/wordcheck/main.blood) · [Table](../examples/consumer/wordcheck/table.json) · [Check](../bench/words.blood)

"1 coins" is wrong in English, and Russian needs a third form for 5. `rakt.words` picks the right sentence for a number, puts names and numbers into it, and lists what a table still lacks.

## Write a table

A `Row` has a key, a language, a form and a text. Use `Fixed` for a sentence without a count, and one row per plural form otherwise. A key is one or the other, and the source language decides which:

```json
{"key":"chest.coins","language":"en","form":"One","text":"{place}: {count} coin"}
{"key":"chest.coins","language":"en","form":"Other","text":"{place}: {count} coins"}
```

| Language | Forms that whole numbers need |
| --- | --- |
| English `en`, German `de`, Hindi `hi` | One, Other |
| French `fr` | One, Many (1,000,000 and other whole millions), Other |
| Russian `ru`, Polish `pl` | One, Few, Many |
| Arabic `ar` | Zero, One, Two, Few, Many, Other |
| Japanese `ja` | Other |

A form is a group of numbers, not a number. Hindi and French use One for 0 as well, and Russian uses it for 21. Any other code is refused, also `en-US`, because guessing would show wrong sentences.

Names in braces are lowercase letters, digits and `_`, and start with a letter. Write `{{` and `}}` for literal braces.

## Show a sentence

```blood
let table = rakt.words.book(move rows)?
let text = rakt.words.counted(table,"chest.coins","ru","en",21,[.{name:"place",text:"Mill"}])?
```

1. `book` checks keys, languages and sizes once, when the table loads. It does not look for broken braces. Run `check` for that before you ship.
2. `counted` picks the form and fills `{count}`. `plain` is for `Fixed` rows.
3. If the language has no text for this number, the fallback language is used, with its own plural rule.
4. `fill` works on any single text.

A request fails with a `Refusal`. `why` is the reason and `at` the place: a byte in the text for faults of the text, and the index of the value for faults of a value. A name without a value, a value without a name, a value given twice and broken braces are all refused, also when the fallback has a good text. Braces inside a value are shown as they are.

## Find what is missing

`check` takes the table, the source language, the languages that ship and the keys the game uses. The source must be one of those languages.

| Finding | Meaning |
| --- | --- |
| `Missing` | A used key has no text in a language that ships |
| `MissingForm` | A plural form is absent |
| `Unused` | The game never uses the key, the language does not ship, or the form does not belong to the key |
| `Duplicate` | A second row for the same key, language and form. The first one is shown. |
| `Differs` | The names are not those of the source sentences, or a plural sentence lacks `{count}` |
| `Malformed` | Broken braces or a bad name |

Texts with only spaces or marks without a width count as missing. If the source sentences are incomplete, translations are checked only for `{count}`. A plural sentence may leave out `{count}` only where its form means a single number, such as One in English or Two in Arabic. This also holds for the source language. An unused key is reported once and not looked into.

Tables that follow CLDR also have Other in Russian and Polish, for decimals. It is allowed and never shown.

## Check it

The **Plurals and text tables** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run wordcheck.main --release
blood run wordcheck.main --release -- show
```

The second command prints all 232 sentences.

| Measured | Result |
| --- | ---: |
| Plural forms that match CLDR 49.1.0 | 26,552 of 26,552 |
| The same with the English rule for every language | 9,768 wrong |
| Sentences that match | 232 of 232 |
| Findings in the clean table | 0 |
| Findings for 9 planted faults, and other findings | 16 of 16, and 0 |
| One sentence, p95 | 0.4 µs |
| Loading and checking 32,760 rows | 4 and 10 ms |

The counts are 0 to 2,000, numbers around every power of ten, whole millions, 500 random ones and the 31 largest that fit in 64 bits. A script outside the repository read the rule text of CLDR and wrote the reference. It agreed with all 258 whole-number samples in CLDR, and with ICU 78.3 for every count up to 2⁵³. Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

| Input | Most |
| --- | ---: |
| Rows, and bytes in all of them | 32,768 and 8 MB |
| Bytes in a key, a text and a value | 128, 4,096 and 1,024 |
| Named places in a text, and values | 16 |
| Bytes in a name | 32 |
| Used keys | 8,192 |

- Eight languages and whole numbers only. There are no decimals, ordinals such as "3rd", ranges, gender or dates.
- Numbers use the digits 0 to 9 without separators.
- Native speakers have not reviewed the example's sentences.
- A value in the other writing direction gets no isolation marks. [Text layout](menus.md) then orders the whole line.
- A table can hold more keys than one report accepts. Split the keys over several tables then.
- The report does not measure whether a text fits its place.
- `rakt.ui.label` and its tables are unchanged.
