unit DLT.T4fs7.ServeMultidbWarningGuard;

/// <summary>Twin of run_serve_multidb_warning_guard.ps1: `serve` given more than one --db must SAY which databases it serves: with two --db the stderr names BOTH as served ("serving 2 database(s)") and calls none of them ignored; with one --db it stays quiet.</summary>
/// <remarks>Same 4 checks as the runner (1:1). Two one-unit trees are indexed by `index --all --config <manifest>` into genuine scratch DBs; each `serve` is spawned with EMPTY stdin (EOF at once: the notice is emitted before any request is read) via TT4fRpc.RunText, stderr read from the result. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_serve_multidb_warning_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7ServeMultidbWarningGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ServeMultidbWarningGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common;



procedure TDLT4fs7ServeMultidbWarningGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-mdb');
  try
    for var N: string in ['alpha', 'beta'] do
      Fx.Put(N + '\u' + N + '.pas', 'unit u' + N + ';'#10'interface'#10'implementation'#10'procedure P' + N + '; begin end;'#10'end.'#10);
    Fx.Put('manifest.drag-lint.json', '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": ['#10'    { "name": "SecAlpha", "db": "alpha.sqlite", "include": ["alpha"] },'#10 +
      '    { "name": "SecBeta",  "db": "beta.sqlite",  "include": ["beta"]  } ] }'#10'}');
    var DbA: string:= TT4fDb.Guard(Fx.P('out\alpha.sqlite'));
    var DbB: string:= TT4fDb.Guard(Fx.P('out\beta.sqlite'));
    TT3.Go(Fx, ['index', '--all', '--config', Fx.P('manifest.drag-lint.json'), '--jobs', '1']);
    Assert.IsTrue(TFile.Exists(DbA) and TFile.Exists(DbB), 'FATAL: index did not produce both DBs');
    var Two: string:= TT4fRpc.RunText(TT3.Exe, ['serve', '--db', DbA, '--db', DbB], '', Fx.Work, 30000).StdErr;  // dl:ok large-magic-number@f788 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check
    var One: string:= TT4fRpc.RunText(TT3.Exe, ['serve', '--db', DbA], '', Fx.Work, 30000).StdErr;  // dl:ok large-magic-number@9045 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check
    FRec.Add('the served list is emitted', TRegEx.IsMatch(Two, 'serving 2 database', [roIgnoreCase]), 'stderr: ' + Two);
    FRec.Add('and it NAMES both databases', Two.Contains('alpha.sqlite') and Two.Contains('beta.sqlite'), 'a list that does not say WHICH db is one the reader cannot act on');
    FRec.Add('and calls none of them ignored', not TRegEx.IsMatch(Two, 'only the first|ignor', [roIgnoreCase]), 'stderr: ' + Two);
    FRec.Add('a single --db produces no such warning', not TRegEx.IsMatch(One, 'only the first|ignor', [roIgnoreCase]), 'stderr: ' + One);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7ServeMultidbWarningGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7ServeMultidbWarningGuardTest.T1ServeMultidbWarningGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ServeMultidbWarningGuardCheck', ['the served list is emitted',
    'and it NAMES both databases',
    'and calls none of them ignored',
    'a single --db produces no such warning']);
  TDUnitX.RegisterTestFixture(TDLT4fs7ServeMultidbWarningGuardTest);

end.