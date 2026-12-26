unit DLT.V290scmfind29.Search;

/// <summary>`query --scm` and `query --pattern`: the places by line, what must not be found, the messages of a wrong query and the
/// choice of the files.</summary>
/// <remarks>Category v290scmfind29. A fixture line that is to be found ends in a comment that names its pattern, `// except` for
/// example; the expected lines are read from those comments.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v290scmfind29')]
  TDLV290ScmFindTest = class
  strict private
    FW: TD4Fx;
    function Query(const pArgs: array of string): TDLRunResult;
    function InFile(const pQuery: string): string;
    class function Marked(const pMark: string): string;
    class function LinesOf(const pRun: TDLRunResult): string;
    procedure CheckPattern(const pPattern, pName, pMark: string);
    procedure CheckRefused(const pArgs: array of string; const pTexts: array of string);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A call in a plain except part, in a handler, in its else part, nested deeper, with and without brackets.</summary>
    [Test] procedure CallInsideExcept;
    /// <summary>A finally part; not the protected part.</summary>
    [Test] procedure CallInsideFinally;
    /// <summary>The bodies of all loops and the conditions of while and repeat; not the bounds and the list of a for.</summary>
    [Test] procedure CallInsideLoop;
    /// <summary>The body of a with; not its list.</summary>
    [Test] procedure CallInsideWith;
    /// <summary>Qualified, generic, inherited and escaped calls; not a declaration, a text, a comment, an address or a target.</summary>
    [Test] procedure CallByName;
    /// <summary>Every shape of the left side.</summary>
    [Test] procedure AssignmentByName;
    /// <summary>Without --name a pattern finds every call of the part.</summary>
    [Test] procedure PatternWithoutName;
    /// <summary>An own query with a predicate; the text form gives path:line:col and the source line.</summary>
    [Test] procedure OwnQueryAsText;
    /// <summary>The query from a file.</summary>
    [Test] procedure OwnQueryFromFile;
    /// <summary>One JSON object with the place and its end.</summary>
    [Test] procedure JsonDocument;
    /// <summary>--limit shortens the list and says so; the total stays.</summary>
    [Test] procedure LimitIsSaid;
    /// <summary>A syntax error, an unknown node, field, capture and predicate: line, column and a mark under the place.</summary>
    [Test] procedure WrongQueryNamesThePlace;
    /// <summary>Wrong use of the flags: exit 2, nothing on stdout.</summary>
    [Test] procedure WrongUsage;
    /// <summary>--db reads all units, --in picks among them by name and by mask.</summary>
    [Test] procedure FilesOfAnIndex;
    /// <summary>A file that is gone is named; without a place the answer is not "none".</summary>
    [Test] procedure MissingFileIsNamed;
    /// <summary>Code of an inactive branch is not found; --no-preprocess finds it.</summary>
    [Test] procedure InactiveBranch;
    /// <summary>Columns count characters behind a letter that takes two bytes.</summary>
    [Test] procedure ColumnBehindUmlaut;
    /// <summary>No place = exit 1.</summary>
    [Test] procedure NothingFound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

