unit DLT.V316speed.Texts;

/// <summary>The faster readings of a source text (2.16): WithoutComments copies code in runs, UsesDelphi13Operators keeps its last answer.</summary>
/// <remarks>New contract, no PowerShell twin. Category v316speed.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>WithoutComments and UsesDelphi13Operators.</summary>
  [TestFixture]
  [Category('v316speed')]
  TDLTV316speedTextsTest = class
  public
    /// <summary>WithoutComments gives what one character at a time gave: for short hard texts and for the units of src\lint.</summary>
    [Test] procedure WithoutCommentsAsBefore;
    /// <summary>The answer is right when two units take turns, and an empty unit answers False.</summary>
    [Test] procedure OperatorsOfTakingTurns;
    /// <summary>A unit is read once for many questions in a row.</summary>
    [Test] procedure OperatorsAreReadOnce;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DRagLint.Lint.DeclBody,
  DRagLint.Lint.QueryShapes,
  DLT.Paths;

{ WithoutComments as it stood until 2.15. }
function OneByOne(const pSource: string): string;

  function After(const pClose: string; pFrom: Integer): Integer;
  begin
    Result:= PosEx(pClose, pSource, pFrom + 1);
    Result:= if Result = 0 then Length(pSource) + 1 else Result + Length(pClose);
  end;

begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    var I: Integer:= 1;
    while I <= Length(pSource) do
    begin
      var Two: string:= Copy(pSource, I, 2);
      var Keep: Boolean:= True;
      var Stop: Integer:= I + 1;
      if pSource[I] = '''' then Stop:= After('''', I)
      else if pSource[I] = '{' then
      begin
        Stop:= After('}', I);
        Keep:= Two = '{$';
      end
      else if Two = '(*' then
      begin
        Stop:= After('*)', I);
        Keep:= Copy(pSource, I + 2, 1) = '$';
      end
      else if Two = '//' then
      begin
        Stop:= After(#10, I);
        Keep:= False;
      end;
      if Keep then SB.Append(Copy(pSource, I, Stop - I)) else SB.Append(' ');
      I:= Stop;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure TDLTV316speedTextsTest.WithoutCommentsAsBefore;
const
  HARD: array[0..13] of string = ('', 'a', '{', '''', '(', '/', '(*', '//', 'a / b (c) // d', 'x{y}z{$IFDEF A}(*$B*)(*c*)w', '''{''{a}''//''b',
    'a{never closed', 'a''never closed', 'A:= B / (C);'#13#10'// d'#13#10'E'#0'F');
begin
  for var Text: string in HARD do Assert.AreEqual(OneByOne(Text), WithoutComments(Text), Text);
  var Units: Integer:= 0;
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('src\lint'), '*.pas') do
  begin
    var Text: string:= TFile.ReadAllText(FileName, TEncoding.ANSI);
    Assert.IsTrue(OneByOne(Text) = WithoutComments(Text), FileName);
    Inc(Units);
  end;
  Assert.IsTrue(Units > 20, 'positive control: units read');
end;

procedure TDLTV316speedTextsTest.OperatorsOfTakingTurns;
begin
  var Modern: TBytes:= TEncoding.ANSI.GetBytes('begin if A is not TB then C:= 1; end.');
  var Older : TBytes:= TEncoding.ANSI.GetBytes('begin { A is not TB } if not (A is TB) then C:= 1; end.');
  for var I: Integer:= 1 to 6 do
  begin
    Assert.IsTrue(UsesDelphi13Operators(Modern));
    Assert.IsFalse(UsesDelphi13Operators(Older), 'the operator stands in a comment');
    Assert.IsFalse(UsesDelphi13Operators(nil));
  end;
end;

procedure TDLTV316speedTextsTest.OperatorsAreReadOnce;
begin
  var Source: TBytes:= TEncoding.ANSI.GetBytes('begin if A is not TB then C:= 1; end.');
  Assert.IsTrue(UsesDelphi13Operators(Source));
  FillChar(Source[0], Length(Source), Ord(' ')); { nobody does this to a parsed unit; here it shows that the bytes are not read again }
  Assert.IsTrue(UsesDelphi13Operators(Source), 'read again');
  Assert.IsFalse(UsesDelphi13Operators(Copy(Source)), 'positive control: another array is read');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316speedTextsTest);

end.