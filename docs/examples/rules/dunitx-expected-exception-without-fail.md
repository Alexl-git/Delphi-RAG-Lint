---
rule: dunitx-expected-exception-without-fail
units: System.SysUtils, DUnitX.TestFramework
---

# dunitx-expected-exception-without-fail

When StrToInt accepts the text one day, no exception comes, and the test is green all the same. WillRaise fails when nothing is raised.

## Wrong

```pascal
type
  [TestFixture]
  TNumberTest = class
  public
    [Test]
    procedure RefusesLetters;
  end;

procedure TNumberTest.RefusesLetters;
begin
  try
    StrToInt('abc');
  except
    on E: EConvertError do
      Assert.IsNotEmpty(E.Message);
  end;
end;
```

## Right

```pascal
type
  [TestFixture]
  TNumberTest = class
  public
    [Test]
    procedure RefusesLetters;
  end;

procedure TNumberTest.RefusesLetters;
begin
  Assert.WillRaise(
    procedure
    begin
      StrToInt('abc');
    end, EConvertError);
end;
```
