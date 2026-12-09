unit DLT.T4fs16.V1522IncrppIncremental;

/// <summary>Twin of run_v1522_INCRPP_incremental.ps1: an incremental `index --project` must re-parse a host whose PREPROCESSOR INPUTS changed although its own bytes did not (INBOX-incremental-preproc-inputs, INCR18 part 1b). Two inputs the up-to-date test did not see: (1) an include the host could not resolve is created later (uB.pas: {$I incpp_opt.inc} missing, then created with {$DEFINE OPT_ON} so uOpt joins the uses); (2) a constant of ANOTHER unit read by the host's {$IF} changes (uIf.pas reads PP_LEVEL of uConsts.pas). Per edit: base index, the edit, C = base + incremental index, F = a fresh full index of the edited tree, C = F (index_db_diff, 0 differing rows); positive controls: the edit changes the full index (F differs from the base) and an incremental run with nothing changed still skips the hosts and leaves the DB unchanged.</summary>
/// <remarks>Twin of run_v1522_INCRPP_incremental.ps1, check for check (3 base checks + 3 per edit x 2 edits = 9 ids, the per-edit ids named by the runner's edit names; the up-to-date value in the label is the runner's `&lt;*&gt;`). Every index run is the private engine spawned with DRAGLINT_RULE_CACHE=0 for the whole run (set and restored); the same delays (1500 ms before the base run, 1100 ms before each later run / edit) keep every fixture file older than the parse stamp. Compare-Db spawns pwsh.exe on tools\measure\index_db_diff.ps1 as the runner does (PWSH-ALLOW-h2.tsv row). Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1522_INCRPP_incremental.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16V1522IncrppIncrementalTest = class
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
    procedure T1V1522IncrppIncrementalS16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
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
  end;

const
  RuleCacheVar = 'DRAGLINT_RULE_CACHE';
  IdBase = 'the base index ran';
  IdSkipN = 'nothing changed: the incremental run skips the unchanged hosts (up-to-date=<*>)';
  IdSameN = 'nothing changed: the incremental run leaves the database as it was (0 diff rows)';
  SuffixControl = ': POSITIVE CONTROL -- the edit changes the full index';
  SuffixSame = ': incremental = full index (0 diff rows)';
  SuffixSkip = ': the incremental run still skipped unaffected hosts (up-to-date=<*>)';
  EditNames: array[0..1] of string = ('create an include the host could not resolve', 'edit a constant another unit''s IF reads');
  DelayBase = 1500;
  DelayRun = 1100;
  MinSkipNothing = 6;
  MinSkipEdit = 4;
  ExitDiffs = 1;

function Edits: TArray<TEdit>;
begin
  SetLength(Result, 2);
  Result[0].Name:= EditNames[0];
  Result[0].FileRel:= 'incpp_opt.inc';
  Result[0].Text:= '{$DEFINE OPT_ON}';
  Result[1].Name:= EditNames[1];
  Result[1].FileRel:= 'uConsts.pas';
  Result[1].Find:= 'PP_LEVEL = 1;';
  Result[1].Repl:= 'PP_LEVEL = 2;';
end;

