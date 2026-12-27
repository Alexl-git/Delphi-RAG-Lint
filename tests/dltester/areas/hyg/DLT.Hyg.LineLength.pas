unit DLT.Hyg.LineLength;

/// <summary>No Delphi source line is longer than the compiler takes (F2069, 1023 characters).</summary>
/// <remarks>2.9: review markers that collect one reason after the other grew over the limit and broke a build. Category hyg.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Line-length guard over src and tests\dltester.</summary>
  [TestFixture]
  [Category('hyg')]
  THygLineLengthTests = class
  public
    /// <summary>Every .pas, .dpr, .dpk and .inc file of src and tests\dltester keeps to the limit; a longer line is named with its number and length.</summary>
    [Test] procedure SourcesKeepToTheLimit;
    /// <summary>Control: a line of 1024 characters is named, one of 1023 is not.</summary>
    [Test] procedure Control_LongLineIsNamed;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Temp;

const
  MAX_LINE = 1023;

{ '<file>:<line> has <n> characters' for every line over the limit; pFiles counts the files read }
function LongLines(const pDir: string; out pFiles: Integer): TArray<string>;
begin
  Result:= nil;
  pFiles:= 0;
  var Lines: TStringList:= TStringList.Create;
  try
    for var FileName: string in TDirectory.GetFiles(pDir, '*.*', TSearchOption.soAllDirectories) do
      if MatchText(TPath.GetExtension(FileName), ['.pas', '.dpr', '.dpk', '.inc']) then
      begin
        Inc(pFiles);
        Lines.LoadFromFile(FileName, TEncoding.ANSI);
        for var I: Integer:= 0 to Lines.Count - 1 do
          if Length(Lines[I]) > MAX_LINE then
            Result:= Result + [Format('%s:%d has %d characters', [FileName, I + 1, Length(Lines[I])])];
      end;
  finally
    Lines.Free;
  end;
end;

procedure THygLineLengthTests.SourcesKeepToTheLimit;
begin
  for var Dir: string in ['src', 'tests\dltester'] do
  begin
    var Files: Integer;
    Assert.AreEqual('', string.Join(sLineBreak, LongLines(TDLPaths.Repo(Dir), Files)), 'shorten the comment or break the line');
    Assert.IsTrue(Files > 0, 'premise: ' + Dir + ' has sources');
  end;
end;

procedure THygLineLengthTests.Control_LongLineIsNamed;
begin
  var Dir: string:= TDLTemp.NewTestDir('HygLine', 'planted');
  TFile.WriteAllText(TPath.Combine(Dir, 'uLong.pas'), 'unit uLong;' + sLineBreak + StringOfChar('/', MAX_LINE) + sLineBreak + StringOfChar('/', MAX_LINE + 1));
  var Files: Integer;
  var Found: TArray<string>:= LongLines(Dir, Files);
  Assert.AreEqual<Integer>(1, Length(Found));
  Assert.EndsWith('uLong.pas:3 has 1024 characters', Found[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(THygLineLengthTests);

end.
