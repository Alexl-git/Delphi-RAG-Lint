unit DLT.V311ansipar.Guard;

/// <summary>2.11 ANSIPAR311: no source of the product binds a query text in the ANSI code page of the machine.</summary>
/// <remarks>Category v311ansipar.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Reads the sources under src; nothing is run.</summary>
  [TestFixture]
  [Category('v311ansipar')]
  TDLV311AnsiGuardTest = class
  public
    /// <summary>Every text goes through DRagLint.Sql.WideBind (or a wide type of its own).</summary>
    [Test] procedure Sources_BindWide;
    /// <summary>The check sees each forbidden shape and leaves the allowed ones alone.</summary>
    /// <param name="pCode">Code of a routine; ~ is a line end.</param>
    /// <param name="pFindings">Findings expected.</param>
    [Test]
    [TestCase('AsString', 'Q.ParamByName(''n'').AsString  := A;|1', '|')]
    [TestCase('AsString, nested', 'Q.Params.ParamByName(P(I) + ''n'').AsString:= A;|1', '|')]
    [TestCase('Value', 'Q.ParamByName(''n'').Value:= A;|1', '|')]
    [TestCase('by number', 'Q.Params[I].AsString:= A;|1', '|')]
    [TestCase('a variable', 'var P: TFDParam:= Q.ParamByName(''n'');~P.AsString:= A;|1', '|')]
    [TestCase('Open', 'Q.Open(SQL, [A]);|1', '|')]
    [TestCase('Open over two lines', 'Q.Open(''SELECT 1, '' +~  Format(B, [C]),~  [A]);|1', '|')]
    [TestCase('ExecSQL', 'if B then (S as TStore).Conn.ExecSQL(SQL, [A, 1]);|1', '|')]
    [TestCase('ExecSQLScalar', 'R:= Conn.ExecSQLScalar(SQL, [A]);|1', '|')]
    [TestCase('ExecSQL, an array', 'Conn.ExecSQL(SQL, pArgs);|1', '|')]
    [TestCase('narrow types', 'Conn.ExecSQL(SQL, [A], [ftString]);|1', '|')]
    [TestCase('a narrow type', 'Q.ParamByName(''n'').DataType:= ftString;|1', '|')]
    [TestCase('wide', 'BindText(Q.ParamByName(''n''), A);~OpenWide(Q, SQL, [A]);~Q.ParamByName(''n'').AsWideString:= A;|0', '|')]
    [TestCase('wide types', 'Conn.ExecSQL(SQL, [A], [ftWideString]);~Q.ParamByName(''n'').AsInteger:= 1;|0', '|')]
    [TestCase('no arguments', 'Q.Open(SQL);~Conn.ExecSQL(''DELETE FROM t'');|0', '|')]
    [TestCase('a field', 'Q.FieldByName(''n'').AsString:= A;~Item.Value:= A;|0', '|')]
    [TestCase('in a comment', '// Q.Open(SQL, [A]);~S:= ''Q.Open(SQL, [A])'';|0', '|')]
    procedure Check_KnowsTheShapes(const pCode: string; pFindings: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Refactor.RedundantCast,
  DRagLint.Refactor.TextScan,
  DLT.Paths;

const
  { a name, a call or an element, up to the member }
  PARAM = '(?:\b(?:ParamByName|FindParam)\s*\((?:[^()]|\([^()]*\))*\)|\bParams\s*(?:\.\s*Items\s*)?\[[^\]]*\])';
  NARROW_MEMBER = '\s*\.\s*(?:AsString|AsAnsiString|AsMemo|AsFixedChar|AsVariant|Value|Text)\s*:=';
  NARROW_TYPE = '\bDataType\s*:=\s*ft(?:String|FixedChar|Memo)\b';
  { Open of a class that is no FireDAC class: the lint readers (they bind wide themselves), a rule guard, a zip file }
  OTHER_OPEN = '(?i)(?:\b(?:FDb|FIndex|Index|[LA]Reader|\w*Guard|\w*Zip)|\.Db)\s*$';
  MIN_FILES = 50;
  { Places that bind no text this way, each with its reason; a line that is gone from the source fails the test. }
  ALLOWED: array[0..5] of record
    FileName, Code, Reason: string;
  end = (
    (FileName: 'DRagLint.Sql.WideBind.pas'; Code: 'pParam.Value:='; Reason: 'the helper itself: the type is wide by then, or the value is no text'),
    (FileName: 'DRagLint.FieldRepo.RegenBuildFb.pas'; Code: 'VParam.Value :='; Reason: 'the type was set by WideType one line above'),
    (FileName: 'DRagLint.FieldRepo.TextBackup.pas'; Code: 'VParam.Value := Null'; Reason: 'no text'),
    (FileName: 'PipeMod.Firebird.Driver.pas'; Code: 'pParam.Value := pValue.AsBytes'; Reason: 'bytes'),
    (FileName: 'PipeMod.Firebird.Driver.pas'; Code: 'pParam.Value := BlobBytesOf('; Reason: 'bytes'),
    (FileName: 'DRagLint.Storage.SQLite.pas'; Code: 'P.Value:= FVal.AsString'; Reason: 'a record of a form property, of the same name as parameters elsewhere in the unit'));

{ The findings of one unit: line number and line. }
function NarrowBinds(const pSource: TMaskedSource): TArray<string>;
var
  Found: TArray<string>;

  procedure Add(pAt: Integer);
  begin
    var Line: Integer:= pSource.LineOf(pAt);
    Found:= Found + [Format('%d: %s', [Line, Trim(Copy(pSource.Text, pSource.Starts[Line], pSource.LineEnd(Line) - pSource.Starts[Line] + 1))])];
  end;

  procedure AddAll(const pPattern: string);
  begin
    for var Hit: TMatch in TRegEx.Matches(pSource.Masked, pPattern, [roIgnoreCase]) do Add(Hit.Index);
  end;

  procedure CheckCalls;
  begin
    for var Hit: TMatch in TRegEx.Matches(pSource.Masked, '\.\s*(Open|ExecSQL|ExecSQLScalar)\s*\(', [roIgnoreCase]) do
    begin
      var First: Integer:= Hit.Index + Hit.Length - 1;
      var Last: Integer:= MatchParen(pSource, First);
      if Last <= First then Continue;
      var Args: TArray<TTextSpan>:= SplitTop(pSource, First + 1, Last - 1, ',');
      if Length(Args) < 2 then Continue;
      if SameText(Hit.Groups[1].Value, 'Open') and
        TRegEx.IsMatch(Copy(pSource.Masked, pSource.Starts[pSource.LineOf(Hit.Index)], Hit.Index - pSource.Starts[pSource.LineOf(Hit.Index)]), OTHER_OPEN) then Continue;  // dl:ok regex-created-in-loop@ed4f -- a few hits per unit
      if Length(Args) = 2 then Add(Hit.Index)
      else if TRegEx.IsMatch(Copy(pSource.Masked, Args[2].First, Args[2].Last - Args[2].First + 1), '(?i)\bft(?:String|FixedChar|Memo)\b') then Add(Hit.Index);  // dl:ok regex-created-in-loop@fa60 -- a few hits per unit
    end;
  end;

begin
  Found:= nil;
  AddAll(PARAM + NARROW_MEMBER);
  AddAll(NARROW_TYPE);
  var Names: string:= '';
  for var Hit: TMatch in TRegEx.Matches(pSource.Masked, '(\w+)[ \t]*:[ \t]*(?:array[ \t]*\[[^\]]*\][ \t]*of[ \t]*)?TFDParam\b', [roIgnoreCase]) do
    if not ContainsText('|' + Names + '|', '|' + Hit.Groups[1].Value + '|') then Names:= Names + IfThen(Names = '', '', '|') + Hit.Groups[1].Value;
  if Names <> '' then AddAll('(?<![\w.])(?:' + Names + ')(?:\[[^\]]*\])?' + NARROW_MEMBER.Replace('|Text', ''));
  CheckCalls;
  Result:= Found;
end;

function UsesFireDac(const pSource: TMaskedSource): Boolean;
begin
  Result:= TRegEx.IsMatch(pSource.Masked, '(?i)\bFireDAC\.');
end;

procedure TDLV311AnsiGuardTest.Sources_BindWide;
begin
  var Used: TArray<Boolean>;
  SetLength(Used, Length(ALLOWED));
  var Files: Integer:= 0;
  var Report: TStringList:= TStringList.Create;
  try
    for var Path: string in TDirectory.GetFiles(TDLPaths.Repo('src'), '*.pas', TSearchOption.soAllDirectories) do
    begin
      if ContainsText(Path, '\tests\') then Continue;
      var Source: TMaskedSource:= TMaskedSource.Create(Path);
      try
        if not UsesFireDac(Source) then Continue;
        Inc(Files);
        for var Finding: string in NarrowBinds(Source) do
        begin
          var Known: Boolean:= False;
          for var I: Integer:= 0 to High(ALLOWED) do
            if SameText(ExtractFileName(Path), ALLOWED[I].FileName) and ContainsText(Finding, ALLOWED[I].Code) then
            begin
              Used[I]:= True;
              Known:= True;
            end;
          if not Known then Report.Add(ExtractFileName(Path) + ':' + Finding);
        end;
      finally
        Source.Free;
      end;
    end;
    Assert.IsTrue(Files >= MIN_FILES, Format('only %d units with FireDAC read', [Files]));
    Assert.AreEqual(0, Report.Count, 'use BindText / OpenWide / ExecWide / ScalarWide of DRagLint.Sql.WideBind:' + sLineBreak + Report.Text);
    for var I: Integer:= 0 to High(ALLOWED) do Assert.IsTrue(Used[I], 'no longer in the source: ' + ALLOWED[I].FileName + ' ' + ALLOWED[I].Code);
  finally
    Report.Free;
  end;
end;

procedure TDLV311AnsiGuardTest.Check_KnowsTheShapes(const pCode: string; pFindings: Integer);
begin
  var Source: TMaskedSource:= TMaskedSource.CreateFromText('unit U;~interface~implementation~procedure Go;~begin~'.Replace('~', #13#10) +
    pCode.Replace('~', #13#10) + #13#10'end;'#13#10'end.'#13#10);
  try
    var Found: TArray<string>:= NarrowBinds(Source);
    Assert.AreEqual<Integer>(pFindings, Length(Found), string.Join(' / ', Found));
  finally
    Source.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311AnsiGuardTest);

end.
