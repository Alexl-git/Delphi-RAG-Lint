unit DLT.DocCache.PerDb;

/// <summary>FIX165b: the in-process `document` verb must not carry run-level fact memos
/// from one --db into the next. INBOX-2026-12-03-document-cache-not-reset-per-db.</summary>
/// <remarks>The memos of Doc.Facts / Doc.SymbolFacts are keyed by (store interface
/// pointer, symbol id). A host that runs `document` against database A and then against
/// database B in one process gets B's store at A's freed address and the same ids, so B's
/// callers came back as A's. The test builds two tiny fixture databases whose Target
/// routine has the same qualified name and different callers, runs `document` in-process
/// on A and then on B (and the reverse), and requires each run to name ITS OWN callers.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Two databases, one process, one document verb.</summary>
  [TestFixture]
  [Category('doccache')]
  TDocCachePerDbTests = class
  public
    /// <summary>A then B: B must list CallerBeta and CallerGamma, never CallerAlpha.</summary>
    [Test]
    procedure SecondDbReturnsItsOwnCallers;
    /// <summary>B then A: A must list CallerAlpha, never CallerBeta.</summary>
    [Test]
    procedure ReverseOrderReturnsItsOwnCallers;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Temp;

const
  SRC_A =
    'unit UnitX;'#13#10#13#10'interface'#13#10#13#10'procedure Target;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Target;'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'procedure CallerAlpha;'#13#10'begin'#13#10'  Target;'#13#10'end;'#13#10#13#10'end.'#13#10;
  SRC_B =
    'unit UnitX;'#13#10#13#10'interface'#13#10#13#10'procedure Target;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Pad1;'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'procedure Pad2;'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'procedure Target;'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'procedure CallerBeta;'#13#10'begin'#13#10'  Target;'#13#10'end;'#13#10#13#10 +
    'procedure CallerGamma;'#13#10'begin'#13#10'  Target;'#13#10'end;'#13#10#13#10'end.'#13#10;

/// <summary>Writes pSource as UnitX.pas under pRoot\pName and indexes it into pRoot\pName.sqlite.</summary>
/// <returns>The database path.</returns>
function MakeDb(const pRoot, pName, pSource: string): string;
var
  LDir: string;
  LRun: TDLRunResult;
begin
  LDir:= TPath.Combine(pRoot, pName);
  Assert.IsTrue(ForceDirectories(LDir), 'create ' + LDir);
  TFile.WriteAllText(TPath.Combine(LDir, 'UnitX.pas'), pSource, TEncoding.ANSI);
  Result:= TPath.Combine(pRoot, pName + '.sqlite');
  LRun:= TDLEngine.Run(['index', LDir, '--db', Result], pRoot);
  Assert.AreEqual(0, LRun.ExitCode, 'index ' + pName + ': ' + LRun.Both);
end;

/// <summary>Runs `document --qname UnitX.Target --db pDb` in this process.</summary>
/// <returns>stdout of the run.</returns>
function DocumentTarget(const pRoot, pDb: string): string;
var
  LRun: TDLRunResult;
begin
  LRun:= TDLEngine.Run(['document', '--qname', 'UnitX.Target', '--db', pDb], pRoot);
  Assert.AreEqual(0, LRun.ExitCode, 'document: ' + LRun.Both);
  Result:= LRun.StdOut;
end;

/// <summary>Indexes A and B, runs document on pFirstA's database first and then on the other.</summary>
/// <param name="pAFirst">True: A then B; False: B then A.</param>
/// <returns>stdout of the SECOND run.</returns>
function SecondRunOutput(pAFirst: Boolean): string;
var
  LRoot, LDbA, LDbB: string;
begin
  LRoot:= TDLTemp.NewTestDir('DocCachePerDb', 'second-run');
  try
    LDbA:= MakeDb(LRoot, 'A', SRC_A);
    LDbB:= MakeDb(LRoot, 'B', SRC_B);
    if pAFirst then
    begin
      DocumentTarget(LRoot, LDbA);
      Result:= DocumentTarget(LRoot, LDbB);
    end
    else
    begin
      DocumentTarget(LRoot, LDbB);
      Result:= DocumentTarget(LRoot, LDbA);
    end;
  finally
    { One brief try: the in-process engine may still hold a DB here (INPROC); the test scope's end retries. }
    TDLTemp.DeleteTree(LRoot, 1);
  end;
end;

procedure TDocCachePerDbTests.SecondDbReturnsItsOwnCallers;
var
  LOutB: string;
begin
  LOutB:= SecondRunOutput(True);
  Assert.Contains(LOutB, 'CallerBeta', 'B lists its own caller');
  Assert.Contains(LOutB, 'CallerGamma', 'B lists its own second caller');
  Assert.DoesNotContain(LOutB, 'CallerAlpha', 'B must not list A''s caller');
end;

procedure TDocCachePerDbTests.ReverseOrderReturnsItsOwnCallers;
var
  LOutA: string;
begin
  LOutA:= SecondRunOutput(False);
  Assert.Contains(LOutA, 'CallerAlpha', 'A lists its own caller');
  Assert.DoesNotContain(LOutA, 'CallerBeta', 'A must not list B''s caller');
end;
initialization
  TDUnitX.RegisterTestFixture(TDocCachePerDbTests);

end.
