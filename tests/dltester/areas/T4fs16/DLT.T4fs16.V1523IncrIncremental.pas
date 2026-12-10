unit DLT.T4fs16.V1523IncrIncremental;

/// <summary>Twin of run_v1523_INCR_incremental.ps1 (lane v1523 INCR): an incremental `index --project` must re-parse a file whose inputs changed although its own bytes did not, in the three shapes 1.52.2 left out: (1) INCRPP-LIMITS near search: an include the host could not resolve appears later in a SUBFOLDER of the host's folder; (2) INCRPP-LIMITS indirect constant: the host's IF reads PP_DEEP of uConstsA, defined as PP_ROOT of uConstsB, and uConstsB changes; (3) INCR-BASEFIELD: a base class in another file gains a field that a descendant's method writes by bare name, the descendant's file unchanged (symbol_facts.writes_fields of Work). Per edit: base index, the edit, C = base + incremental, F = fresh full index, C = F (index_db_diff, 0 differing rows); positive controls as the runner (the edit changes the full index; edit 3 also lists Extra in Work's writes_fields in F; an incremental run with nothing changed skips the hosts and leaves the DB unchanged).</summary>
/// <remarks>Twin of run_v1523_INCR_incremental.ps1, check for check (4 base checks + 3 per edit x 3 edits + 1 extra control = 14 ids; the up-to-date value in a label is the runner's `&lt;*&gt;`). Same environment (DRAGLINT_RULE_CACHE=0 set and restored), same delays (1500 ms, then 1100 ms before each later run / edit), a new subfolder for the first edit created and removed as the runner does, the engine and pwsh.exe (index_db_diff.ps1, PWSH-ALLOW-h2.tsv row) spawned as the runner does. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_INCR_incremental.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16V1523IncrIncrementalTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id (the runner's label).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1523IncrIncrementalS16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs16.H2Common;

type
  TEdit = record
    Name: string;
    FileRel: string;
    Text: string;
    Find: string;
    Repl: string;
    Kid: Boolean;
  end;

const
  RuleCacheVar = 'DRAGLINT_RULE_CACHE';
  IdBase = 'the base index ran';
  IdSanity = 'SANITY: Work does not list Extra as a field before the edit';
  IdSkipN = 'nothing changed: the incremental run skips the unchanged hosts (up-to-date=<*>)';
  IdSameN = 'nothing changed: the incremental run leaves the database as it was (0 diff rows)';
  SuffixControl = ': POSITIVE CONTROL -- the edit changes the full index';
  SuffixKid = ': POSITIVE CONTROL -- the full index lists Extra in Work''s writes_fields';
  SuffixSame = ': incremental = full index (0 diff rows)';
  SuffixSkip = ': the incremental run still skipped unaffected hosts (up-to-date=<*>)';
  EditNames: array[0..2] of string = ('INCRPP-LIMITS: the missing include appears in a near-search subfolder', 'INCRPP-LIMITS: a constant read through another unit''s constant changes',
    'INCR-BASEFIELD: a base class gains a field a descendant in an unchanged file writes');
  WritesQuery = 'SELECT ifnull(sf.writes_fields, '''') AS w FROM symbol_facts sf JOIN symbols s ON s.id = sf.symbol_id WHERE s.name = ''Work''';
  DelayBase = 1500;
  DelayRun = 1100;
  MinSkipNothing = 9;
  MinSkipEdit = 6;
  ExitDiffs = 1;

function Edits: TArray<TEdit>;
begin
  SetLength(Result, 3);  // dl:ok magic-literal@84f2 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
  Result[0].Name:= EditNames[0];
  Result[0].FileRel:= 'sub\incnear_opt.inc';
  Result[0].Text:= '{$DEFINE NEAR_ON}';
  Result[1].Name:= EditNames[1];
  Result[1].FileRel:= 'uConstsB.pas';
  Result[1].Find:= 'PP_ROOT = 1;';
  Result[1].Repl:= 'PP_ROOT = 2;';
  Result[2].Name:= EditNames[2];
  Result[2].FileRel:= 'uKidBase.pas';
  Result[2].Find:= '    FSeen: Integer;';
  Result[2].Repl:= '    FSeen: Integer;'#13#10'    Extra: Integer;';
  Result[2].Kid:= True;
end;

