unit DLT.T4ds5.UnitMissingFromUses;

/// <summary>Twin of run_unit_missing_from_uses.ps1: rule unit-missing-from-uses (lint, lint-all, lint --fix): a name the index left unbound that an unused unit declares in its interface is reported with the unit and the right clause (implementation / interface / cycle-safe implementation); used units, locals, member-after-dot, unindexed uses and a whitespace-padded dotted uses entry stay silent; --fix writes the clause in the file own layout, 7-bit ASCII and CRLF.</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1 (ids = the runner Check names). Spawned engine; 12 fixture units and the two-section manifest written in Delphi (index --all --config --only per section). Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_missing_from_uses.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnitMissingFromUsesTest = class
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
    procedure T1UnitMissingFromUsesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils;

const
  IDS: array[0..12] of string = (
    'impl-only use -> one finding, implementation clause',
    'interface type use -> interface clause',
    'NEG: unit already in uses (and a member after a dot) -> nothing',
    'NEG: a local of that name -> nothing',
    'NEG: an unindexed used unit could declare it -> nothing',
    'cycle: interface would close uCycA -> uCycB -> uCycA, implementation offered',
    'NEG: dotted uses entry padded before the dot (uHelper      .Pad) -> nothing',
    'padded entry does not hide a truly missing unit -> one finding for uCsLog',
    'lint-all reports the same rule (impl + intf + cycle + wsMiss = 4)',
    'rules --json lists the rule as fixable',
    '--fix creates the implementation clause',
    '--fix extends the interface clause in its own layout',
    '--fix output stays 7-bit ASCII + CRLF');
  RULE = 'unit-missing-from-uses';
  UNIT_COUNT = 4;
  ASCII_MAX = 127;

