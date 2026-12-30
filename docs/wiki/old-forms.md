# Old borders, and one font for the whole project

Since 2.13. Two lint rules for the work on old forms. Both are **OFF by default** and change nothing.

| Rule | Severity | Reports |
|---|---|---|
| `dfm-old-bevel` | hint | a control with the raised or lowered 3D border of old Windows (`lint-all` only) |
| `font-not-allowed` | warning | a font that is not in your list `allowed_fonts`, in forms and in code |

```
drag-lint lint-all --db App.sqlite --rule dfm-old-bevel
drag-lint lint-all --db App.sqlite --enable dfm-old-bevel,font-not-allowed
```

## dfm-old-bevel

A panel you drop on a form is raised. The form file does not say so, because `bvRaised` is the default of the class, and a search for `BevelOuter`
does not find it. The rule reads the default from the class:

```
MainForm.dfm:12: ButtonPanel (TPanel) has the 3D border of old Windows: the form does not set BevelOuter, and bvRaised is the default of the class.
BevelOuter = bvNone removes it.
```

| Control | A finding when |
|---|---|
| `TBevel`, `TdxBevel`, `TRzBevel` | always; not for a shape that draws nothing (`bsSpacer`) |
| `TPanel` and other panels | `BevelOuter` or `BevelInner` is `bvRaised` or `bvLowered`, or `BevelKind` is `bkTile` or `bkSoft` |
| Raize panels | `BorderOuter` or `BorderInner` is not `fsNone` |
| any other control with `BevelKind` | `BevelKind` is `bkTile` or `bkSoft`, and an edge is drawn |

Your own classes that descend from these count too, with the default they set themselves.

**No finding when the border is not known:** the class, or an ancestor, is in no index; the constructor gives another value than the `default` clause
says; the class paints itself without `inherited`; the unit of the form sets the property. So the platform library must be indexed, or every
`TPanel` is unknown. A value that code sets through `with` or in a loop over all components is not seen.

**Forms that inherit, and frames:** a control is reported in the form it comes from. The inherited form gets a finding only for a border it sets itself.

Before you delete a bevel, ask who names it: `drag-lint usages --name Bevel1`. See [components named in a string](component-names).

## font-not-allowed

Name the fonts of your project in `drag-lint-lint.json`:

```json
{
  "allowed_fonts": ["Inter Variable Text", "Segoe Fluent Icons"]
}
```

A string is enough for one font, and a `*` at the end is any rest. **Without this list the rule reports nothing.** It is the same list that the
[font rules](font-rules) use.

A font is reported where it is **set**. A control that takes the font of its parent (`ParentFont`) sets none, so one wrong font on a form is one
finding, at the form, not one for each label. The same holds for a form that inherits from another one.

In code, `Label1.Font.Name := 'Tahoma'` is reported, also with the name in a constant. A constant of another unit needs the index.

Not reported: a name that only the running program knows, the font that Windows gives a form with `ParentFont`, the font that a
font dialog shows first, and the cells of an Excel or Word document. A font for icons is a font too: add it to the list.

[font-replace](font-replace) changes a font in the whole project, with a preview.
