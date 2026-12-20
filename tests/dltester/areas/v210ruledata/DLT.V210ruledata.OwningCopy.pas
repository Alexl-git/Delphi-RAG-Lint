unit DLT.V210ruledata.OwningCopy;

/// <summary>Tests of owning-record-copied.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruledata')]
  TDLV210OwningCopyTest = class
  public
    /// <summary>A plain copy of a record that frees its field is reported; a moved ownership, a record with Assign, a record
    /// without a resource and a function result are silent.</summary>
    [Test] procedure OwningCopies;
  end;

implementation

uses
  DLT.V210ruledata.Common;

// positive-control: owning-record-copied
procedure TDLV210OwningCopyTest.OwningCopies;
begin
  TDataFixture.Check('owning-record-copied', [
    'unit uFx;',
    'interface',
    'type',
    '  TBuf = record',
    '    P: Pointer;',
    '    Size: Integer;',
    '    procedure Done;',
    '  end;',
    '  TSafe = record',
    '    P: Pointer;',
    '    class operator Assign(var D: TSafe; const [ref] S: TSafe);',
    '    procedure Done;',
    '  end;',
    '  TView = record',
    '    P: Pointer;',
    '    procedure Show;',
    '  end;',
    'implementation',
    'procedure TBuf.Done;',
    'begin',
    '  FreeMem(P);',
    'end;',
    'class operator TSafe.Assign(var D: TSafe; const [ref] S: TSafe);',
    'begin',
    'end;',
    'procedure TSafe.Done;',
    'begin',
    '  FreeMem(P);',
    'end;',
    'procedure TView.Show;',
    'begin',
    'end;',
    'function NewBuf: TBuf;',
    'begin',
    'end;',
    'procedure Copies;',
    'var',
    '  A, B: TBuf;',
    '  S1, S2: TSafe;',
    '  V1, V2: TView;',
    'begin',
    '  A:= NewBuf();',
    '  B:= A;  // HIT',
    '  B.Done;',
    '  A.Done;',
    '  S1:= S2;',
    '  V1:= V2;',
    'end;',
    'procedure Moves;',
    'var',
    '  A, B, C: TBuf;',
    'begin',
    '  B:= A;',
    '  A.P:= nil;',
    '  C:= B;',
    '  B:= NewBuf();',
    '  C.Size:= B.Size;',
    'end;',
    'end.'], [], False);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210OwningCopyTest);

end.
