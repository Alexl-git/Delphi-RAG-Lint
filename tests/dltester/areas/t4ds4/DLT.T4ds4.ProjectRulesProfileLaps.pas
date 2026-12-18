unit DLT.T4ds4.ProjectRulesProfileLaps;

/// <summary>Twin of run_project_rules_profile_laps.ps1: the DRAGLINT_PROFILE "PROJECT-RULES BREAKDOWN" of lint-all lists every rule of the project-rules pass as a timed lap row (the referenced-sets prelude, 17 per-rule laps and the three rules once charged to global-only-uses-edge) and prints a non-negative "(untimed remainder)" row; fixture = the 60-unit PF2 missing-uses project (Fns = 2).</summary>
/// <remarks>24 runner checks -> 24 tests, 1:1 (ids = "the profile prints...", one "lap row" per listed row, the remainder row, remainder &gt;= 0). The runner calls tools\new-missing-uses-fixture.ps1; the twin builds the same 60 units in Delphi (System.pas, uD00..uD09, uU00..uU48, ids and text identical, -Fns 2), indexes them with a section manifest and takes the uses entries out of the text exactly as the helper. Spawned lint-all with DRAGLINT_PROFILE set for that call only; the breakdown is read from stdout + stderr. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_project_rules_profile_laps.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4ProjectRulesProfileLapsTest = class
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
    procedure T1LapCheck(const pId: string);
  end;

/// <summary>Writes the PF2 60-unit fixture (new-missing-uses-fixture.ps1 with -Fns 2), indexes it and takes entries out of the text.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <returns>The fixture DB path.</returns>
/// <remarks>Shared with the t170c slot-labels twin; the folder is the caller's to free.</remarks>
function BuildFixture(pFx: TC4Fx): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  ROWS: array[0..20] of string = (
    '(referenced-id/name sets)', 'duplicate-unit-on-search-path', 'dfm-property-not-declared', 'dependent-project-not-recomp',
    'enum-ordinal-persisted', 'unused-enum-value', 'unused-global', 'read-never-assigned', 'init-order-hazard',
    'finalization-after-dependency', 'heavy-initialization', 'global-set-in-init-never-freed', 'datamodule-form-global',
    'parameter-type-too-wide', 'ref-type rules (F1)', 'dfm-event-handler-missing', 'ancestor-not-in-project',
    'opaque-to-analysis', 'dfm-password-edit-unmasked', 'uses-movable-to-implementation', 'virtual-never-overridden');
  FNS = 2;
  DECL_UNITS = 10;
  DECL_STEP_1 = 1;
  DECL_STEP_2 = 3;
  DECL_STEP_3 = 7;
  BLANK_EVERY = 5;
  BLANK_MIN_DECLS = 3;
  USER_UNITS = 49;
  MANIFEST_JSON =
    '{ "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 }, "indexes": { "outDir": "out", "sections": [ { "name": "SecMemo", "db": "f.sqlite", "include": ["src"] } ] } }';

var
  IDS: TArray<string>;