function Src(const pLines: array of string): string;
begin
  Result:= string.Join(#10, pLines) + #10;
end;

procedure PutFixture(pFx: TC4Fx);
begin
  pFx.Put('fx\Proj.dpr', Src(['program Proj;', '', 'uses', '  uMain in ''uMain.pas'';', '', 'begin', '  Run;', 'end.']));
  pFx.Put('fx\uMain.pas', Src(['unit uMain;', '', 'interface', '', 'procedure Run;', '', 'implementation', '', 'uses', '  uN, uIf2, uKid;', '', 'procedure Run;', 'begin',
    '  ValueN;', '  ValueIf2;', '  DriveKid(nil);', 'end;', '', 'end.']));
  // uN: its include resolves nowhere yet -- not beside it, and no search path.
  pFx.Put('fx\uN.pas', Src(['unit uN;', '', '{$I incnear_opt.inc}', '', 'interface', '', 'uses', '  uBase', '  {$IFDEF NEAR_ON}, uNear{$ENDIF}', '  ;', '', 'function ValueN: Integer;', '',
    'implementation', '', 'function ValueN: Integer;', 'begin', '  Result := BaseValue + 1;', 'end;', '', 'end.']));
  // uIf2: its IF reads PP_DEEP of uConstsA, which is defined through uConstsB's PP_ROOT.
  pFx.Put('fx\uIf2.pas', Src(['unit uIf2;', '', 'interface', '', 'uses', '  uConstsA;', '', 'function ValueIf2: Integer;', '', 'implementation', '', '{$IF PP_DEEP > 1}', 'uses',
    '  uIfY;', '{$IFEND}', '', 'function ValueIf2: Integer;', 'begin', '  Result := PP_DEEP;', 'end;', '', 'end.']));
  pFx.Put('fx\uConstsA.pas', Src(['unit uConstsA;', '', 'interface', '', 'uses', '  uConstsB;', '', 'const', '  PP_DEEP = PP_ROOT;', '', 'implementation', '', 'end.']));
  pFx.Put('fx\uConstsB.pas', Src(['unit uConstsB;', '', 'interface', '', 'const', '  PP_ROOT = 1;', '', 'implementation', '', 'end.']));
  // uKid: TKid.Work writes `Extra`, a unit variable today; once TKidBase gains a field `Extra` the facts-inherited pass lists it in Work's writes_fields.
  pFx.Put('fx\uKidBase.pas', Src(['unit uKidBase;', '', 'interface', '', 'type', '  TKidBase = class', '  protected', '    FSeen: Integer;', '  public', '    function Seen: Integer;',
    '  end;', '', 'implementation', '', 'function TKidBase.Seen: Integer;', 'begin', '  Result := FSeen;', 'end;', '', 'end.']));
  pFx.Put('fx\uKid.pas', Src(['unit uKid;', '', 'interface', '', 'uses', '  uKidBase;', '', 'type', '  TKid = class(TKidBase)', '  public', '    procedure Work;', '  end;', '',
    'procedure DriveKid(AKid: TKid);', '', 'implementation', '', 'var', '  Extra: Integer;', '', 'procedure TKid.Work;', 'begin', '  Extra := 1;', 'end;', '',
    'procedure DriveKid(AKid: TKid);', 'begin', '  if AKid <> nil then AKid.Work;', 'end;', '', 'end.']));
  pFx.Put('fx\uBase.pas', Src(['unit uBase;', '', 'interface', '', 'function BaseValue: Integer;', '', 'implementation', '', 'function BaseValue: Integer;', 'begin', '  Result := 1;', 'end;', '', 'end.']));
  for var U: string in ['uNear', 'uIfY'] do
    pFx.Put('fx\' + U + '.pas', Src(['unit ' + U + ';', '', 'interface', '', 'function ' + U + 'Value: Integer;', '', 'implementation', '', 'function ' + U + 'Value: Integer;', 'begin',
      '  Result := 7;', 'end;', '', 'end.']));
end;

