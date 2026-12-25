---
rule: dunitx-test-without-assert
units: DUnitX.TestFramework
---

# dunitx-test-without-assert

The test is green whatever the function returns. It shows only that nothing crashed.

## Wrong

```pascal
type
  [TestFixture]
  TRoundTest = class
  public
    [Test]
    procedure RoundsUp;
  end;

procedure PrintNumber(ANumber: Integer);
begin
  Writeln(ANumber);
end;

procedure TRoundTest.RoundsUp;
begin
  PrintNumber(Round(1.6));
end;
```

## Right

```pascal
type
  [TestFixture]
  TRoundTest = class
  public
    [Test]
    procedure RoundsUp;
  end;

procedure TRoundTest.RoundsUp;
begin
  Assert.AreEqual(2, Round(1.6));
end;
```
