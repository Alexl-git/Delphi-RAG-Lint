unit DLT.V311nops.TsBlank;

/// <summary>The comment blanker of the grammar tools (tools\grammar\tsblank.c) replaces comments by spaces and nothing else.</summary>
/// <remarks>Takes the place of tools\grammar\run_tsblank_selfcheck.ps1 once it ran on a PC with the Windows SDK: the same properties on the same sample, and the same control, the file with its
/// comments, which must fail. The program is built here with the C compiler; without Visual Studio, the Windows SDK or the sources of tree-sitter the tests pass with SKIP.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One run of tsblank and one test per property.</summary>
  [TestFixture]
  [Category('v311nops')]
  TV311TsBlankTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds tsblank and blanks the sample.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Frees the results.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>One property.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311TsBlankCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  IDS: array[0..12] of string = ('tsblank exit 0', 'same length', 'line breaks in place', 'directives unchanged', 'string literals kept', 'Keep1 to Keep8 kept',
    'no COMMENT_TEXT left', 'comment in a type argument is spaces', 'directive inside a comment is gone', 'changed bytes are spaces', 'something was blanked',
    'control: the file with its comments fails', 'control: each property can fail');
  LITERALS: array[0..3] of string = ('''{not a comment}''', '''// not a comment either''', '''it''''s {still} a string''', '''(* nor this *)''');
  KEPT = 8;
  COMMENTS = 9;
  ARGUMENT_SPACES = 19; // the comment of 18 bytes and the space before Integer
  EXIT_NO_COMPILER = 2;
  { checkouts that may hold the sources of tree-sitter in node_modules }
  GRAMMARS: array[0..2] of string = ('C:\Projects\tree-sitter-delphi13', 'C:\Projects\tree-sitter-delphi13\pure', 'C:\Projects\tree-sitter-DFM');
  FIRST_PROPERTY = 1;
  LAST_PROPERTY = 9;

{ What is wrong with property pAt of the blanked text; '' = nothing. Both texts hold one character for one byte. }
function Broken(pAt: Integer; const pSource, pBlanked: string): string;
begin
  Result:= '';
  var Common: Integer:= Min(Length(pSource), Length(pBlanked));
  case pAt of
    1: if Length(pSource) <> Length(pBlanked) then Result:= Format('%d instead of %d', [Length(pBlanked), Length(pSource)]);
    2:
      for var I: Integer:= 1 to Common do
        if (pSource[I] <> pBlanked[I]) and (CharInSet(pSource[I], [#13, #10]) or CharInSet(pBlanked[I], [#13, #10])) then Result:= Result + I.ToString + ' ';
    3:
      for var M: TMatch in TRegEx.Matches(pSource, '\{\$[^}]*\}|\(\*\$.*?\*\)') do
      begin
        { behind // it is comment text }
        var Line: Integer:= pSource.LastIndexOf(#10, M.Index - 1) + 1;
        if pSource.Substring(Line, M.Index - 1 - Line).Contains('//') then Continue;
        if Copy(pBlanked, M.Index, M.Length) <> M.Value then Result:= Result + M.Value + ' ';
      end;
    4:
      for var S: string in LITERALS do
        if not pBlanked.Contains(S) then Result:= Result + S + ' ';
    5:
      for var I: Integer:= 1 to KEPT do
        if not pBlanked.Contains('Keep' + I.ToString) then Result:= Result + I.ToString + ' ';
    6:
      for var I: Integer:= 1 to COMMENTS do
        if pBlanked.Contains('COMMENT_TEXT_' + I.ToString) then Result:= Result + I.ToString + ' ';
    7: if not pBlanked.Contains('TList<' + StringOfChar(' ', ARGUMENT_SPACES) + 'Integer>') then Result:= 'no such text';
    8: if pBlanked.Contains('LOOKS_LIKE_DIRECTIVE_IN_COMMENT') then Result:= 'it is still there';
    9:
      for var I: Integer:= 1 to Common do
        if (pSource[I] <> pBlanked[I]) and (pBlanked[I] <> ' ') then Result:= Result + I.ToString + ' ';
  end;
end;

{ The blanked text with one thing wrong, for property pAt: for 6, 7 and 8 the source with its comments. }
function Spoiled(pAt: Integer; const pSource, pBlanked: string): string;
begin
  case pAt of
    1: Result:= pBlanked + ' ';
    2: Result:= pBlanked.Replace(#13#10, #10#13);
    3: Result:= pBlanked.Replace('{$', '  ');
    4: Result:= pBlanked.Replace('not a comment', '             ');
    5: Result:= pBlanked.Replace('Keep' + KEPT.ToString, '     ');
    9: Result:= pBlanked.Replace(' ', '.');
  else
    Result:= pSource;
  end;
end;

{ The first of them that does; the usual one when none does, the build then says what is missing. }
function Grammar: string;
begin
  for var Dir: string in GRAMMARS do
    if TFile.Exists(TPath.Combine(Dir, 'node_modules\tree-sitter\vendor\tree-sitter\lib\src\lib.c')) then Exit(Dir);
  Result:= GRAMMARS[0];
end;

procedure TV311TsBlankTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Work: string:= TDLWorkDir.New('tsblank');
  try
    var Built: TDLProcResult:= TT4eDcc.GatedRun('cmd.exe', ['/c', TDLPaths.Repo('tools\grammar\build-grammar-tools.bat'), Grammar, Work], Work);
    { cl.exe without the Windows SDK finds no header of C }
    if (Built.ExitCode = EXIT_NO_COMPILER) or Built.Both.Contains('C1083') then
    begin
      FSkip:= 'SKIP: ' + Built.Both.Trim;
      Exit;
    end;
    Assert.AreEqual(0, Built.ExitCode, Built.Both);
    var Sample: string:= TDLPaths.Repo('tools\grammar\fixtures\blank\sample.pas');
    var Target: string:= TPath.Combine(Work, 'sample.blanked.pas');
    var Run: TDLProcResult:= TDLProcess.Run(TPath.Combine(Work, 'tsblank.exe'), ['blank', Sample, Target], Work);
    FRec.Add(IDS[0], (Run.ExitCode = 0) and TFile.Exists(Target), Built.Both + Run.Both);
    if not TFile.Exists(Target) then Exit;
    var Source: string:= TFile.ReadAllText(Sample, TEncoding.ANSI);
    var Blanked: string:= TFile.ReadAllText(Target, TEncoding.ANSI);
    var Control: string:= '';
    var Blind: string:= '';
    for var I: Integer:= FIRST_PROPERTY to LAST_PROPERTY do
    begin
      var Why: string:= Broken(I, Source, Blanked);
      FRec.Add(IDS[I], Why = '', Why);
      if Broken(I, Source, Source) <> '' then Control:= Control + IDS[I] + '; ';
      if Broken(I, Source, Spoiled(I, Source, Blanked)) = '' then Blind:= Blind + IDS[I] + '; ';
    end;
    FRec.Add('something was blanked', Source <> Blanked);
    FRec.Add('control: the file with its comments fails', Control <> '', 'it passed every property');
    FRec.Add('control: each property can fail', Blind = '', Blind);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TV311TsBlankTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TV311TsBlankTest.V311TsBlankCheck(const pId: string);
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V311TsBlankCheck', IDS);
  TDUnitX.RegisterTestFixture(TV311TsBlankTest);

end.
