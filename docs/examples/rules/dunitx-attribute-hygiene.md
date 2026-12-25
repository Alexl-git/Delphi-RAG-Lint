---
rule: dunitx-attribute-hygiene
units: DUnitX.TestFramework
scope: project
---

# dunitx-attribute-hygiene

The test is switched off, and nobody knows why or until when. After a year it is still off, and the code it tested is broken.

## Wrong

```pascal
type
  [TestFixture]
  TTaxTest = class
  public
    [Test]
    [Ignore]
    procedure RoundsUp;
  end;

procedure TTaxTest.RoundsUp;
begin
  Assert.AreEqual(2, Round(1.6));
end;
```

## Right

```pascal
type
  [TestFixture]
  TTaxTest = class
  public
    [Test]
    [Ignore('waits for the new tax table of January')]
    procedure RoundsUp;
  end;

procedure TTaxTest.RoundsUp;
begin
  Assert.AreEqual(2, Round(1.6));
end;
```
