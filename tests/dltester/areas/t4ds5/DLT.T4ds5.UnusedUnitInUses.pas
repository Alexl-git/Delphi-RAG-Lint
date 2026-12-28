unit DLT.T4ds5.UnusedUnitInUses;

/// <summary>Twin of run_unused_unit_in_uses.ps1: unused-unit-in-uses over a two-database fixture (library + project): a genuinely dead import and one referenced only through an implementation-section name are reported, an import whose export is called, one used only through a generic export (TBox of T vs TBox of Integer), a dxSkin registration unit, a finalization-only unit, a class-constructor unit and a class-destructor unit known only to the index (source deleted after indexing) are not; class constructor words only in a comment or string stay reported.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner Check names). Spawned engine; 11 fixture units written in Delphi; lint-all report read from --output. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_unit_in_uses.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedUnitInUsesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnusedUnitInUsesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils;

const
  IDS: array[0..8] of string = (
    'the rule produced any finding at all (it reported ZERO for months)',
    'a unit referenced only via an IMPLEMENTATION-section name IS reported',
    'a unit whose EXPORT is called is NOT reported',
    'a unit used ONLY through a GENERIC export is NOT reported',
    'a registration unit (dxSkin*) is NOT reported',
    'a unit with only a FINALIZATION section is NOT reported',
    'a unit with a CLASS CONSTRUCTOR is NOT reported',
    'NEGATIVE CONTROL: class ctor/dtor words only in a comment/string IS still reported',
    'a unit whose CLASS DESTRUCTOR is known only to the index (source gone) is NOT reported');


/// <summary>Writes the first fixture file of this twin into the scratch folder.</summary>
procedure WriteUuiuFixture(pFx: TC4Fx);
begin
  TT5.Put(pFx, 'lib\Far.Lib.pas', TT5.Src(['unit Far.Lib;', '', 'interface', '', 'type',
      '  { A GENERIC export. It is STORED under its declared name, TBox<T>, while a use',
      '    site says TBox<Integer> -- so a literal match fires on neither side and the',
      '    unit reads as unused. Measured on drag-lint''s own source: 15 of 91 findings',
      '    were System.Generics.Defaults in files that demonstrably call',
      '    TComparer<T>.Construct. }', '  TBox<T> = record', '    Value: T;', '  end;', '', 'procedure ExportedThing;', '',
      'implementation', '', 'procedure HiddenHelper;', 'begin', 'end;', '', 'procedure ExportedThing;', 'begin', '  HiddenHelper;',
      'end;', '', 'end.']));
end;

