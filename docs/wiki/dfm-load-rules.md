# Form files that fail to load (2.7)

A `.dfm` is not checked by the compiler. A wrong line in it is found when the form is created: `TReader` raises
`EReadError` or `EClassNotFound`. Three lint rules report such lines before that.

| Rule | Severity | Default | Error at run time |
|---|---|---|---|
| `dfm-property-not-declared` | warning | **ON** | Property X does not exist |
| `dfm-invalid-property-value` | warning | **OFF** | Invalid property value |
| `dfm-class-not-component` | warning | **OFF** | Class X not found |

They are separate rules so that each can be switched and reviewed on its own; they read the classes in the same way. They
need the project index and the platform library index, and run in `lint-all`:

```
drag-lint lint-all --db demo.sqlite --enable dfm-invalid-property-value,dfm-class-not-component
```

## dfm-property-not-declared

Reports a property that neither the class of the component nor an ancestor declares or streams. Since 2.7 also a property
that is declared, but only in a public, protected or private section: a form streams published properties only.

```
object dxRibbon1: TdxRibbon
  Align = alTop          // public in TControl, published nowhere in the chain
end
```

Silent: one published declaration anywhere in the chain is enough; a name that `DefineProperties` streams, also one a helper composes from a literal (`DefineColorProperty('Color', AFiler, ...)` streams `ColorType`); the unlabelled
first section of a class; a form file whose own class is no component (nobody loads it).

## dfm-invalid-property-value

Reports a value that the type of an enumeration, Boolean or set property does not have, also behind a dotted path
(`Font.Style`), and a number where a name belongs.

```
object Dock1: TdxBarDockControl
  Align = alTop          // the type is TdxBarDockAlign: dalTop
end
```

Silent: a type that is not completely known; an enumeration with assigned values; a type name with two visible meanings
when one of them has the value; names in a unit that calls `AddEnumElementAliases`; properties of collection items, whose
class is not in the form file.

## dfm-class-not-component

Reports an `object` whose class does not descend from `TComponent`, or that no index has although every unit the form uses
is indexed.

Silent: a name given to `RegisterClassAlias`; a type alias; a name that is a component in any indexed unit; a class whose
ancestors are not all known.

## Common to all three

A class whose ancestor chain is not completely known is never judged. The class written after `inherited Name:` can be out
of date, so its values count only when some form creates an object of that name and class. A property or value that
the source declares in a conditional branch the index did not take is not reported. A property or value that the
source declares in a conditional branch the index did not take is not reported.

## Measured

2.7 engine, 2380 form files (four applications, the drag-lint tools, the DevExpress demos, the JVCL examples and the old
JVCL test tree): 32 findings, all true. 27 were confirmed by loading the form, or the property on the same class, with
`TReader`, which raised the error the rule names; the other 5 by reading the source of the class the form uses. The two new
rules are OFF because few different patterns were found.

The DevExpress VCL sources (1500 form files) give no finding from the three rules. A first pass over 228 of them gave
14, all false (`TcxStyle` colour properties built by a helper); they are silent now.