function Src(const pLines: array of string): string;
begin
  Result:= string.Join(#10, pLines) + #10;
end;

procedure PutFixture(pFx: TC4Fx);
begin
  pFx.Put('fx\Proj.dpr', Src(['program Proj;', '', 'uses', '  uMain in ''uMain.pas'';', '', 'begin', '  Run;', 'end.']));
  pFx.Put('fx\uMain.pas', Src(['unit uMain;', '', 'interface', '', 'procedure Run;', '', 'implementation', '', 'uses', '  uB, uIf;', '', 'procedure Run;', 'begin',
    '  ValueB;', '  ValueIf;', 'end;', '', 'end.']));
  // uB: its include does not exist yet.
  pFx.Put('fx\uB.pas', Src(['unit uB;', '', '{$I incpp_opt.inc}', '', 'interface', '', 'uses', '  uBase', '  {$IFDEF OPT_ON}, uOpt{$ENDIF}', '  ;', '', 'function ValueB: Integer;', '',
    'implementation', '', 'function ValueB: Integer;', 'begin', '  Result := BaseValue + 1;', 'end;', '', 'end.']));
  // uIf: an {$IF} on a constant of ANOTHER unit decides its uses clause -- no include involved.
  pFx.Put('fx\uIf.pas', Src(['unit uIf;', '', 'interface', '', 'uses', '  uConsts;', '', 'function ValueIf: Integer;', '', 'implementation', '', '{$IF PP_LEVEL > 1}', 'uses',
    '  uIfX;', '{$IFEND}', '', 'function ValueIf: Integer;', 'begin', '  Result := PP_LEVEL;', 'end;', '', 'end.']));
  pFx.Put('fx\uConsts.pas', Src(['unit uConsts;', '', 'interface', '', 'const', '  PP_LEVEL = 1;', '', 'implementation', '', 'end.']));
  pFx.Put('fx\uBase.pas', Src(['unit uBase;', '', 'interface', '', 'function BaseValue: Integer;', '', 'implementation', '', 'function BaseValue: Integer;', 'begin', '  Result := 1;', 'end;', '', 'end.']));
  for var U: string in ['uOpt', 'uIfX'] do
    pFx.Put('fx\' + U + '.pas', Src(['unit ' + U + ';', '', 'interface', '', 'function ' + U + 'Value: Integer;', '', 'implementation', '', 'function ' + U + 'Value: Integer;', 'begin',
      '  Result := 7;', 'end;', '', 'end.']));
end;

procedure TDLT4fs16V1522IncrppIncrementalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-incrpp');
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

    // POSITIVE CONTROL: nothing changed -> the hosts are skipped and the database is unchanged.
    var DbN: string:= TT4fDb.Guard(Fx.P('n.sqlite'));
    TH2.CopyDb(Base, DbN);
    Sleep(DelayRun);
    var OutN: TDLProcResult:= TH2.Eng(Work, ['index', '--project', Proj, '--db', DbN]);
    var SkipN: Integer:= TH2.UpToDate(OutN.Both);
    FRec.Add(IdSkipN, SkipN >= MinSkipNothing, 'up-to-date=' + IntToStr(SkipN));
    var D: TH2Diff:= TH2.CompareDb(Work, DbN, Base);
    FRec.Add(IdSameN, D.Same, D.Text);

    for var E: TEdit in Edits do
    begin
      var FileP: string:= TPath.Combine(FxDir, E.FileRel);
      var Keep: string:= TPath.Combine(Fx.Work, E.FileRel + '.orig');
      var Had: Boolean:= TFile.Exists(FileP);
      if Had then TFile.Copy(FileP, Keep, True);
      try
        Sleep(DelayRun);   // the edit's mtime is a later second than the base parse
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
        D:= TH2.CompareDb(Work, DbC, DbF);
        FRec.Add(E.Name + SuffixSame, D.Same, D.Text);
        var SkipC: Integer:= TH2.UpToDate(OutC.Both);
        FRec.Add(E.Name + SuffixSkip, SkipC >= MinSkipEdit, 'up-to-date=' + IntToStr(SkipC));
      finally
        if Had then TFile.Copy(Keep, FileP, True) else TFile.Delete(FileP);
      end;
    end;
  finally
    if SavedCache = '' then Winapi.Windows.SetEnvironmentVariable(RuleCacheVar, nil)
    else Winapi.Windows.SetEnvironmentVariable(RuleCacheVar, PChar(SavedCache));
    Fx.Free;
  end;
end;

procedure TDLT4fs16V1522IncrppIncrementalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16V1522IncrppIncrementalTest.T1V1522IncrppIncrementalS16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [IdBase, IdSkipN, IdSameN];
  for var N: string in EditNames do
    Result:= Result + [N + SuffixControl, N + SuffixSame, N + SuffixSkip];
end;

initialization
  TC4Registry.Add('T1V1522IncrppIncrementalS16Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs16V1522IncrppIncrementalTest);

end.
