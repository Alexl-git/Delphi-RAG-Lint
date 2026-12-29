# Typed text in an SQL or filter text

`typed-text-in-sql-literal` finds the place where the text of an edit control stands between quotes that the program writes itself:

```pascal
Query1.SQL.Text := 'SELECT * FROM CUSTOMER WHERE NAME = ''' + edtName.Text + '''';
Table1.Filter := Format('CITY = ''%s''', [edtCity.Text]);
```

Type O'Brien into the field. The apostrophe ends the value in the middle of the name, and the statement or the filter raises an error. No attacker is needed for that, only a customer with that name. A text made for the purpose can also change what the statement does (CWE-89).

The rule is OFF. Switch it on for a program that searches or saves what a user types:

```
drag-lint lint-all --db App.sqlite --rule typed-text-in-sql-literal
drag-lint lint CustomerForm.pas --rule typed-text-in-sql-literal
```

The second line needs no index. The rule reads the unit and its form file, so it works for a project of Delphi 5 as well.

## The way out

| Component | In the text | In the code |
|---|---|---|
| BDE `TQuery` | `WHERE NAME = :NAME` | `Query1.ParamByName('NAME').AsString := edtName.Text;` |
| FireDAC `TFDQuery` | `WHERE NAME = :NAME` | `FDQuery1.ParamByName('NAME').AsString := edtName.Text;` |
| ADO `TADOQuery` | `WHERE NAME = :NAME` | `ADOQuery1.Parameters.ParamByName('NAME').Value := edtName.Text;` |
| `Filter` of any dataset | no parameters | `Table1.Filter := 'NAME = ' + QuotedStr(edtName.Text);` |

For `LIKE` the wildcards go into the value: `AsString := '%' + edtName.Text + '%'`. The message shows the line for the component it found, with your names in it. When the component is not known it shows both forms.

## What it reports

* An edit, a memo, a combo box the user can type into, or `InputBox` and `InputQuery`, directly or inside `Trim`, `UpperCase` and the like.
* The value in a sum, in `Format` with `%s` or `%1:s`, with `#39`, `Chr(39)` or double quotes.
* The value after a comparison, `LIKE`, `STARTING WITH`, `CONTAINING`, `BETWEEN`, in `IN (..)` and in `VALUES (..)`.
* A text that goes to `SQL`, `CommandText`, `Filter` or `ServerFilter`, or to a routine that runs a statement. It may go through a variable, a field another routine fills, a parameter, or the result of a function of the unit.

One statement gives one finding, also when it holds several values.

## What it leaves alone

* `QuotedStr`, doubled quotes, and a parameter.
* A list the user only picks from, a mask, `NumbersOnly`, `ReadOnly`, and an `OnKeyPress` that lets only some characters in.
* A text that the same routine converts to a number or a date.
* A whole statement typed by the user, as in an SQL tool, and a table or column name: neither can be a parameter.
* A control made in code, and a control whose class it does not know. This is a gap: such a place can be as wrong as the others.

## Beside the older rules

| Rule | Looks at |
|---|---|
| `sql-injection-concat` | any variable in the sum for an SQL text |
| `sql-injection-format` | any `%s` in a value position of an SQL text |
| `taint-sql-injection` | values from outside on their way through several units; needs an index |
| `typed-text-in-sql-literal` | only what a user types, only between quotes, and also filters |

One place gives one message. When `typed-text-in-sql-literal` is on and reports a line, the other three stay silent on that line.

## How often it was right

28 code bases gave 62 findings. All were read, and all are right: an apostrophe in the field raises an error. They come from 8 routines of two programs, and several are copies of the same place in another version. That is too few to switch the rule on for everybody.