{ The runner's Get-WorkWrites: the first row's writes_fields of the symbols named Work ('' = no row). }
function WorkWrites(const pWork, pDb: string): string;
begin
  var O: string:= TH2.Eng(pWork, ['sql', '--query', WritesQuery, '--db', TT4fDb.Guard(pDb), '--json']).Both;
  var M: TMatch:= TRegEx.Match(O, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

procedure TDLT4fs16V1523IncrIncrementalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-incr');
  var SavedCache: string:= GetEnvironmentVariable(RuleCacheVar);
  Winapi.Windows.SetEnvironmentVariable(RuleCacheVar, '0');
  try
    var Work: string:= Fx.Work;
    PutFixture(Fx);
    var FxDir: string:= Fx.P('fx');
    var Proj: string:= TPath.Combine(FxDir, 'Proj.dpr');
    var Base: string:= TT4fDb.Guard(Fx.P('base.sqlite'));
    Sleep(DelayBase);   // every fixture file older than the base run's parse stamp
    var OutBase: TDLProcResult:= TH2.Eng(Work, ['index', '--project', Proj, '--db', Base]);
    FRec.Add(IdBase, (OutBase.ExitCode = 0) and TFile.Exists(Base), OutBase.Both);
    FRec.Add(IdSanity, not TRegEx.IsMatch(WorkWrites(Work, Base), 'Extra', [roIgnoreCase]), 'writes_fields=''' + WorkWrites(Work, Base) + '''');

    // POSITIVE CONTROL: nothing changed -> the hosts are skipped and the database is unchanged.
    var DbN: string:= TT4fDb.Guard(Fx.P('n.sqlite'));
    TH2.CopyDb(Base, DbN);
    Sleep(DelayRun);
    var OutN: TDLProcResult:= TH2.Eng(Work, ['index', '--project', Proj, '--db', DbN]);
    var SkipN: Integer:= TH2.UpToDate(OutN.Both);
    FRec.Add(IdSkipN, SkipN >= MinSkipNothing, 'up-to-date=' + IntToStr(SkipN));
    var D: TH2Diff:= TH2.CompareDb(Work, DbN, Base);
    FRec.Add(IdSameN, D.Same, D.Text);
    TH2.RemoveDb(DbN);

    for var E: TEdit in Edits do
    begin
      var FileP: string:= TPath.Combine(FxDir, E.FileRel);
      var Dir: string:= TPath.GetDirectoryName(FileP);
      var NewDir: Boolean:= not TDirectory.Exists(Dir);
      var Keep: string:= TPath.Combine(Fx.Work, TPath.GetFileName(E.FileRel) + '.orig');
      var Had: Boolean:= TFile.Exists(FileP);
      if Had then TFile.Copy(FileP, Keep, True);
      try
        Sleep(DelayRun);   // the edit's mtime is a later second than the base parse
        if NewDir then TDirectory.CreateDirectory(Dir);
        if E.Find <> '' then Fx.Put('fx\' + E.FileRel, TFile.ReadAllText(FileP).Replace(E.Find, E.Repl))
        else Fx.Put('fx\' + E.FileRel, E.Text + #10);
        var DbC: string:= TT4fDb.Guard(Fx.P('c.sqlite'));
        var DbF: string:= TT4fDb.Guard(Fx.P('f.sqlite'));
        TH2.CopyDb(Base, DbC);
        TH2.RemoveDb(DbF);
        var OutC: TDLProcResult:= TH2.Eng(Work, ['index', '--project', Proj, '--db', DbC]);
        TH2.Eng(Work, ['index', '--project', Proj, '--db', DbF]);
        D:= TH2.CompareDb(Work, DbF, Base);
        FRec.Add(E.Name + SuffixControl, (not D.Same) and (D.Code = ExitDiffs), 'index_db_diff exit ' + IntToStr(D.Code));
        if E.Kid then
          FRec.Add(E.Name + SuffixKid, TRegEx.IsMatch(WorkWrites(Work, DbF), 'Extra', [roIgnoreCase]), 'writes_fields=''' + WorkWrites(Work, DbF) + '''');
        D:= TH2.CompareDb(Work, DbC, DbF);
        FRec.Add(E.Name + SuffixSame, D.Same, D.Text);
        var SkipC: Integer:= TH2.UpToDate(OutC.Both);
        FRec.Add(E.Name + SuffixSkip, SkipC >= MinSkipEdit, 'up-to-date=' + IntToStr(SkipC));
        TH2.RemoveDb(DbC);
        TH2.RemoveDb(DbF);
      finally
        if Had then TFile.Copy(Keep, FileP, True) else TFile.Delete(FileP);
        if NewDir then TDirectory.Delete(Dir, True);
      end;
    end;
  finally
    if SavedCache = '' then Winapi.Windows.SetEnvironmentVariable(RuleCacheVar, nil)
    else Winapi.Windows.SetEnvironmentVariable(RuleCacheVar, PChar(SavedCache));
    Fx.Free;
  end;
end;

procedure TDLT4fs16V1523IncrIncrementalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16V1523IncrIncrementalTest.T1V1523IncrIncrementalS16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [IdBase, IdSanity, IdSkipN, IdSameN];
  for var K: Integer:= 0 to High(EditNames) do
  begin
    Result:= Result + [EditNames[K] + SuffixControl];
    if K = High(EditNames) then Result:= Result + [EditNames[K] + SuffixKid];
    Result:= Result + [EditNames[K] + SuffixSame, EditNames[K] + SuffixSkip];
  end;
end;

initialization
  TC4Registry.Add('T1V1523IncrIncrementalS16Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs16V1523IncrIncrementalTest);

end.