procedure TDLT4ds5UnusedUnitInUsesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unusedunitin');
  try
    WriteUuiuFixture(Fx);
    TT5.Put(Fx, 'lib\dxSkinFake.pas', TT5.Src(['unit dxSkinFake;', '', 'interface', '', 'implementation', '', 'end.']));
    TT5.Put(Fx, 'prj\uGood.pas', TT5.Src(['unit uGood;', '', 'interface', '', 'uses', '  Far.Lib;', '', 'procedure Run;', '',
      'implementation', '', 'procedure Run;', 'begin', '  ExportedThing;', 'end;', '', 'end.']));
    TT5.Put(Fx, 'prj\uImplOnly.pas', TT5.Src(['unit uImplOnly;', '', 'interface', '', 'uses', '  Far.Lib;', '', 'procedure Go;', '',
      'implementation', '', 'procedure HiddenHelper;', 'begin', 'end;', '', 'procedure Go;', 'begin', '  HiddenHelper;', 'end;', '',
      'end.']));
    TT5.Put(Fx, 'prj\uSkinUser.pas', TT5.Src(['unit uSkinUser;', '', 'interface', '', 'uses', '  dxSkinFake;', '', 'const', '  SKIN_USER = 1;', '', 'implementation', '',
      'end.']));
    TT5.Put(Fx, 'prj\uGeneric.pas', TT5.Src(['unit uGeneric;', '', 'interface', '', 'uses', '  Far.Lib;', '', 'procedure UseBox;', '',
      'implementation', '', 'procedure UseBox;', 'var', '  B: TBox<Integer>;', 'begin', '  B.Value := 1;', 'end;', '', 'end.']));
    TT5.Put(Fx, 'lib\uFinalOnly.pas', TT5.Src(['unit uFinalOnly;', '', 'interface', '', 'procedure FinalOnlyProc;', '',
      'implementation', '', 'procedure FinalOnlyProc;', 'begin', 'end;', '', 'finalization', '  FinalOnlyProc;', '', 'end.']));
    TT5.Put(Fx, 'lib\uClassCtor.pas', TT5.Src(['unit uClassCtor;', '', 'interface', '', 'type', '  TReg = class',
      '    class constructor Create;', '  end;', '', 'implementation', '', 'class constructor TReg.Create;', 'begin', 'end;', '',
      'end.']));
    TT5.Put(Fx, 'lib\uCommentedCtor.pas', TT5.Src(['unit uCommentedCtor;', '', 'interface', '', 'procedure CommentedProc;', '',
      'implementation', '', '{ class constructor }', 'procedure CommentedProc;', 'begin', '  // class destructor',
      '  WriteLn(''class destructor'');', 'end;', '', 'end.']));
    TT5.Put(Fx, 'lib\uClassDtorGone.pas', TT5.Src(['unit uClassDtorGone;', '', 'interface', '', 'type', '  TGone = class',
      '    class destructor Destroy;', '  end;', '', 'implementation', '', 'class destructor TGone.Destroy;', 'begin', 'end;', '',
      'end.']));
    TT5.Put(Fx, 'prj\uHost.pas', TT5.Src(['unit uHost;', '', 'interface', '', 'uses',
      '  uFinalOnly, uClassCtor, uCommentedCtor, uClassDtorGone;', '', 'const', '  HOST = 1;', '', 'implementation', '', 'end.']));
    var LibDb: string:= Fx.P('lib.sqlite');
    var PrjDb: string:= Fx.P('prj.sqlite');
    TT5.Both(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    TT5.Both(Fx, ['index', Fx.P('prj'), '--db', PrjDb]);
    TFile.Delete(Fx.P('lib\uClassDtorGone.pas'));
    var Rep: string:= Fx.P('rep.txt');
    TT5.Both(Fx, ['lint-all', '--db', PrjDb, '--db', LibDb, '--output', Rep]);
    var Uuiu: TArray<string>:= (if TFile.Exists(Rep) then TT5.Grep(TFile.ReadAllText(Rep), 'unused-unit-in-uses') else nil);
    var J: string:= string.Join(#10, Uuiu);
    FRec.Add(IDS[0], Length(Uuiu) > 0, 'count=' + IntToStr(Length(Uuiu)));
    FRec.Add(IDS[1], TT5.Rx(J, 'uImplOnly[\s\S]{0,200}?Far\.Lib'), J);
    FRec.Add(IDS[2], not TT5.Rx(J, 'uGood'), 'false positive on a live import');
    FRec.Add(IDS[3], not TT5.Rx(J, 'uGeneric'), 'TBox<T> declared vs TBox<Integer> used');
    FRec.Add(IDS[4], not TT5.Rx(J, 'dxSkinFake'), 'registration units export nothing by design');
    { 2.4 UNUSEDUNIT24 (O-FP4): ids 5, 6, 8 kept for PARITY; such units are REPORTED now, certain or possible by what their
      sections do (D3 exclusion retired) }
    FRec.Add(IDS[5], TT5.Rx(J, 'uFinalOnly''[^\n]*POSSIBLE dead import \(init-effect: FinalOnlyProc'), 'linked for its side effect, like initialization: possible');
    FRec.Add(IDS[6], TT5.Rx(J, 'uClassCtor''[^\n]*dead import\. Its initialization / finalization / class constructor touches only'), 'an empty class constructor has no effect: certain');
    FRec.Add(IDS[7], TT5.Rx(J, 'uCommentedCtor'), 'only a real class ctor/dtor declaration counts');
    FRec.Add(IDS[8], TT5.Rx(J, 'uClassDtorGone''[^\n]*POSSIBLE dead import'), 'source gone: every doubt is possible');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedUnitInUsesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedUnitInUsesTest.T1UnusedUnitInUsesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedUnitInUsesCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedUnitInUsesTest);

end.