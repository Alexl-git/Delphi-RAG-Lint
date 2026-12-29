unit DLT.V312speed.HoverRows;

/// <summary>The caller rows of a hover: their source lines are read after the list is cut, and the rows that are sent are the same (2.12).</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Two indexed units with more sites of one name than a hover shows.</summary>
  [TestFixture]
  [Category('v312speed')]
  TDLTV312HoverRowsTest = class
  public
    /// <summary>Cut first and read then gives row for row what read first and cut then gives: for a class that is named only behind the
    /// 200th site, where the text decides, for one that is named nowhere and for no name. Controls: the rows of 0 context lines have no
    /// text, the list is cut, and the lines are not empty.</summary>
    /// <param name="pTarget">The routine the hover is about.</param>
    /// <param name="pNamed">How many of the rows stand on a line that names its class; they come first.</param>
    [Test]
    [TestCase('class named late', 'uB.TLate.Create,5')]
    [TestCase('class named nowhere', 'uB.TNowhere.Create,0')]
    [TestCase('no class', 'Create,0')]
    procedure SameRows(const pTarget: string; pNamed: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Query.Callers,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.WorkDir;

const
  SITES = 150; { in each of the two units }
  LATE  = 5;
  DB    = 'h.sqlite';

function UnitText(const pName: string; pLate: Integer): string;
begin
  Result:= Format('unit %s;'#13#10'interface'#13#10'type'#13#10'  TLate = class'#13#10'  end;'#13#10'  TSoon = class'#13#10'  end;'#13#10'procedure P;'#13#10 +
    'implementation'#13#10'procedure P;'#13#10'var'#13#10'  O: TObject;'#13#10'begin'#13#10, [pName]) +
    DupeString('  O:= TSoon.Create;'#13#10, SITES - pLate) + DupeString('  O:= TLate.Create;'#13#10, pLate) + 'end;'#13#10'end.'#13#10;
end;

function AsText(const pRows: TQueryCallerRows): string;
begin
  var Lines: TArray<string>:= nil;
  for var R: TQueryCallerRow in pRows do
    Lines:= Lines + [Format('%s:%d %d %s %s [%s]', [R.FilePath, R.Line, R.EnclosingSymbolId, R.Mode, R.FullPath, R.CodeText])];
  Result:= string.Join(#10, Lines);
end;

procedure TDLTV312HoverRowsTest.SameRows(const pTarget: string; pNamed: Integer);
begin
  var Work: string:= TDLWorkDir.New('v312speed-hover');
  try
    TDirectory.CreateDirectory(TPath.Combine(Work, 'src'));
    TFile.WriteAllText(TPath.Combine(Work, 'src\uA.pas'), UnitText('uA', 0), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Work, 'src\uB.pas'), UnitText('uB', LATE), TEncoding.ASCII);
    var R: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(Work, 'src'), '--db', TPath.Combine(Work, DB), '--library-db', 'none'], Work);
    Assert.AreEqual(0, R.ExitCode, 'index: ' + R.StdErr);
    var Store: ISymbolStore:= TSQLiteSymbolStore.Create(TPath.Combine(Work, DB), True);
    try
      var NoBound: TQueryCallerRows:= nil;
      var Read: TQueryCallerRows:= NameCallersForName(Store, 'Create', 1);
      var Bare: TQueryCallerRows:= NameCallersForName(Store, 'Create', 0);
      Assert.AreEqual<Integer>(SITES * 2, Length(Read), 'control: every site');
      Assert.AreEqual<Integer>(Length(Read), Length(Bare));
      for var Row: TQueryCallerRow in Bare do Assert.AreEqual('', Row.CodeText, 'control: no text is read');
      Assert.IsTrue(CutBundleCallers(pTarget, NoBound, Read), 'control: cut');
      Assert.IsTrue(CutBundleCallers(pTarget, NoBound, Bare));
      FillCodeText(Bare);
      Assert.AreEqual<Integer>(BUNDLE_MAX_CALLERS, Length(Bare));
      Assert.AreEqual(AsText(Read), AsText(Bare));
      for var I: Integer:= 0 to High(Bare) do Assert.AreEqual(I < pNamed, Bare[I].CodeText = 'O:= TLate.Create;', Format('row %d: %s', [I, Bare[I].CodeText]));
    finally
      Store:= nil;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312HoverRowsTest);

end.
