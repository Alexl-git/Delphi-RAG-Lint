unit DLT.T2a2.BareExceptAnchor;

/// <summary>bare-except anchors on the `except` keyword (not on the handler's first statement), an ordinary
/// trailing comment on the `except` line does NOT silence it, exactly the three bare handlers are reported, and an
/// empty handler is still empty-except.</summary>
/// <remarks>Twin of tests\autotest\run_bare_except_anchor.ps1 (6 checks -> 6 tests, same expectations; the rows are
/// derived from the fixture, never hard-coded). Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_bare_except_anchor.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2BareExceptAnchorTest = class
  strict private
    FWork: string;
    FOut: string;
    FRows: TArray<Integer>;
    FRowBare: Integer;
    FRowLineCmt: Integer;
    FRowBraceCmt: Integer;
    FRowEmptyStmt: Integer;
    function Has(pRow: Integer): Boolean;
  public
    /// <summary>Writes the fixture, derives its anchor rows, lints it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Anchored on the except keyword.</summary>
    [Test] procedure AnchoredOnExceptKeyword;
    /// <summary>NOT anchored on the handler's first statement.</summary>
    [Test] procedure NotAnchoredOnStatement;
    /// <summary>A trailing // comment does not silence the rule.</summary>
    [Test] procedure LineCommentDoesNotSilence;
    /// <summary>A trailing { } comment does not silence the rule.</summary>
    [Test] procedure BraceCommentDoesNotSilence;
    /// <summary>Exactly 3 bare-except findings (empty + typed handlers excluded).</summary>
    [Test] procedure ExactlyThreeFindings;
    /// <summary>Empty handler still reported as empty-except, not bare-except.</summary>
    [Test] procedure EmptyHandlerStillEmptyExcept;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2a2;

function TT2a2BareExceptAnchorTest.Has(pRow: Integer): Boolean;
begin
  Result:= False;
  for var R: Integer in FRows do
    if R = pRow then
      Exit(True);
end;

procedure TT2a2BareExceptAnchorTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2bareexcept');
  var File_: string:= TPath.Combine(FWork, 'uBareExceptAnchor.pas');
  TDLWorkDir.WriteAsciiCrlf(File_, TT2.Join([
    'unit uBareExceptAnchor;',
    'interface',
    'procedure Bare;',
    'procedure BareLineComment;',
    'procedure BareBraceComment;',
    'procedure EmptyHandler;',
    'procedure TypedHandler;',
    'implementation',
    '',
    'procedure Bare;',
    'begin',
    '  try',
    '    Writeln(''a'');',
    '  except',
    '    Writeln(''b'');',
    '  end;',
    'end;',
    '',
    'procedure BareLineComment;',
    'begin',
    '  try',
    '    Writeln(''a'');',
    '  except // an ordinary comment, NOT a dl:ok marker',
    '    Writeln(''b'');',
    '  end;',
    'end;',
    '',
    'procedure BareBraceComment;',
    'begin',
    '  try',
    '    Writeln(''a'');',
    '  except { an ordinary brace comment }',
    '    Writeln(''b'');',
    '  end;',
    'end;',
    '',
    'procedure EmptyHandler;',
    'begin',
    '  try',
    '    Writeln(''a'');',
    '  except',
    '  end;',
    'end;',
    '',
    'procedure TypedHandler;',
    'begin',
    '  try',
    '    Writeln(''a'');',
    '  except',
    '    on E: Exception do Writeln(''b'');',
    '  end;',
    'end;',
    '',
    'end.'
    ]));
  var Src: TArray<string>:= TT2.SplitLines(TFile.ReadAllText(File_));
  FRowBare:= 0;
  for var I: Integer:= 0 to High(Src) do
    if TT2.RxCs(Src[I], '^\s*except\s*$') then
    begin
      FRowBare:= I + 1;
      Break;
    end;
  FRowLineCmt:= TT2.RowOf(Src, 'except // an ordinary comment');
  FRowBraceCmt:= TT2.RowOf(Src, 'except { an ordinary brace comment }');
  FRowEmptyStmt:= TT2.RowOf(Src, 'Writeln(''b'');');
  FOut:= TDLEngine.Run(['lint', File_, '--rules-dir', TDLPaths.Repo('rules')], FWork).Both;
  var Rows: TList<Integer>:= TList<Integer>.Create;
  try
    for var M: TMatch in TRegEx.Matches(FOut, 'uBareExceptAnchor\.pas:(\d+):\d+\s+\[info\]\s+bare-except') do
      Rows.Add(StrToInt(M.Groups[1].Value));
    Rows.Sort;
    FRows:= Rows.ToArray;
  finally
    Rows.Free;
  end;
  Assert.IsTrue((FRowBare > 0) and (FRowLineCmt > 0) and (FRowBraceCmt > 0), 'fixture anchors found');
end;

procedure TT2a2BareExceptAnchorTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2BareExceptAnchorTest.AnchoredOnExceptKeyword;
begin
  Assert.IsTrue(Has(FRowBare), 'row ' + IntToStr(FRowBare) + ' in: ' + FOut);
end;

procedure TT2a2BareExceptAnchorTest.NotAnchoredOnStatement;
begin
  Assert.IsFalse(Has(FRowEmptyStmt), 'row ' + IntToStr(FRowEmptyStmt));
end;

procedure TT2a2BareExceptAnchorTest.LineCommentDoesNotSilence;
begin
  Assert.IsTrue(Has(FRowLineCmt), 'row ' + IntToStr(FRowLineCmt));
end;

procedure TT2a2BareExceptAnchorTest.BraceCommentDoesNotSilence;
begin
  Assert.IsTrue(Has(FRowBraceCmt), 'row ' + IntToStr(FRowBraceCmt));
end;

procedure TT2a2BareExceptAnchorTest.ExactlyThreeFindings;
begin
  Assert.AreEqual(3, Integer(Length(FRows)), 'bare-except findings');
end;

procedure TT2a2BareExceptAnchorTest.EmptyHandlerStillEmptyExcept;
begin
  Assert.IsTrue(TT2.Rx(FOut, '\[warning\]\s+empty-except'), FOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BareExceptAnchorTest);

end.
