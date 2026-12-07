unit DLT.T4ds5.UnusedPublicOwnUnitPerf;

/// <summary>Twin of run_unused_public_own_unit_perf.ps1: behaviour part of the unused-public-symbol own-unit tier (EXPORT-PERF-FIX): OwnOnlyProc (referenced only in its own unit) is still hinted, SharedProc and HomoProc (case-different reference in another unit) are silent, NeverProc (no reference) is flagged as the control.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner Check names). PARTIAL: the runner timing part (-BigDb / -BigFile: a one-file lint against a big real index, stage <= 1.0 s) is not twinned; it needs a real big DB and is skipped by default. Spawned engine; two fixture units written in Delphi. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_public_own_unit_perf.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedPublicOwnUnitPerfTest = class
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
    procedure T1UnusedPublicOwnUnitPerfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.JSON;

const
  IDS: array[0..3] of string = (
    'OwnOnlyProc (referenced only in its own unit) is still hinted',
    'SharedProc (referenced from another unit) is silent',
    'HomoProc (case-different reference in another unit) is silent',
    'CONTROL NeverProc (no reference) is flagged');

function Hits(const pFindings: TJSONArray; const pName: string): Integer;
begin
  Result:= 0;
  if pFindings <> nil then
    for var F: TJSONValue in pFindings do
      if (TT5.Str(F, 'rule') = 'unused-public-symbol') and TT5.Rx(TT5.Str(F, 'message'), '\b' + pName + '\b') then
        Inc(Result);
end;

/// <summary>Writes the first fixture file of this twin into the scratch folder.</summary>
procedure WriteOwnFixture(pFx: TC4Fx);
begin
  TT5.Put(pFx, 'fx\uOwnA.pas', TT5.Src(['unit uOwnA;', '', 'interface', '', 'procedure OwnOnlyProc;', 'procedure SharedProc;',
      'procedure HomoProc;', 'procedure NeverProc;', 'procedure Driver;', '', 'implementation', '', 'procedure OwnOnlyProc;',
      'begin', 'end;', '', 'procedure SharedProc;', 'begin', 'end;', '', 'procedure HomoProc;', 'begin', 'end;', '',
      'procedure NeverProc;', 'begin', 'end;', '', 'procedure Driver;', 'begin', '  OwnOnlyProc;', '  HomoProc;', 'end;', '', 'end.']));
end;

procedure TDLT4ds5UnusedPublicOwnUnitPerfTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unusedpublic');
  try
    WriteOwnFixture(Fx);
    TT5.Put(Fx, 'fx\uOwnB.pas', TT5.Src(['unit uOwnB;', '', 'interface', '', 'procedure UseIt;', '', 'implementation', '', 'uses',
      '  uOwnA;', '', 'procedure UseIt;', 'begin', '  SharedProc;', '  HOMOPROC;', 'end;', '', 'end.']));
    var Db: string:= Fx.P('own.sqlite');
    TT5.Both(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var F: TJSONArray:= TT5.JsonArray(Fx, ['lint-all', '--db', Db, '--json']);
    try
      FRec.Add(IDS[0], Hits(F, 'OwnOnlyProc') >= 1, 'got ' + IntToStr(Hits(F, 'OwnOnlyProc')));
      FRec.Add(IDS[1], Hits(F, 'SharedProc') = 0, 'got ' + IntToStr(Hits(F, 'SharedProc')));
      FRec.Add(IDS[2], Hits(F, 'HomoProc') = 0, 'got ' + IntToStr(Hits(F, 'HomoProc')));
      FRec.Add(IDS[3], Hits(F, 'NeverProc') >= 1, 'got ' + IntToStr(Hits(F, 'NeverProc')));
    finally
      F.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedPublicOwnUnitPerfTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedPublicOwnUnitPerfTest.T1UnusedPublicOwnUnitPerfCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedPublicOwnUnitPerfCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedPublicOwnUnitPerfTest);

end.