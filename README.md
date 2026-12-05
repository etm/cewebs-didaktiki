# CEWebS Didaktiki

A wiki: pages that can be edited by everybody, with discussions and attached files.

```sh
cewebs-didaktiki new didaktiki       # scaffold a server
didaktiki/didaktiki start            # port 9023
cewebs-aman service aman didaktiki   # the AMan in the directory aman offers the wiki
```

See the README of `cewebs-transformationengine` for how all parts of CEWebS work together.

Every new wiki starts with two pages, copied from `server/data/Default/Data`: **Help**, the markup reference below, and **Formulas**, which shows the supported formula commands.

## Markup

Διδακτικη implements a WIKI as a CEWebS (Cooperative Environment Web Service). The markup of **Διδακτικη** is similar to [MediaWiki](http://de.wikipedia.org), but differs in some nuances from MediaWiki.

### Paragraphs

Every new line (CR/LF) starts a new paragraph. So to write a paragraph, start a new line, write the whole content, and let the browser wrap the lines.
For more space between two paragraphs, insert an empty line. It must not contain a space, otherwise an empty box is created.

### Boxes

```
 This box is created simply by starting the line with a blank (space).
```

### Links

Making links to other locations on the web works by inserting

```
[http://www.ruby-lang.org|description]
```

mailto: links work by inserting

```
[mailto:et@cewebs.org|description]
```

Creating new WIKI-keywords (new documents in the WIKI) is as simple as writing

```
[[keyword]]
```

The resulting link is red when the linked document does not already exists. It turns to blue when content is added.

Making internal links (referencing WIKI-keywords) works similar to creating

```
[[keyword|description]]
[[keyword#section_1|description]]
```

The keyword is the name of the existing WIKI-site. The section_? (anchor) is optional and the digit ? to refer a certain caption is the number of the heading within this document.

Example: on the Help page, heading "Links" has the number 3, because we start counting from 0. An internal link to it looks like:

```
[[Help#section_3|Links]]
```

### Headings

Headings work as expected:

```
== heading
=== sub-heading
==== sub-sub-heading
```

### Other basics

| Markup | Meaning |
|---|---|
| `/*WIKI syntax expression*/` | A comment. The expression inside is not processed by the WIKI markup parser. |
| `/**Invisible Comment**/` | A comment. This comment can only be seen by screen readers or when editing the page. |
| `// invisible comment which needs no white space` | |
| `''emphasis''` | Two single quotes. Tells the parser to print the content in *italic letters*. |
| `'''strong'''` | Three single quotes. Tells the parser to print the content in **bold letters**. |
| `___underline___` | Three underscores. Tells the parser to print the content in <u>underline letters</u>. |
| `---strike through---` | Three dashes. Tells the parser to print the content in ~~strike through~~. |
| `%%monospaced%%` | to print text `monospaced` (typewriter). |
| `!!annotation!!` | This element is excluded from export. With this element the users can put comments in the text, to further ease collaboration. This should not be used as versioning instrument. |

A difference to MediaWiki markup is introduced by making it possible to create indented text blocks. This is especially useful when one has to add long quotes to his documents. An indented paragraph is denoted by two leading **>** characters (`>>`).

Newlines are handled differently like they are handled in MediaWiki. Every newline has an impact on the result. To create a paragraph one can enter two newlines. More than two lines create a bigger space (although this space is not growing with more then three newlines).

### Lists

Lists basically work like in MediaWiki with the exception that a newline is possible. A list is terminated when two newlines (a paragraph) occur.

| Markup | Meaning |
|---|---|
| `* a star` | A star at the beginning of a line starts a normal bullet-list. The list continues until a paragraph or a heading is found. |
| `** two stars` | Two stars at the beginning of a line start a sub-list. It can only exist inside a bullet-list or numbered list. |
| `*** three stars` | Three stars at the beginning of a line start a sub-sub-list. It can only exist inside a bullet-sub-list or numbered sub-list. |
| `# a hash` | A hash symbol at the beginning of a line starts a numbered list. The list continues until a paragraph or a heading is found. |
| `## two hashes` | Two hash symbols at the beginning of a line start a numbered sub-list. It can only exist inside a bullet-list or numbered list. |
| `### three hashes` | Three hash symbols at the beginning of a line start a numbered sub-sub-list. It can only exist inside a bullet-sub-list or numbered sub-list. |

As already obvious these two list types can also be interspersed. The last list type is a definition-list. It is used by writing

```
;definition: description
```

starting at the beginning of a line. This type comes in very handy when defining concepts or terms.

Example for a bullet-list:

```
* A: Something sub-bullets have to be added:
** Sub 1
More stuff in Sub one
** Sub 1
~ A: continued
More A: stuff
* B: More stuff
```

To realize the *A: continued* which is obviously not possible with only the star syntax, we added **~** as a way to terminate sub-bullet-lists.

#### Continuing a numbered list

To continue a numbered list write a hash symbol at the beginning of a line followed by the keyword "counter:" and the number of the next bullet point.

```
#counter: 3 /* causes starting the numbered list with bullet point number three */
```

This is useful if you would like to insert a picture within a bullet point - what terminates the list automatically, because it indicates a paragraph.

Examples:

```
Starting a new list, because a paragraph follows point two...
# point one
# point two

# point next
# point after the next

Continuing the previous list by using the defined syntax...
# point one
# point two

#counter: 3
# point next
# point after the next
```

### Literature references

A custom addition that to my best of knowledge only exist in Διδακτικη are the literature references. They are inspired by the way LaTeX handles them. A reference can be placed on an arbitrary page in the WIKI, by using the

```
[ref:identifier] reference text
```

syntax (starting in a new line). This reference can than be cited everywhere in the WIKI by using

```
[cite:identifier]
```

The export-system also assists this system by collecting the references from the whole WIKI and appending it to the exported document. So its wise to put all references to a central document that is not included in the export.

### Images

Inserting images is modelled after adding attachments to an email. Images can be added to a document and then be used. Images from other documents are not (!) usable- Adding the images to the document is as easy as uploading them. When uploading a size restriction can also be applied. If an image exceeds this size, it is resized to meet the restriction. This is also useful for vector graphic images, as they often do not contain size information. By using [ImageMagick](http://www.imagemagick.org) it is possible to throw over 90 major formats at the system. Images can be used inside the page by writing

```
[image:name|description]
```

#### Referencing

Every image on the page can then be referenced inside the text by using

```
[fig:name]
```

Both, cites and references to images are clickable. For images the page scrolls to the image, for references one jumps to the page with the reference.

#### Alignment

By default images are displayed centred. To change the position you have the following possibilities:

```
[image-left:picture.png|description] // image = left, text = below the image
[image-float-left:picture.png|description] // image = left, text = right next to the image
[image-float-right:picture.png|description] // image = right, text = left next to the image
```

### Tables

Tables also differ from MediaWiki. A table is created by starting a line with **"|| "**. At the end of each row the user has to put also a **"||"**. Each row can span multiple lines in the input box. Each cell has to be separated by another **" || "**. By default the text is aligned left. This can be changed by using **"c"**, **"l"** or **"r"** directly after **"||"**. With the modifier **"h"** you can define a header line.
For example:

```
||h Name   ||hc Age ||h Sex    ||
||  Jürgen ||c  29  ||  male   ||
||  Axel   ||c  27  ||  male   ||
||  Monika ||c  22  ||  female ||
```

Furthermore the following vertical alignements inside cells are possible:

```
VT vertical top
VB vertical bottom
VC vertical center
V_ vertical baseline
```

If you write

```
NW no whitespace wrapping
```

lines are not wrapped when spaces are in a cell. This is an advantage when setting math formulas within cells.

For normal cells you can also use the modifiers **"G"** (Good), **"B"** (Bad) and **"N"** (Neutral). A table that contains a list (and a description that can be referenced with `[tab:table1]`) can be created like this:

```
||-
* Test 1
* Test 2
||B Hello ||
[border][table1:Table Description]
```

#### Color

| Modifier | Comment |
|---|---|
| `G` | Good |
| `B` | Bad |
| `N` | Neutral |
| `CA` | Color A |
| `CB` | Color B |
| `CC` | Color C |
| `CD` | Color D |
| `CE` | Color E |
| `CF` | Color F |

#### Dark Borders

| Dark Border | Comment |
|---|---|
| `BO` | All sides |
| `BL` | Left |
| `BR` | Right |
| `BT` | Top |
| `BB` | Bottom |

#### Column width

```
||hS Small ||hM Medium ||hL Large ||hXL X-Large ||hXXL XX-Large||
```

#### Multi-Column

```
||c2 two columns || second column? ||
|| 1 || 2 || 3 ||
[border]
```

#### Multi-Row

```
||r2 two rows || 2 || 3 ||
|| 1 || 2 || 3 ||
[border]
```

```
|| 1 ||r2 X || 3 ||
|| 1 || 2 || 3 ||
[border]
```

```
|| 1 ||r4 X || 3 ||
|| 1 || 2 || 3 ||
|| 1 || 2 || 3 ||
|| 1 || 2 || 3 ||
|| 1 || 2 || 3 ||
[border]
```

#### Alignment

Tables are displayed centred by default, when they have a description. Otherwise you can use the markup `[center]` (combined with the markup `[border]` or alone) to change the position from left hand side to the middle.

```
|| content ||
[table1:Table Description]

|| content ||
[border][center]
```

### Monospaced Text

There is also the ability to add text that is printed in monospaced letters. This is especially useful when one wants to add source code to a document. Every line with a space as the first letter is printed monospaced, multiple successive lines following this rule are interpreted as block. Example:

```
 people.each do |person|
   puts person + ' has an IQ of ' + rand(200)
 end
```

### Mathematical Formulas

Διδακτικη has support for mathematical formulas through LaTeX syntax. They are turned into MathML by [Temml](https://temml.org) in the browser, all current browsers display MathML. The page Formulas, in every new wiki, shows the supported commands. There is support for both, inline (denoted by `$`)

```
Use a formula ($R_{2}=(\left\lbrace A,B,C,D,E,F,G \right\rbrace, F_{2})$) inside a sentence.
```

and block formulas (denoted by `\[` and `\]`) put on a single line

```
\[\sum_{n=1}^\infty \frac{1}{n} = \infty\]
```

It is also possible to reference block formulas by giving them a label, like in the following example:

```
\[my sum:\sum_{n=1}^\infty \frac{1}{n} = \infty\]
```

You can now reference it in the text by writing

```
Yada yada [formula:my sum] yada shebang.
```

Without JavaScript the formulas are shown as their LaTeX code.

[Temml](https://temml.org) is written by Ron Kok and published under the MIT license ([source code](https://github.com/ronkok/Temml)). It started as a fork of [KaTeX](https://katex.org). The engine ships an unchanged copy (version 0.14.0) in `static/js/temml/`, together with its license.

How it works: redel puts every formula, with its delimiters, into a `<span class="formula">`. The engine (`static/js/engine.js`) loads Temml only for pages that contain one, and replaces the TeX with MathML. Browsers without MathML keep the TeX.

### Table of Contents

On every Page you can insert a table of contents for inter-page navigation. You can jump to all headings.

```
[toc]
```

or

```
[table of contents]
```

### Compartments

First of all the corresponding Διδακτικη wiki-service on the *admin* page has to be configured (only *managers* may do this) to allow *group*, *team* or *person* oriented wikis.
There are three values for each type: **no**, **public** and **private**.

* **no**: no wikis for either groups, teams or persons.
* **public**: wikis are public readable, only the owner(s) (*group*, *team* or *person*) are able to edit the corresponding pages.
* **private**: only the owner(s) are able to read and edit the corresponding wiki.

Afterwards you may insert the following compartment commands on every page of your Διδακτικη:

```
[user-compartments] all persons
[user-compartments:g1] all persons in group 1
[team-compartments] every group and every team
[team-compartments:g1] every team of group 1
[group-compartments]
```

A must: if there is more than one possible group, the group has to be specified in team compartments.
Exception: admins are not included.

### Print/Export

You can establish an HTML version of particular CEWebS pages. List all pages you want to include in the HTML version and add

```
[export-html-index:/CEWebS/static/styles/content.css]
```

Example:

```
[export-html-index:/CEWebS/static/styles/content.css]
[[Course Goals]]
[[Course Schedule]]
```

The parameter has to be a link to a css that will be included in the resulting page. To export the current page you can write:

```
[export-html:/CEWebS/static/styles/content.css]
```

A second export format is LaTeX. The result is a ZIP File with all included pages as individual .tex documents plus an Image directory. The syntax is consistent with the HTML export:

* `[export-latex-index]` for exporting all sub-pages.
* `[export-latex]` for exporting the current page.

## License

GPL-3.0-or-later, see LICENSE.GPL.