/// <summary>The four distinct decl-unit numbers of user unit pI, in the runner's order (Select-Object -Unique).</summary>
function DeclsOf(pI: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var N: Integer in [pI mod DECL_UNITS, (pI + DECL_STEP_1) mod DECL_UNITS, (pI + DECL_STEP_2) mod DECL_UNITS, (pI + DECL_STEP_3) mod DECL_UNITS] do
  begin
    var Seen: Boolean:= False;
    for var E: Integer in Result do
      Seen:= Seen or (E = N);
    if not Seen then
      Result:= Result + [N];
  end;
end;

/// <summary>Writes the PF2 60-unit fixture (new-missing-uses-fixture.ps1 with -Fns 2), indexes it and takes entries out of the text; returns the DB path.</summary>
function BuildFixture(pFx: TC4Fx): string;
begin
  var Src: string:= pFx.P('src');
  TT4s4.Put(TPath.Combine(Src, 'System.pas'), 'unit System;'#10'interface'#10'implementation'#10'end.'#10);
  for var D: Integer:= 0 to DECL_UNITS - 1 do
  begin
    var Decl: TStringBuilder:= TStringBuilder.Create;
    var Impl: TStringBuilder:= TStringBuilder.Create;
    try
      for var K: Integer:= 0 to FNS - 1 do
      begin
        Decl.Append(Format('function F%d_%d: Integer;'#10, [D, K]));
        Impl.Append(Format('function F%d_%d: Integer;'#10'begin'#10'  Result := %d;'#10'end;'#10, [D, K, K]));
      end;
      TT4s4.Put(TPath.Combine(Src, Format('uD%.2d.pas', [D])), Format('unit uD%.2d;'#10'interface'#10'type'#10'  TK%d = class'#10'  end;'#10'  TE%d = (e%da, e%db);'#10'const'#10'  C%d = %d;'#10,
        [D, D, D, D, D, D, D]) + Decl.ToString + 'implementation'#10 + Impl.ToString + 'end.'#10);
    finally
      Decl.Free;
      Impl.Free;
    end;
  end;
  var Blanks: TArray<TArray<string>>:= nil;
  for var I: Integer:= 0 to USER_UNITS - 1 do
  begin
    var Ds: TArray<Integer>:= DeclsOf(I);
    var Body: TStringBuilder:= TStringBuilder.Create;
    try
      var Vars: string:= '';
      var UsesText: string:= '';
      for var D: Integer in Ds do
      begin
        Body.Append(Format('  X := X + C%d;'#10'  K%d := nil;'#10'  E%d := e%da;'#10, [D, D, D, D]));
        for var K: Integer:= 0 to FNS - 1 do
          Body.Append(Format('  X := X + F%d_%d;'#10, [D, K]));
        Vars:= Vars + Format('  K%d: TK%d;'#10'  E%d: TE%d;'#10, [D, D, D, D]);  // dl:ok concat-in-loop@d6d9 -- REVIEWED 2026-12-06 DTEST4D: at most four short uses entries per generated unit; a builder would hide the runner text
        UsesText:= UsesText + (if UsesText = '' then '' else ', ') + Format('uD%.2d', [D]);
      end;
      var Name: string:= Format('uU%.2d', [I]);
      TT4s4.Put(TPath.Combine(Src, Name + '.pas'), Format('unit %s;'#10'interface'#10'function Run%d: Integer;'#10'implementation'#10'uses %s;'#10'function Run%d: Integer;'#10'var'#10'  X: Integer;'#10,
        [Name, I, UsesText, I]) + Vars + 'begin'#10'  X := 0;'#10 + Body.ToString + '  Result := X;'#10'end;'#10'end.'#10);
      if (I mod BLANK_EVERY = 0) and (Length(Ds) >= BLANK_MIN_DECLS) then
        Blanks:= Blanks + [[Name + '.pas', Format('uD%.2d', [Ds[2]])]];
    finally
      Body.Free;
    end;
  end;
  var Manifest: string:= pFx.P('manifest.drag-lint.json');
  TFile.WriteAllText(Manifest, MANIFEST_JSON, TEncoding.ASCII);
  Result:= pFx.P('out\f.sqlite');
  TT3.Go(pFx, ['index', '--all', '--config', Manifest, '--only', 'SecMemo', '--jobs', '1']);
  // take the entries out of the TEXT only: ', uDnn' -> '' keeps the line count
  for var B: TArray<string> in Blanks do
  begin
    var Path: string:= TPath.Combine(Src, B[0]);
    TFile.WriteAllText(Path, TFile.ReadAllText(Path, TEncoding.ASCII).Replace(', ' + B[1], ''), TEncoding.ASCII);
  end;
end;

procedure TDLT4ds4ProjectRulesProfileLapsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4prlaps');
  try
    var Db: string:= BuildFixture(Fx);
    if not TFile.Exists(Db) then
      raise EFileNotFoundException.Create('no fixture DB');
    var Err: string:= TT3.Profiled(Fx, ['lint-all', '--db', Db, '--json']);
    var I: Integer:= Err.IndexOf('PROJECT-RULES BREAKDOWN');
    FRec.Add(IDS[0], I >= 0, '');
    var Blk: string:= (if I >= 0 then Err.Substring(I) else '');
    for var N: Integer:= 0 to High(ROWS) do
      FRec.Add(IDS[1 + N], TT4s4.RxM(Blk, '^\s+' + TRegEx.Escape(ROWS[N]) + '\s+-?[\d.]+ s'), '');
    var Rem: TMatch:= TRegEx.Match(Blk, '^\s+\(untimed remainder\)\s+(-?[\d.]+) s', [roMultiLine]);
    FRec.Add(IDS[22], Rem.Success, '');
    FRec.Add(IDS[23], Rem.Success and (StrToFloatDef(Rem.Groups[1].Value, -1, TFormatSettings.Invariant) >= 0), Rem.Groups[1].Value);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4ProjectRulesProfileLapsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4ProjectRulesProfileLapsTest.T1LapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  IDS:= ['the profile prints the project-rules breakdown'];
  for var Row: string in ROWS do
    IDS:= IDS + ['lap row ''' + Row + ''''];
  IDS:= IDS + ['''(untimed remainder)'' row', 'remainder >= 0 (the laps do not overlap the old counters)'];
  TC4Registry.Add('T1LapCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4ProjectRulesProfileLapsTest);

end.
