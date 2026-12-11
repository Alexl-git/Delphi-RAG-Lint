unit DLT.T1682.InsertAfterUses;

/// <summary>Guard (1.68.3 FIN-HANG, docs\INBOX-t4e10-hang.md): the t4e10 hang was heap corruption, not a child or gate wait. DLT.T4e10.V166OrmT2A.InsertAfterUses called pText.Insert on its CONST parameter; TStringHelper.Insert runs System.Insert on Self, so it reallocated the caller's string buffer in place behind the caller's back (the caller kept a dangling pointer, later freed it twice). That corrupted the RTL medium-block free lists, a later GetMem raised an access violation INSIDE the memory manager with its medium-block lock held, the fixture's except swallowed it, and the next medium FreeMem spun for ever in System.LockMediumBlocks (Sleep loop, 0 CPU, no child).</summary>
/// <remarks>Tests: I1 two calls leave the caller's string untouched (same buffer, length, refcount and text) and return the right text, I2 a text without a uses line comes back as is (positive control of the no-match branch). Run under a hard timeout: before the fix I1 fails (or the run dies in the memory manager). Category t1682.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>InsertAfterUses never touches the caller's string.</summary>
  [TestFixture]
  [Category('t1682')]
  TDLT1682InsertAfterUsesTest = class
  public
    /// <summary>Two inserts into one heap string: the source keeps buffer, length, refcount and text.</summary>
    [Test] procedure I1_SourceUntouchedAfterTwoInserts;
    /// <summary>No uses line: the text comes back unchanged and the source is untouched.</summary>
    [Test] procedure I2_NoUsesLineReturnsText;
  end;

implementation

uses
  System.SysUtils,
  DLT.T4e10.V166OrmT2A;

const
  BODY_CHARS = 20000; { a medium block: the RTL grows it in place, the case that left the caller dangling }
  CALLS = 2;
  LINE = '  //X,';

function MakeSource(pWithUses: Boolean): string;
begin
  Result:= StringOfChar('x', BODY_CHARS) + (if pWithUses then #13#10'uses'#13#10'  A;'#13#10 else #13#10);
  UniqueString(Result);
end;

procedure TDLT1682InsertAfterUsesTest.I1_SourceUntouchedAfterTwoInserts;
var
  Src: string;
begin
  Src:= MakeSource(True);
  var Want: string:= Copy(Src, 1, MaxInt);
  UniqueString(Want);
  var Buf: Pointer:= Pointer(Src);
  var Len: Integer:= Length(Src);
  var Expected: string:= StringOfChar('x', BODY_CHARS) + #13#10'uses'#13#10 + LINE + #13#10'  A;'#13#10;
  for var I: Integer:= 1 to CALLS do
  begin
    var R: string:= InsertAfterUses(Src, LINE);
    Assert.AreEqual(Expected, R, 'call ' + I.ToString + ' result');
    Assert.AreEqual(Len, Length(Src), 'call ' + I.ToString + ': the source length changed');
    Assert.IsTrue(Pointer(Src) = Buf, 'call ' + I.ToString + ': the source buffer moved');
    Assert.AreEqual(1, StringRefCount(Src), 'call ' + I.ToString + ': the source refcount changed');
    Assert.IsTrue(Src = Want, 'call ' + I.ToString + ': the source text changed');
  end;
end;

procedure TDLT1682InsertAfterUsesTest.I2_NoUsesLineReturnsText;
var
  Src: string;
begin
  Src:= MakeSource(False);
  var Len: Integer:= Length(Src);
  var R: string:= InsertAfterUses(Src, LINE);
  Assert.IsTrue(R = Src, 'no uses line: the text must come back unchanged');
  Assert.AreEqual(Len, Length(Src), 'no uses line: the source length changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT1682InsertAfterUsesTest);

end.