function LintOf(pFx: TC4Fx; const pUnit: string): TArray<string>;
begin
  Result:= TT5.Grep(TT5.Both(pFx, ['lint', pFx.P('src\' + pUnit), '--db', pFx.P('out\mu.sqlite'), '--db', pFx.P('out\mulib.sqlite'), '--rule', RULE, '--quiet']), RULE);
end;

function ApplyFix(pFx: TC4Fx; const pUnit: string): string;
begin
  TT5.Both(pFx, ['lint', pFx.P('src\' + pUnit), '--db', pFx.P('out\mu.sqlite'), '--rule', RULE, '--fix', '--fix-rule', RULE, '--apply', '--no-compile-gate', '--quiet']);
  Result:= TFile.ReadAllText(pFx.P('src\' + pUnit), TEncoding.ASCII);
end;

function BareLf(const pText: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 1 to Length(pText) do
    if (pText[I] = #10) and ((I = 1) or (pText[I - 1] <> #13)) then
      Exit(True);
end;

procedure TDLT4ds5UnitMissingFromUsesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5missingfromu');
  try
    TT5.Put(Fx, 'src\uCsLog.pas', TT5.Src(['unit uCsLog;', 'interface', 'type', '  TCsLogger = class', '  public',
      '    procedure Send(const S: string);', '  end;', 'var', '  CsSite: TCsLogger;', 'implementation',
      'procedure TCsLogger.Send(const S: string);', 'begin', 'end;', 'end.']));
    TT5.Put(Fx, 'src\System.pas', TT5.Src(['unit System;', 'interface', 'implementation', 'end.']));
    TT5.Put(Fx, 'src\uHelper.pas', TT5.Src(['unit uHelper;', 'interface', 'implementation', 'end.']));
    TT5.Put(Fx, 'src\uUnknown.pas', TT5.Src(['unit uUnknown;', 'interface', 'implementation', 'uses NoSuchUnit;',
      'procedure P;', 'begin', '  CsSite.Send(''x'');', 'end;', 'end.']));
    TT5.Put(Fx, 'src\uImplUse.pas', TT5.Src(['unit uImplUse;', 'interface', 'procedure DoIt;', 'implementation',
      'procedure DoIt;', 'begin', '  CsSite.Send(''x'');', 'end;', 'end.']));
    TT5.Put(Fx, 'src\uIntfUse.pas', TT5.Src(['unit uIntfUse;', 'interface', 'uses', '  uHelper;', 'type', '  TFoo = class',
      '    F: TCsLogger;', '  end;', 'implementation', 'end.']));
    TT5.Put(Fx, 'src\uAlready.pas', TT5.Src(['unit uAlready;', 'interface', 'implementation', 'uses uCsLog;',
      'procedure P;', 'var Q: TObject;', 'begin', '  CsSite.Send(''x'');', '  Q.CsSite;', 'end;', 'end.']));
    TT5.Put(Fx, 'src\uLocal.pas', TT5.Src(['unit uLocal;', 'interface', 'implementation', 'procedure P;',
      'var CsSite: Integer;', 'begin', '  CsSite := 1;', 'end;', 'end.']));
    TT5.Put(Fx, 'lib\uHelper.Pad.pas', TT5.Src(['unit uHelper.Pad;', 'interface', 'type', '  TPadList<T> = class', '  end;',
      'implementation', 'end.']));
    TT5.Put(Fx, 'src\uWsDot.pas', TT5.Src(['unit uWsDot;', 'interface', 'implementation', 'uses', '  uImplUse',
      '  , uHelper      .Pad', '  ;', 'procedure P;', 'var', '  L: TPadList<Integer>;', 'begin',
      '  L := TPadList<Integer>.Create;', 'end;', 'end.']));
    TT5.Put(Fx, 'src\uWsMiss.pas', TT5.Src(['unit uWsMiss;', 'interface', 'implementation', 'uses', '  uHelper  .  Pad;',
      'procedure P;', 'var', '  L: TPadList<Integer>;', 'begin', '  L := TPadList<Integer>.Create;',
      '  CsSite.Send(''x'');', 'end;', 'end.']));
    TT5.Put(Fx, 'src\uCycB.pas', TT5.Src(['unit uCycB;', 'interface', 'uses uCycA;', 'type', '  TCycB = class', '  end;',
      'implementation', 'end.']));
    TT5.Put(Fx, 'src\uCycA.pas', TT5.Src(['unit uCycA;', 'interface', 'type', '  TCycA = class', '    B: TCycB;', '  end;',
      'implementation', 'end.']));
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    TT5.Put(Fx, 'manifest.drag-lint.json', '{ "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 }, "indexes": { "outDir": "out", "sections": [ { "name": "SecMu", "db": "mu.sqlite", "include": ["src"] }, { "name": "SecMuLib", "db": "mulib.sqlite", "include": ["lib"] } ] } }');
    TT5.Both(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecMu', '--jobs', '1']);
    TT5.Both(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecMuLib', '--jobs', '1']);
    var Impl: TArray<string>:= LintOf(Fx, 'uImplUse.pas');
    var Intf: TArray<string>:= LintOf(Fx, 'uIntfUse.pas');
    var Already: TArray<string>:= LintOf(Fx, 'uAlready.pas');
    var Local: TArray<string>:= LintOf(Fx, 'uLocal.pas');
    var Unknown: TArray<string>:= LintOf(Fx, 'uUnknown.pas');
    var Cyc: TArray<string>:= LintOf(Fx, 'uCycA.pas');
    var All: string:= TT5.Both(Fx, ['lint-all', '--db', Fx.P('out\mu.sqlite'), '--db', Fx.P('out\mulib.sqlite'), '--rule', RULE, '--quiet']);
    var AllLines: TArray<string>:= TT5.Grep(All, RULE);
    var WsDot: TArray<string>:= TT5.Grep(string.Join(#10, AllLines), 'uWsDot\.pas');
    var WsMiss: TArray<string>:= TT5.Grep(string.Join(#10, AllLines), 'uWsMiss\.pas');
    var Rules: string:= TT5.Both(Fx, ['rules', '--json']);
    FRec.Add(IDS[0], (Length(Impl) = 1) and TT5.Rx(Impl[0], 'uImplUse\.pas:7:3') and TT5.Rx(Impl[0], '''CsSite'' is declared in unit uCsLog -- add it to the implementation uses clause'), TT5.Bar(Impl));
    FRec.Add(IDS[1], (Length(Intf) = 1) and TT5.Rx(Intf[0], '''TCsLogger'' is declared in unit uCsLog -- add it to the interface uses clause'), TT5.Bar(Intf));
    FRec.Add(IDS[2], Length(Already) = 0, TT5.Bar(Already));
    FRec.Add(IDS[3], Length(Local) = 0, TT5.Bar(Local));
    FRec.Add(IDS[4], Length(Unknown) = 0, TT5.Bar(Unknown));
    FRec.Add(IDS[5], (Length(Cyc) = 1) and TT5.Rx(Cyc[0], 'add it to the implementation uses clause') and TT5.Rx(Cyc[0], 'circular unit reference: uCycA -> uCycB -> uCycA'), TT5.Bar(Cyc));
    FRec.Add(IDS[6], Length(WsDot) = 0, TT5.Bar(WsDot));
    FRec.Add(IDS[7], (Length(WsMiss) = 1) and TT5.Rx(WsMiss[0], '''CsSite'' is declared in unit uCsLog'), TT5.Bar(WsMiss));
    FRec.Add(IDS[8], TT5.Cnt(All, RULE) = UNIT_COUNT);
    FRec.Add(IDS[9], TT5.Rx(Rules, '"id"\s*:\s*"unit-missing-from-uses"[^}]*"fixable"\s*:\s*true'));
    var ImplTxt: string:= ApplyFix(Fx, 'uImplUse.pas');
    var IntfTxt: string:= ApplyFix(Fx, 'uIntfUse.pas');
    FRec.Add(IDS[10], ImplTxt.Contains('implementation'#13#10#13#10'uses'#13#10'  uCsLog;'#13#10'procedure DoIt;'), ImplTxt.Replace(#13#10, '\n'));
    FRec.Add(IDS[11], IntfTxt.Contains('uses'#13#10'  uHelper,'#13#10'  uCsLog;'), IntfTxt.Replace(#13#10, '\n'));
    var Ascii: Boolean:= True;
    for var Ch: Char in ImplTxt do
      if Ord(Ch) > ASCII_MAX then
        Ascii:= False;
    FRec.Add(IDS[12], Ascii and not BareLf(ImplTxt));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnitMissingFromUsesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnitMissingFromUsesTest.T1UnitMissingFromUsesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: unit-missing-from-uses

initialization
  TC4Registry.Add('T1UnitMissingFromUsesCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnitMissingFromUsesTest);

end.