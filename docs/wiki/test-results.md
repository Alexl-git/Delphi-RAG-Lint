# test-results

Reads the result file of a test run (DUnitX, NUnit or JUnit XML), matches every test to the `[Test]` methods of the index,
and answers: which tests failed, which are slowest, and which `[Test]` methods no result covers. Nothing is written into
the index.

```
drag-lint import-tests --in <results.xml> [--in <results.xml> ...] --db <file.sqlite> [--json]
drag-lint tests --db <file.sqlite> [--failed] [--slowest <N>] [--not-run] [--fail-on-failed] [--json]
```

Use the index of the TEST project: its closure holds the test classes and the code under test.

## Making the result file

* DUnitX writes NUnit 2 XML (its NUnit logger). NUnit 3 (`test-run`) and JUnit (`testsuites` / `testsuite`) are read as well;
  the root element decides. Any other root element is refused and named.
* The file carries no source file or line for a test. The place comes from the index.

## import-tests

* `--in` may be given more than once: all files are read, and together they make one import.
* A test matches a `[Test]` / `[TestCase]` method when namespace, fixture and method equal unit, class and method of the
  index (case does not matter). `Method(1,2)` and `Method.Case` match the method `Method` and stay separate rows.
* The last import is stored in `<db>.tests.json`; the next import replaces it. One summary line per import (date, counts,
  failed names) is appended to `<db>.tests.jsonl`, the way `metrics --save` keeps its history.
* Tests that match no method are listed. Machine name, user name and working folder of the file are never read, and the
  result file is named by its base name only.
* Exit 0 = imported; 1 = a file could not be written; 2 = usage, a missing file, an unknown root element or an unreadable
  index; 3 = unknown flag.

## tests

* Without options: the counts, then every test with outcome, seconds and `file:line` of its method.
* `--failed`: only failed and errored tests, with their messages.
* `--slowest <N>`: the N slowest tests.
* `--not-run`: the `[Test]` methods of the index that have no result row. This finds the test unit nobody registered,
  which no test report can show. The index is read for this option only.
* `--fail-on-failed`: exit 1 when a test failed or errored (for a build gate).
* `--json`: the same answer as one document (`tests`, `counts`, and `not_run` with `--not-run`).
* Exit 0 = answered; 1 = `--fail-on-failed` and a failure; 2 = usage or no import yet; 3 = unknown flag.