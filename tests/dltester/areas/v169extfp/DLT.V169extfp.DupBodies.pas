unit DLT.V169extfp.DupBodies;

/// <summary>1.69 EXT-FP: duplicate-global-decl compares the BODIES of same-named records, classes and enums (the ORM3
/// SERVER 1.53 finding: TZ141Table of two units, text-equal, whose Z141Rec bodies differ).</summary>
/// <remarks>Every name must still be reported (owner 2026-09-16: one name in two units is a bug either way); only
/// the verdict in the message changes: identical, DIFFER, or not proven. One scratch index, engine in-process.
/// Category v169extfp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of three units, one test per verdict.</summary>
  [TestFixture]
  [Category('v169extfp')]
  TDLV169ExtFpDupBodiesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function MsgOf(const pName: string): string;
    procedure IsIdentical(const pName: string);
    procedure IsDiffer(const pName: string);
    procedure IsUnproven(const pName: string);
  public
    /// <summary>Writes the units, indexes them and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Records with the same member lines (comments and spacing apart) are identical.</summary>
    [Test] procedure SameBody_Identical;
    /// <summary>Records whose member has another type DIFFER, and the message names the member.</summary>
    [Test] procedure OtherBody_Differs;
    /// <summary>The ORM3 shape: text-equal arrays of same-named records whose bodies differ DIFFER one level down.</summary>
    [Test] procedure ArrayOfOtherBody_Differs;
    /// <summary>Text-equal arrays of records with equal bodies are identical.</summary>
    [Test] procedure ArrayOfSameBody_Identical;
    /// <summary>`packed` is not a member row: equal members with another layout are not proven identical.</summary>
    [Test] procedure PackedOnly_NotProven;
    /// <summary>A variant part shows in no member row either: never called identical to a flat record.</summary>
    [Test] procedure VariantPart_NotIdentical;
    /// <summary>A directive inside the body is not a comment: not proven identical.</summary>
    [Test] procedure DirectiveInBody_NotProven;
    /// <summary>Enums: equal value lists are identical, an added value differs.</summary>
    [Test] procedure Enums;
    /// <summary>Classes: equal bodies are identical, another method signature differs.</summary>
    [Test] procedure Classes;
    /// <summary>A member type declared once, in a unit both units use, is one type: identical.</summary>
    [Test] procedure MemberTypeDeclaredOnce_Identical;
    /// <summary>A member type only one of the two units can see is not proven the same.</summary>
    [Test] procedure MemberTypeSeenByOneUnit_NotProven;
    /// <summary>A member type that differs per unit makes text-equal records DIFFER one level down.</summary>
    [Test] procedure MemberTypeDiffers_Differs;
    /// <summary>An index type before a comma inside brackets is a reference, not a declarator.</summary>
    [Test] procedure IndexTypeBeforeComma_Differs;
    /// <summary>A referenced name contained in an earlier one is still compared.</summary>
    [Test] procedure NameInsideAnotherName_Differs;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  NL = #13#10;
  UNIT_ONCE = 'unit uOnce;'#13#10'interface'#13#10'type'#13#10'  TOnce = string[4];'#13#10'implementation'#13#10'end.'#13#10;
  HEAD = 'interface'#13#10'uses uOnce;'#13#10'type'#13#10;
  TAIL = 'implementation'#13#10'end.'#13#10;

  DECLS_A =
    '  TRecSame = record'#13#10'    Lot: Integer;'#13#10'    Letter: array [-2 .. 4] of Char;'#13#10'  end;'#13#10 +
    '  TRecDiff = record'#13#10'    Lot: Integer;'#13#10'    Letter: array [-2 .. 4] of Char;'#13#10'  end;'#13#10 +
    '  TTabSame = array [1 .. 3] of TRecSame;'#13#10 +
    '  TTabDiff = array [1 .. 3] of TRecDiff;'#13#10 +
    '  TRecPack = packed record'#13#10'    A: Byte;'#13#10'    B: Integer;'#13#10'  end;'#13#10 +
    '  TRecCase = record'#13#10'    case Byte of'#13#10'      0: (A: Byte);'#13#10'      1: (B: Integer);'#13#10'  end;'#13#10 +
    '  TRecDir = record'#13#10'    {$A1}'#13#10'    A: Byte;'#13#10'    B: Integer;'#13#10'  end;'#13#10 +
    '  TEnSame = (enOne, enTwo);'#13#10 +
    '  TEnDiff = (edOne, edTwo);'#13#10 +
    '  TClsSame = class'#13#10'  public'#13#10'    FLot: Integer;'#13#10'    procedure Go(pA: Integer); virtual; abstract;'#13#10'  end;'#13#10 +
    '  TClsDiff = class'#13#10'  public'#13#10'    FLot: Integer;'#13#10'    procedure Go(pA: Integer); virtual; abstract;'#13#10'  end;'#13#10 +
    '  TRecOnce = record'#13#10'    Code: TOnce;'#13#10'  end;'#13#10 +
    '  TOnlyInA = Integer;'#13#10 +
    '  TRecOnlyA = record'#13#10'    Code: TOnlyInA;'#13#10'  end;'#13#10 +
    '  TCode = string[1];'#13#10 +
    '  TRecCode = record'#13#10'    Code: TCode;'#13#10'  end;'#13#10 +
    '  TIdx = 1 .. 2;'#13#10 +
    '  TMap = array [TIdx, 1 .. 2] of Integer;'#13#10 +
    '  TPairLong = 1 .. 7;'#13#10 +
    '  TPair = string[1];'#13#10 +
    '  TNest = array [TPairLong] of TPair;'#13#10;

  DECLS_B =
    '  TRecSame = record'#13#10'    Lot : Integer;'#13#10'    // a note'#13#10'    Letter: array [-2..4] of Char; { more }'#13#10'  end;'#13#10 +
    '  TRecDiff = record'#13#10'    Lot: Integer;'#13#10'    Letter: array [-2 .. 4] of string[1];'#13#10'  end;'#13#10 +
    '  TTabSame = array [1..3] of TRecSame;'#13#10 +
    '  TTabDiff = array [1..3] of TRecDiff;'#13#10 +
    '  TRecPack = record'#13#10'    A: Byte;'#13#10'    B: Integer;'#13#10'  end;'#13#10 +
    '  TRecCase = record'#13#10'    A: Byte;'#13#10'    B: Integer;'#13#10'  end;'#13#10 +
    '  TRecDir = record'#13#10'    A: Byte;'#13#10'    B: Integer;'#13#10'  end;'#13#10 +
    '  TEnSame = (enOne, enTwo);'#13#10 +
    '  TEnDiff = (edOne, edTwo, edThree);'#13#10 +
    '  TClsSame = class'#13#10'  public'#13#10'    FLot: Integer;'#13#10'    procedure Go(pA: Integer); virtual; abstract;'#13#10'  end;'#13#10 +
    '  TClsDiff = class'#13#10'  public'#13#10'    FLot: Integer;'#13#10'    procedure Go(pA: string); virtual; abstract;'#13#10'  end;'#13#10 +
    '  TRecOnce = record'#13#10'    Code: TOnce;'#13#10'  end;'#13#10 +
    '  TRecOnlyA = record'#13#10'    Code: TOnlyInA;'#13#10'  end;'#13#10 +
    '  TCode = string[9];'#13#10 +
    '  TRecCode = record'#13#10'    Code: TCode;'#13#10'  end;'#13#10 +
    '  TIdx = 1 .. 5;'#13#10 +
    '  TMap = array [TIdx, 1 .. 2] of Integer;'#13#10 +
    '  TPairLong = 1 .. 7;'#13#10 +
    '  TPair = string[2];'#13#10 +
    '  TNest = array [TPairLong] of TPair;'#13#10;

