# schema-sensitive-field-exposed (2.15)

Finds code that hands the value of a sensitive field to a log, a text file, a list on the screen or JSON. Which fields are sensitive
is what you said with `repo sensitive` ([[repo-field-marks]]). The rule is **off by default** and silent without a field repository, in
one before schema 15, and for a field without a mark.

```
drag-lint lint-all --db <project.sqlite> --project <App.dproj> --rule schema-sensitive-field-exposed
```

```pascal
Log.Info('patient ' + qryPatient.FieldByName('FULL_NAME').AsString);   // reported: a log
lbNames.Items.Add(qryPatientFULL_NAME.AsString);                       // reported: a list on the screen
Log.Info('patient ' + qryPatient.FieldByName('ID').AsString);          // not marked
Log.Info(Masked(qryPatient.FieldByName('FULL_NAME').AsString));        // changed on the way
```

**The places.**

* a log: `OutputDebugString`, a routine such as `Log`, `WriteLog`, `AddToLog`, `LogError`, and `Info`, `Warn`, `Error`, `Debug`, `Add`,
  `Write` and the like of something whose name ends with `Log` or `Logger`;
* a text file: `TFile.WriteAllText`, `AppendAllText`, `WriteAllLines`, `Write` and `Writeln`;
* a list on the screen: `Add`, `AddObject`, `AddItem`, `Append`, `Insert` of `Items`, `Lines` or `Strings`;
* JSON: `AddPair`, `TJSONString.Create`, `TJSONNumber.Create`.

**What counts.** `FieldByName` and `FindField` of a dataset whose SQL or table the unit states, and persistent fields of a form. The value
must reach the call as it is: `Format`, `+`, `Trim`, a conversion to text and the like keep it. A comparison, `Length` or a function the
rule does not know (a mask, a hash) ends the search.

**What it does not see.** A value that goes through a variable or a property first, objects of generated units, exports of a whole dataset
or grid, and data-aware controls.

Accept one line with a `dl:ok` marker, or a table or column with a `DL_EXCEPTIONS` row of the repository.