const
  UNIT_MAIN: array[0..95] of string = (
    'unit uMain;',
    'interface',
    'type',
    '  TBox = class(TObject)',
    '  private',
    '    FCount: Integer;',
    '    FItems: array of Integer;',
    '  public',
    '    constructor Create;',
    '    procedure Free;',
    '    procedure Fill<T>(const pValue: T);',
    '    procedure Run(pBox: TBox);',
    '    property Count: Integer read FCount write FCount;',
    '  end;',
    'implementation',
    'constructor TBox.Create;',
    'begin',
    '  inherited Create; // create',
    'end;',
    'procedure TBox.Free;',
    'begin',
    'end;',
    'procedure TBox.Fill<T>(const pValue: T);',
    'begin',
    'end;',
    'procedure TBox.Run(pBox: TBox);',
    'var',
    '  B: TBox;',
    '  I: Integer;',
    '  P: TProc;',
    'begin',
    '  B := TBox.Create; // create',
    '  try',
    '    B.Free;',
    '    try',
    '      pBox.Free;',
    '    except',
    '      B.Free; // except',
    '    end;',
    '  except',
    '    on E: EAbort do B.Free(); // except',
    '    on E: Exception do',
    '    begin',
    '      if I > 0 then pBox.Items[1].free; // except',
    '      { B.Free } Writeln(''B.Free'');',
    '    end;',
    '    else',
    '      Free; // except',
    '  end;',
    '  B.Free;',
    '  try',
    '    B.Free;',
    '  finally',
    '    B.Free; // finally',
    '  end;',
    '  for I := 0 to B.Next do // -',
    '    B.Next; // loop',
    '  for B in pBox.Next do // -',
    '  begin',
    '    B.Next(1); // loop',
    '  end;',
    '  while B.Next > 0 do // loop',
    '    Inc(I);',
    '  repeat',
    '    I := B.Next; // loop',
    '  until B.Next = 0; // loop',
    '  B.Next;',
    '  with B.Next do // -',
    '    Next; // with',
    '  B.Fill<Integer>(1); // fill',
    '  Fill<string>(''''); // fill',
    '  B.&Fill<Integer>(2); // fill',
    '  P := @B.Fill;',
    '  B.Fill := 3;',
    '  FCount := 1; // assign',
    '  B.FCount := FCount; // assign',
    '  Self.FCount[I] := 2; // assign',
    '  FCount[I] := 2; // assign',
    '  var FCount := 5; // assign',
    '  var FCount: Integer := 6; // assign',
    '  I := FCount;',
    '  B.FCount.X := 1;',
    '  if FCount = 1 then Exit;',
    '  {$IFDEF NEVER_DEFINED}',
    '  Hidden(1);',
    '  {$ELSE}',
    '  Shown(1);',
    '  {$ENDIF}',
    '  with pBox do',
    '    with B do',
    '      Exit;',
    'end;',
    '',
    '',
    '',
    'end.');

procedure TDLV290ScmFindTest.SetupFixture;
begin
  FW:= TD4.NewFx('scmfind29');
  TD4.Put(FW, 'uMain.pas', UNIT_MAIN);
  TD4.Put(FW, 'uOther.pas', ['unit uOther;', 'interface', 'implementation', 'procedure Go;', 'begin', '  Shown(2);', 'end;', 'end.']);
  TD4.Put(FW, 'uGone.pas', ['unit uGone;', 'interface', 'implementation', 'procedure Zed;', 'begin', '  OnlyHere(3);', 'end;', 'end.']);
  Assert.AreEqual(0, TD4.Reindex(FW), 'index of the fixture');
  TFile.Delete(TPath.Combine(FW.Dir, 'uGone.pas'));
end;

procedure TDLV290ScmFindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

function TDLV290ScmFindTest.Query(const pArgs: array of string): TDLRunResult;
begin
  var All: TArray<string>:= ['query'];
  for var A: string in pArgs do All:= All + [A];
  Result:= TDLEngine.Run(All, FW.Dir);
end;

{ The --scm value for a query with double quotes, which the tester cannot pass on a command line. }
function TDLV290ScmFindTest.InFile(const pQuery: string): string;
begin
  Result:= '@quoted.scm';
  TFile.WriteAllText(TPath.Combine(FW.Dir, 'quoted.scm'), pQuery);
end;

class function TDLV290ScmFindTest.Marked(const pMark: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(UNIT_MAIN) do
    if UNIT_MAIN[I].EndsWith('// ' + pMark) then Result:= Result + ' ' + IntToStr(I + 1);
end;

class function TDLV290ScmFindTest.LinesOf(const pRun: TDLRunResult): string;
begin
  Result:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pRun.StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, 'no JSON object: ' + pRun.Both);
    for var Hit: TJSONValue in Doc.GetValue<TJSONArray>('hits') do Result:= Result + ' ' + Hit.GetValue<string>('line');  // dl:ok concat-in-loop@56f6 -- REVIEWED 2026-12-25 SCMFIND29: a handful of fixture rows
  finally
    Doc.Free;
  end;
end;

procedure TDLV290ScmFindTest.CheckPattern(const pPattern, pName, pMark: string);
begin
  Assert.AreNotEqual('', Marked(pMark), 'the fixture marks no line');
  Assert.AreEqual(Marked(pMark), LinesOf(Query(['--pattern', pPattern, '--name', pName, '--in', 'uMain.pas', '--json'])));
end;

procedure TDLV290ScmFindTest.CheckRefused(const pArgs: array of string; const pTexts: array of string);
begin
  var Run: TDLRunResult:= Query(pArgs);
  Assert.AreEqual(2, Run.ExitCode, Run.Both);
  Assert.AreEqual('', Run.StdOut.Trim, 'stdout');
  for var T: string in pTexts do Assert.Contains(Run.StdErr, T);
end;

procedure TDLV290ScmFindTest.CallInsideExcept;
begin
  CheckPattern('call-inside-except', 'Free', 'except');
end;

procedure TDLV290ScmFindTest.CallInsideFinally;
begin
  CheckPattern('call-inside-finally', 'FREE', 'finally');
end;

procedure TDLV290ScmFindTest.CallInsideLoop;
begin
  CheckPattern('call-inside-loop', 'Next', 'loop');
end;

procedure TDLV290ScmFindTest.CallInsideWith;
begin
  CheckPattern('call-inside-with', 'Next', 'with');
end;

procedure TDLV290ScmFindTest.CallByName;
begin
  CheckPattern('call', 'Fill', 'fill');
  CheckPattern('call', 'Create', 'create');
end;

procedure TDLV290ScmFindTest.AssignmentByName;
begin
  CheckPattern('assignment', 'FCount', 'assign');
end;

procedure TDLV290ScmFindTest.PatternWithoutName;
begin
  Assert.AreEqual(Marked('finally'), LinesOf(Query(['--pattern', 'call-inside-finally', '--in', 'uMain.pas', '--json'])));
end;

procedure TDLV290ScmFindTest.OwnQueryAsText;
begin
  var Run: TDLRunResult:= Query(['--scm', InFile('((exprCall entity: (identifier) @n) (#eq? @n "Shown"))'), '--in', 'uMain.pas']);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'uMain.pas:87:3  Shown(1);');
  Assert.Contains(Run.StdOut, '1 place(s) in 1 file(s); 1 file(s) searched');
end;

procedure TDLV290ScmFindTest.OwnQueryFromFile;
begin
  TFile.WriteAllText(TPath.Combine(FW.Dir, 'nested.scm'), '; a with in a with'#10'(with body: (with) @inner)');
  Assert.AreEqual(' 90', LinesOf(Query(['--scm', '@nested.scm', '--in', 'uMain.pas', '--json'])));
  CheckRefused(['--scm', '@nofile.scm', '--in', 'uMain.pas'], ['nofile.scm']);
end;

procedure TDLV290ScmFindTest.JsonDocument;
begin
  var Run: TDLRunResult:= Query(['--pattern', 'call', '--name', 'Shown', '--db', FW.Db, '--in', 'uOther.pas', '--json']);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, Run.Both);
    Assert.AreEqual('call', Doc.GetValue<string>('pattern'));
    Assert.AreEqual(1, Doc.GetValue<Integer>('total'));
    var Hit: TJSONValue:= Doc.GetValue<TJSONArray>('hits')[0];
    Assert.IsTrue(Hit.GetValue<string>('path').EndsWith('\uOther.pas'), Run.StdOut);
    Assert.AreEqual('6:3-6:8 Shown(2);', Format('%s:%s-%s:%s %s', [Hit.GetValue<string>('line'), Hit.GetValue<string>('col'),
      Hit.GetValue<string>('end_line'), Hit.GetValue<string>('end_col'), Hit.GetValue<string>('text')]));
  finally
    Doc.Free;
  end;
end;

procedure TDLV290ScmFindTest.LimitIsSaid;
begin
  var Run: TDLRunResult:= Query(['--pattern', 'call', '--name', 'Free', '--in', 'uMain.pas', '--limit', '2']);
  Assert.AreEqual(4, Integer(Length(Run.OutLines)), Run.StdOut);
  Assert.Contains(Run.StdOut, '9 place(s) in 1 file(s)');
  Assert.Contains(Run.StdOut, '7 place(s) not shown (--limit 2)');
end;

procedure TDLV290ScmFindTest.WrongQueryNamesThePlace;
begin
  CheckRefused(['--scm', '(with) @w'#10'  (exprCal) @x', '--in', 'uMain.pas'],
    ['line 2, column 4 of the query: unknown node kind "exprCal"', #10'    (exprCal) @x'#13#10'     ^']);
  CheckRefused(['--scm', '(with', '--in', 'uMain.pas'], ['line 1, column ', 'syntax error']);
  CheckRefused(['--scm', '(with bodi: (_) @x)', '--in', 'uMain.pas'], ['line 1, column 7 ', 'unknown field "bodi"']);
  CheckRefused(['--scm', InFile('((with) @w (#eq? @v "x"))'), '--in', 'uMain.pas'], ['line 1, column ', 'unknown capture']);
  CheckRefused(['--scm', InFile('((with) @w (#equals? @w "x"))'), '--in', 'uMain.pas'], ['line 1, column 13 ', 'unknown predicate "#equals?"']);
  CheckRefused(['--scm', '(with) @w (try)', '--in', 'uMain.pas'], ['line 1, column 11 ', 'has no capture']);
end;

procedure TDLV290ScmFindTest.WrongUsage;
begin
  CheckRefused(['--pattern', 'call-inside-nothing', '--in', 'uMain.pas'], ['call-inside-nothing', 'call-inside-except']);
  CheckRefused(['--pattern', 'call', '--name', 'TBox.Free', '--in', 'uMain.pas'], ['TBox.Free', 'bare name']);
  CheckRefused(['--pattern', 'call', '--scm', '(with) @w', '--in', 'uMain.pas'], ['not both']);
  CheckRefused(['--scm', '(with) @w', '--name', 'X', '--in', 'uMain.pas'], ['--name goes with --pattern']);
  CheckRefused(['--scm', '(with) @w'], ['--in <unit>']);
  CheckRefused(['--scm', '(with) @w', '--in', 'uNone.pas'], ['uNone.pas']);
  CheckRefused(['--scm', '(with) @w', '--in', 'uNone.pas', '--db', FW.Db], ['uNone.pas']);
end;

procedure TDLV290ScmFindTest.FilesOfAnIndex;
begin
  Assert.AreEqual(' 87 6', LinesOf(Query(['--pattern', 'call', '--name', 'Shown', '--db', FW.Db, '--json'])));
  Assert.AreEqual(' 6', LinesOf(Query(['--pattern', 'call', '--name', 'Shown', '--db', FW.Db, '--in', '*\uOth*', '--json'])));
end;

procedure TDLV290ScmFindTest.MissingFileIsNamed;
begin
  var Run: TDLRunResult:= Query(['--pattern', 'call', '--name', 'OnlyHere', '--db', FW.Db]);
  Assert.AreEqual(2, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'uGone.pas');
end;

procedure TDLV290ScmFindTest.InactiveBranch;
begin
  Assert.AreEqual(1, Query(['--pattern', 'call', '--name', 'Hidden', '--in', 'uMain.pas']).ExitCode);
  Assert.AreEqual(' 85', LinesOf(Query(['--pattern', 'call', '--name', 'Hidden', '--in', 'uMain.pas', '--no-preprocess', '--json'])));
end;

procedure TDLV290ScmFindTest.ColumnBehindUmlaut;
begin
  var F: string:= TPath.Combine(FW.Work, 'uWide.pas');
  TFile.WriteAllText(F, 'unit uWide;'#13#10'implementation'#13#10'initialization'#13#10'  S := ''' + #$E4#$F6 + '''; Shown(S);'#13#10'end.', TEncoding.UTF8);
  var Run: TDLRunResult:= Query(['--pattern', 'call', '--name', 'Shown', '--in', F]);
  Assert.Contains(Run.StdOut, 'uWide.pas:4:14  S := ');
end;

procedure TDLV290ScmFindTest.NothingFound;
begin
  var Run: TDLRunResult:= Query(['--pattern', 'call', '--name', 'NoSuchName', '--in', 'uMain.pas']);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, '0 place(s)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290ScmFindTest);

end.