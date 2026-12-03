unit DLT.CR.TypeUseUsesOrder;

/// <summary>A type_use of a name two used units both declare binds the type of the LAST unit in the uses
/// order (Delphi's rule), per uses section: an implementation `uses` shadows the interface one, and an own
/// declaration shadows every used unit.</summary>
/// <remarks>Twin of tests\callresolve\run_type_use_uses_order.ps1 (8 checks -> 8 tests, same expectations).
/// The old runner wrote its fixtures from here-strings; the twin writes the same units (UA, UB, uOne, uOne2,
/// uSplit, uSolo, uOwn, App.dpr). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_type_use_uses_order.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrTypeUseUsesOrderTest = class
  strict private
    FWork: string;
    FDbBuilt: Boolean;
    FFile: TArray<string>;
    FTarget: TArray<string>;
    function Mention(const pFile: string; pLast: Boolean): string;
    procedure WriteConsumer(const pName, pIntfUses, pImplUses: string);
  public
    /// <summary>Writes the fixture units, indexes the project and reads the TPair mentions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V index built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>V the TPair mentions were read (&gt;= 9).</summary>
    [Test] procedure MentionsRead;
    /// <summary>A1 uOne (uses UA, UB) local P: TPair -> UB.TPair.</summary>
    [Test] procedure A1LastUsedWins;
    /// <summary>A2 uOne2 (uses UB, UA) local P: TPair -> UA.TPair.</summary>
    [Test] procedure A2OrderFlipped;
    /// <summary>A3 uSplit interface mention (the implementation uses UB is not visible yet) -> UA.TPair.</summary>
    [Test] procedure A3InterfaceMentionSeesInterfaceUses;
    /// <summary>A3 uSplit implementation mention (the implementation uses UB shadows UA) -> UB.TPair.</summary>
    [Test] procedure A3ImplementationUsesShadows;
    /// <summary>A4 CONTROL uSolo (uses UA) -> UA.TPair.</summary>
    [Test] procedure A4SoloControl;
    /// <summary>A5 CONTROL uOwn own TPair shadows UA / UB -> uOwn.TPair.</summary>
    [Test] procedure A5OwnDeclarationShadows;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

const
  MIN_MENTIONS = 9;
  CRLF = #13#10;

procedure TDLCrTypeUseUsesOrderTest.WriteConsumer(const pName, pIntfUses, pImplUses: string);
begin
  var Iu: string:= if pIntfUses <> '' then 'uses ' + pIntfUses + ';' + CRLF else '';
  var Mu: string:= if pImplUses <> '' then 'uses ' + pImplUses + ';' + CRLF else '';
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, pName + '.pas'),
    'unit ' + pName + ';' + CRLF + 'interface' + CRLF + Iu + 'procedure GoIntf(const A: TPair);' + CRLF +
    'procedure GoImpl;' + CRLF + 'implementation' + CRLF + Mu + 'procedure GoIntf(const A: TPair);' + CRLF +
    'begin' + CRLF + 'end;' + CRLF + 'procedure GoImpl;' + CRLF + 'var' + CRLF + '  P: TPair;' + CRLF +
    'begin' + CRLF + '  P.K:= 1;' + CRLF + 'end;' + CRLF + 'end.' + CRLF);
end;

function TDLCrTypeUseUsesOrderTest.Mention(const pFile: string; pLast: Boolean): string;
begin
  Result:= '<none>';
  for var I: Integer:= 0 to High(FFile) do
    if FFile[I] = pFile then
    begin
      Result:= FTarget[I];
      if not pLast then
        Exit;
    end;
end;

procedure TDLCrTypeUseUsesOrderTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('typeuseorder');
  for var U: string in ['UA', 'UB'] do
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, U + '.pas'),
      'unit ' + U + ';' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TPair = record' + CRLF + '    K: Integer;' + CRLF +
      '  end;' + CRLF + 'implementation' + CRLF + 'end.' + CRLF);
  WriteConsumer('uOne', 'UA, UB', '');
  WriteConsumer('uOne2', 'UB, UA', '');
  WriteConsumer('uSplit', 'UA', 'UB');
  WriteConsumer('uSolo', 'UA', '');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uOwn.pas'),
    'unit uOwn;' + CRLF + 'interface' + CRLF + 'uses UA, UB;' + CRLF + 'type' + CRLF + '  TPair = record' + CRLF +
    '    V: Integer;' + CRLF + '  end;' + CRLF + 'procedure GoOwn;' + CRLF + 'implementation' + CRLF + 'procedure GoOwn;' + CRLF +
    'var' + CRLF + '  P: TPair;' + CRLF + 'begin' + CRLF + '  P.V:= 1;' + CRLF + 'end;' + CRLF + 'end.' + CRLF);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'App.dpr'),
    'program App;' + CRLF + 'uses' + CRLF + '  UA in ''UA.pas'',' + CRLF + '  UB in ''UB.pas'',' + CRLF +
    '  uOne in ''uOne.pas'',' + CRLF + '  uOne2 in ''uOne2.pas'',' + CRLF + '  uSplit in ''uSplit.pas'',' + CRLF +
    '  uSolo in ''uSolo.pas'',' + CRLF + '  uOwn in ''uOwn.pas'';' + CRLF + 'begin' + CRLF + 'end.' + CRLF);
  var Db: string:= TPath.Combine(FWork, 'app.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', Db], FWork);
  FDbBuilt:= TFile.Exists(Db);
  var R: TDLSqlResult:= TCR.Sql(Db, FWork,
    'SELECT f.path AS p, r.start_line AS ln, coalesce(s.qualified_name,'''') AS q FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''type_use'' AND r.name_text = ''TPair'' ORDER BY f.path, r.start_line');
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    FFile:= FFile + [TPath.GetFileNameWithoutExtension(R.Cell(I, 'p'))];
    FTarget:= FTarget + [R.Cell(I, 'q')];
  end;
end;

procedure TDLCrTypeUseUsesOrderTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrTypeUseUsesOrderTest.IndexBuilt;
begin
  Assert.IsTrue(FDbBuilt, 'index not built');
end;

procedure TDLCrTypeUseUsesOrderTest.MentionsRead;
begin
  Assert.IsTrue(Length(FFile) >= MIN_MENTIONS, 'mentions=' + IntToStr(Length(FFile)));
end;

procedure TDLCrTypeUseUsesOrderTest.A1LastUsedWins;
begin
  Assert.IsTrue(Mention('uOne', True) = 'UB.TPair', 'got ' + Mention('uOne', True));
end;

procedure TDLCrTypeUseUsesOrderTest.A2OrderFlipped;
begin
  Assert.IsTrue(Mention('uOne2', True) = 'UA.TPair', 'got ' + Mention('uOne2', True));
end;

procedure TDLCrTypeUseUsesOrderTest.A3InterfaceMentionSeesInterfaceUses;
begin
  Assert.IsTrue(Mention('uSplit', False) = 'UA.TPair', 'got ' + Mention('uSplit', False));
end;

procedure TDLCrTypeUseUsesOrderTest.A3ImplementationUsesShadows;
begin
  Assert.IsTrue(Mention('uSplit', True) = 'UB.TPair', 'got ' + Mention('uSplit', True));
end;

procedure TDLCrTypeUseUsesOrderTest.A4SoloControl;
begin
  Assert.IsTrue(Mention('uSolo', True) = 'UA.TPair', 'got ' + Mention('uSolo', True));
end;

procedure TDLCrTypeUseUsesOrderTest.A5OwnDeclarationShadows;
begin
  Assert.IsTrue(Mention('uOwn', True) = 'uOwn.TPair', 'got ' + Mention('uOwn', True));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrTypeUseUsesOrderTest);

end.