{ TDLV169ExtFpDupBodiesTest }

procedure TDLV169ExtFpDupBodiesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169extfp-dup');
  FFx.Put('src\uOnce.pas', UNIT_ONCE);
  FFx.Put('src\uBodyA.pas', 'unit uBodyA;' + NL + HEAD + DECLS_A + TAIL);
  FFx.Put('src\uBodyB.pas', 'unit uBodyB;' + NL + HEAD + DECLS_B + TAIL);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  FAll:= TTwinKit.Lint(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--library-db', 'none']);
end;

procedure TDLV169ExtFpDupBodiesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ExtFpDupBodiesTest.MsgOf(const pName: string): string;
begin
  Result:= '';
  for var F: TTwinFind in FAll do
    if (F.Rule = 'duplicate-global-decl') and StartsText(pName + ' is declared', F.Msg) then Result:= F.Msg;
  Assert.AreNotEqual('', Result, pName + ' must be reported in every case');
end;

procedure TDLV169ExtFpDupBodiesTest.IsIdentical(const pName: string);
begin
  var M: string:= MsgOf(pName);
  Assert.IsTrue(M.Contains('declarations are identical,') and not M.Contains('DIFFER') and not M.Contains('NOT compared'), M);
end;

procedure TDLV169ExtFpDupBodiesTest.IsDiffer(const pName: string);
begin
  var M: string:= MsgOf(pName);
  Assert.IsTrue(M.Contains('DECLARATIONS DIFFER') and not M.Contains('are identical,'), M);
end;

procedure TDLV169ExtFpDupBodiesTest.IsUnproven(const pName: string);
begin
  var M: string:= MsgOf(pName);
  Assert.IsTrue(M.Contains('not proven identical') and not M.Contains('are identical,') and not M.Contains('DIFFER'), M);
end;

procedure TDLV169ExtFpDupBodiesTest.SameBody_Identical;
begin
  IsIdentical('TRecSame');
end;

procedure TDLV169ExtFpDupBodiesTest.OtherBody_Differs;
begin
  IsDiffer('TRecDiff');
  Assert.Contains(MsgOf('TRecDiff'), 'Letter');
end;

procedure TDLV169ExtFpDupBodiesTest.ArrayOfOtherBody_Differs;
begin
  IsDiffer('TTabDiff');
  Assert.Contains(MsgOf('TTabDiff'), 'TRecDiff');
end;

procedure TDLV169ExtFpDupBodiesTest.ArrayOfSameBody_Identical;
begin
  IsIdentical('TTabSame');
end;

procedure TDLV169ExtFpDupBodiesTest.PackedOnly_NotProven;
begin
  IsUnproven('TRecPack');
end;

procedure TDLV169ExtFpDupBodiesTest.VariantPart_NotIdentical;
begin
  Assert.IsFalse(MsgOf('TRecCase').Contains('are identical,'), MsgOf('TRecCase'));
end;

procedure TDLV169ExtFpDupBodiesTest.DirectiveInBody_NotProven;
begin
  IsUnproven('TRecDir');
end;

procedure TDLV169ExtFpDupBodiesTest.Enums;
begin
  IsIdentical('TEnSame');
  IsDiffer('TEnDiff');
end;

procedure TDLV169ExtFpDupBodiesTest.Classes;
begin
  IsIdentical('TClsSame');
  IsDiffer('TClsDiff');
end;

procedure TDLV169ExtFpDupBodiesTest.MemberTypeDeclaredOnce_Identical;
begin
  IsIdentical('TRecOnce');
end;

procedure TDLV169ExtFpDupBodiesTest.MemberTypeSeenByOneUnit_NotProven;
begin
  IsUnproven('TRecOnlyA');
end;

procedure TDLV169ExtFpDupBodiesTest.MemberTypeDiffers_Differs;
begin
  IsDiffer('TRecCode');
end;

procedure TDLV169ExtFpDupBodiesTest.IndexTypeBeforeComma_Differs;
begin
  IsDiffer('TMap');
end;

procedure TDLV169ExtFpDupBodiesTest.NameInsideAnotherName_Differs;
begin
  IsDiffer('TNest');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ExtFpDupBodiesTest);

end.
