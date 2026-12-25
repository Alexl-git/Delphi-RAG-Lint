unit DLT.V280demo28.Show;

/// <summary>--show of the 2.7 / 2.8 reading verbs, and ask thread-map without a target.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Pure cases for DRagLint.Console.Show, and one engine run.</summary>
  [TestFixture]
  [Category('v280demo28')]
  TDLTV280Demo28ShowTest = class
  public
    /// <summary>flow runs with the open index and its own flags.</summary>
    [Test] procedure Flow_Runs;
    /// <summary>font-report gets the project, never --db, which it does not have.</summary>
    [Test] procedure FontReport_GetsTheProject;
    /// <summary>site is a page: the console chooses the output folder; a named --output is refused.</summary>
    [Test] procedure Site_IsAPage;
    /// <summary>query border-links runs with its filters.</summary>
    [Test] procedure BorderLinks_Runs;
    /// <summary>font-replace and every flag that writes stay refused.</summary>
    [Test] procedure Writers_StayRefused;
    /// <summary>ask thread-map without --target lists all thread entries.</summary>
    [Test] procedure ThreadMap_WithoutATargetListsAll;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DRagLint.Console.Show;

const
  DB = 'C:\My Work\App.sqlite';
  PROJECT = 'C:\My Work\App.dproj';

procedure TDLTV280Demo28ShowTest.Flow_Runs;
var
  Plan: TDLShowPlan;
begin
  Plan := PlanShow('flow --from btnSaveClick --min-confidence medium --only-project', PROJECT, DB);
  Assert.AreEqual('', Plan.Refusal);
  Assert.AreEqual('flow --from btnSaveClick --min-confidence medium --only-project --db "' + DB + '"', Plan.Args);
  Assert.IsTrue(Plan.View = svText, 'text');
end;

procedure TDLTV280Demo28ShowTest.FontReport_GetsTheProject;
var
  Plan: TDLShowPlan;
begin
  Plan := PlanShow('font-report --places', PROJECT, DB);
  Assert.AreEqual('', Plan.Refusal);
  Assert.AreEqual('font-report --places --project "' + PROJECT + '"', Plan.Args);
  Assert.AreEqual('font-report --root C:\src', PlanShow('font-report --root C:\src', PROJECT, DB).Args);
end;

procedure TDLTV280Demo28ShowTest.Site_IsAPage;
var
  Plan: TDLShowPlan;
begin
  Plan := PlanShow('site --source', PROJECT, DB);
  Assert.AreEqual('', Plan.Refusal);
  Assert.AreEqual('site --source --db "' + DB + '"', Plan.Args);
  Assert.IsTrue(Plan.View = svPage, 'a page');
  Assert.Contains(PlanShow('site --output C:\x', PROJECT, DB).Refusal, 'flag');
end;

procedure TDLTV280Demo28ShowTest.BorderLinks_Runs;
begin
  Assert.AreEqual('', PlanShow('query border-links --group all --only unhandled', PROJECT, DB).Refusal);
end;

procedure TDLTV280Demo28ShowTest.Writers_StayRefused;
begin
  Assert.AreNotEqual('', PlanShow('font-replace --from A --to B', PROJECT, DB).Refusal, 'font-replace');
  Assert.Contains(PlanShow('font-report --html --output C:\x.html', PROJECT, DB).Refusal, 'flag');
  Assert.Contains(PlanShow('flow --from X --apply', PROJECT, DB).Refusal, 'flag');
end;

procedure TDLTV280Demo28ShowTest.ThreadMap_WithoutATargetListsAll;
const
  CRLF_ = #13#10;
  UNIT_TEXT = 'unit uWork;' + CRLF_ + 'interface' + CRLF_ + 'uses System.Classes;' + CRLF_ +
    'type TWork = class(TThread)' + CRLF_ + 'protected procedure Execute; override; end;' + CRLF_ +
    'implementation' + CRLF_ + 'procedure TWork.Execute;' + CRLF_ + 'begin' + CRLF_ + 'end;' + CRLF_ + 'end.' + CRLF_;
var
  Dir, Db_: string;
begin
  Dir := TPath.Combine(TPath.GetTempPath, 'dlt-v280demo28-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(Dir);
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'uWork.pas'), UNIT_TEXT, TEncoding.ASCII);
    Db_ := TPath.Combine(Dir, 'w.sqlite');
    TDLProcess.Run(TDLPaths.EngineExe, ['index', Dir, '--db', Db_], Dir);
    var R := TDLProcess.Run(TDLPaths.EngineExe, ['ask', 'thread-map', '--db', Db_], Dir);
    Assert.AreEqual(0, R.ExitCode, R.StdOut);
    Assert.Contains(R.StdOut, '1 thread entries');
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Demo28ShowTest);
end.
