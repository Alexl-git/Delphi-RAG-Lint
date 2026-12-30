# The faults of OrderDesk (version `before`)

Every finding of `lint-all` with the default rules is in the first table, one row per finding.
`after` has no findings. Lines are lines of the files in `before`.
"--fix" says whether `lint-all --fix --apply` repairs that finding by itself (only certain repairs are written).
Pictures are made for the articles; they are not part of the repository.

## Found with the default rules

| No | Fault | File | Line | Rule | --fix | Picture |
|---|---|---|---|---|---|---|
| 3 | The menu item Reports / Print does nothing | uMainForm.pas | 41 | command-does-nothing | no | form-main-before |
| 4 | The menu item Help / How to use (F1) does nothing | uMainForm.pas | 45 | command-does-nothing | no | form-main-before |
| 5 | The button Print does nothing | uMainForm.pas | 52 | command-does-nothing | no | form-main-before |
| 6 | The quick order window is in the program and nobody opens it | uQuickOrderForm.pas | 1 | unit-used-by-no-unit | no | form-quickorder |
| 7 | Vcl.Printers is used and not needed (the printing never came) | uMainForm.pas | 98 | unused-unit-in-uses | yes | units-before |
| 8 | Vcl.Controls is used and not needed | uReportForm.pas | 9 | unused-unit-in-uses | yes | - |
| 9 | A function nothing calls | uReport.pas | 51 | unused-global | no | callgraph-before (not in it) |
| 11 | A field of the order dialog nothing uses | uOrderForm.pas | 40 | unused-private-member | yes | - |
| 12 | The time of the last save is kept and never read | uStore.pas | 27 | field-written-never-read | no | - |
| 13 | A variable that is never used | uReport.pas | 60 | unused-local | yes | - |
| 14 | The Cancel button of the settings reaches past the edge | uSettingsForm.dfm | 69 | dfm-control-outside-parent | no | form-settings-before |
| 15 | The total of an order lies under a button | uOrderForm.dfm | 52 | dfm-label-overlap | no | form-order-before |
| 16 | The report text does not grow with its window | uReportForm.dfm | 15 | dfm-resize-leaves-empty | no | form-report-before |
| 17 | Esc does not close the order dialog | uOrderForm.dfm | 156 | dfm-dialog-no-escape | no | form-order-before |
| 18 | Two items of the File menu answer to Alt+S | uMainForm.dfm | 135 | dfm-conflicting-accelerator | no | form-main-before |
| 19 | Enter confirms the deletion of an order | uMainForm.pas | 329 | msg-destructive-default | no | - |
| 20 | The report lines leak when there are no orders | uMainForm.pas | 347 | unprotected-object-free | no (offered, not certain) | callgraph-before |
| 21 | The export list leaks when saving fails | uExport.pas | 48 | unprotected-object-free | no (offered, not certain) | - |
| 22 | A list of open orders is never freed | uReport.pas | 73 | object-leak | no | callgraph-before |
| 23 | A broken settings file is ignored in silence | uSettings.pas | 75 | try-except-swallowed | no | - |
| 24 | The SQL script is glued from customer names | uExport.pas | 30 | sql-injection-concat | no | - |
| 25 | A comparison with True | uReport.pas | 64 | boolean-comparison-true | yes | - |
| 26 | if / else that only returns True or False | uReport.pas | 45 | boolean-result-returned-directly | yes | - |
| 27 | Format that formats nothing | uCustomers.pas | 50 | useless-format | no | - |
| 28 | A second semicolon | uStore.pas | 244 | superfluous-semicolon | yes | - |

## Rules that are off by default

These faults are in the program too. Their rules are off by default; switch them on with
`lint-all --db <db> --enable dfm-text-cut,dfm-control-overlap,input-text-not-checked,form-no-ui-path,circular-uses,cycle-participant-unit,unused-public-symbol`.

| No | Fault | File | Line | Rule | --fix | Picture |
|---|---|---|---|---|---|---|
| 29 | The label "Credit limit (EUR)" is cut off | uCustomerForm.dfm | 45 | dfm-text-cut | no | form-customer-before |
| 30 | Two buttons of the main window overlap | uMainForm.dfm | 40 | dfm-control-overlap | no | form-main-before |
| 31 | Quantity and price are converted unchecked | uOrderForm.pas | 117 | input-text-not-checked | no | form-order-before |
| 6 | No click path leads to the quick order window | uQuickOrderForm.pas | 13 | form-no-ui-path | no | form-quickorder |
| 1 | Three units use each other in a circle | uCustomers.pas | 45 | circular-uses | no (`cycles --fix`) | circles-before, units-before |
| 1 | the same circle, seen from uCustomers | uCustomers.pas | 1 | cycle-participant-unit | no (`cycles --fix`) | circles-before |
| 1 | the same circle, seen from uOrders | uOrders.pas | 1 | cycle-participant-unit | no (`cycles --fix`) | circles-before |
| 1 | the same circle, seen from uPricing | uPricing.pas | 1 | cycle-participant-unit | no (`cycles --fix`) | circles-before |
| 2 | Settings and store use each other | uSettings.pas | 39 | circular-uses | no (`cycles --fix`) | circles-before, units-before |
| 2 | the same circle, seen from uSettings | uSettings.pas | 1 | cycle-participant-unit | no (`cycles --fix`) | circles-before |
| 2 | the same circle, seen from uStore | uStore.pas | 1 | cycle-participant-unit | no (`cycles --fix`) | circles-before |
| 10 | A public function nothing calls | uPricing.pas | 32 | unused-public-symbol | no | callgraph-before (not in it) |

## Flows that are worth a picture (no fault)

* A change of the data posts `WM_STORE_CHANGED`; `TfrmMain.WMStoreChanged` refreshes the lists
  (`callers-changed-before`: who changes the data).
* `TfrmMain.tmrAutoSaveTimer` saves every few minutes when something changed.
* Report button down to the price rules: `callgraph-before`, `callgraph-after`.
