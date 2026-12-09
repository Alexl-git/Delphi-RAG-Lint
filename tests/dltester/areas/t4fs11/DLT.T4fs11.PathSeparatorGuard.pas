unit DLT.T4fs11.PathSeparatorGuard;

/// <summary>Twin of run_path_separator_guard.ps1: no source line under src concatenates the literal 'dll-win64' / 'dll-win32' without a separator, and no `<Name>Dir` string variable initialised from a literal without a trailing separator is later used as an operand of +.</summary>
/// <remarks>Twin of run_path_separator_guard.ps1. 3 checks as the runner (files scanned > 0, regression pin, the family), the same scan: .pas/.dpr/.inc under the repo's src, skipping any path containing _D-RAG. Reads the working tree only, no engine, no DB. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_path_separator_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11PathSeparatorGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PathSeparatorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths;

const
  IdScanned = 'source files scanned';
  IdPin = 'no platform dir literal is concatenated without its separator';
  IdFamily = 'no directory variable is concatenated without a trailing separator';
  PinRx = '\+\s*''(dll-win64|dll-win32)''';
  DeclRx = '\b(\w*Dir)\s*:\s*string\s*:=\s*[^;]*\+\s*''([^'']*)''\s*;';
  ShowMax = 5;

function SourceFiles(const pSrcRoot: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pSrcRoot, '*', TSearchOption.soAllDirectories) do
    begin
      var Ext: string:= LowerCase(TPath.GetExtension(F));
      if ((Ext = '.pas') or (Ext = '.dpr') or (Ext = '.inc')) and not F.Contains('_D-RAG') then
        L.Add(F);
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function Offenders(const pHits: TList<string>): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pHits.Count - 1 do
    if I < ShowMax then
      Result:= Result + pHits[I] + '; ';
end;

procedure TDLT4fs11PathSeparatorGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= ExcludeTrailingPathDelimiter(TDLPaths.RepoRoot);
  var Files: TArray<string>:= SourceFiles(TPath.Combine(Repo, 'src'));
  FRec.Add(IdScanned, Length(Files) > 0, '(' + IntToStr(Length(Files)) + ')');

  var PinHits: TList<string>:= TList<string>.Create;
  var FamHits: TList<string>:= TList<string>.Create;
  try
    var Pin: TRegEx:= TRegEx.Create(PinRx);
    var Decl: TRegEx:= TRegEx.Create(DeclRx);
    for var F: string in Files do
    begin
      var Lines: TArray<string>:= TFile.ReadAllLines(F, TEncoding.ANSI);
      var Rel: string:= F.Substring(Length(Repo) + 1);
      for var I: Integer:= 0 to High(Lines) do
        if Pin.IsMatch(Lines[I]) then
          PinHits.Add(Rel + ':' + IntToStr(I + 1) + ': ' + Trim(Lines[I]));
      var Text: string:= '';
      for var I: Integer:= 0 to High(Lines) do
      begin
        var M: TMatch:= Decl.Match(Lines[I]);
        if not M.Success then
          Continue;
        var Name: string:= M.Groups[1].Value;
        var Lit: string:= M.Groups[2].Value;
        if Lit.EndsWith('\') or Lit.EndsWith('/') or (Lit = '') then
          Continue;
        if Text = '' then
          Text:= TFile.ReadAllText(F, TEncoding.ANSI);
        if not TRegEx.IsMatch(Text, '\b' + TRegEx.Escape(Name) + '\s*\+') then
          Continue;
        FamHits.Add(Rel + ':' + IntToStr(I + 1) + ': ' + Trim(Lines[I]));
      end;
    end;
    FRec.Add(IdPin, PinHits.Count = 0, '(' + IntToStr(PinHits.Count) + ' offender(s)) ' + Offenders(PinHits));
    FRec.Add(IdFamily, FamHits.Count = 0, '(' + IntToStr(FamHits.Count) + ' offender(s)) ' + Offenders(FamHits));
  finally
    PinHits.Free;
    FamHits.Free;
  end;
end;

procedure TDLT4fs11PathSeparatorGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11PathSeparatorGuardTest.T1PathSeparatorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PathSeparatorCheck', [IdScanned, IdPin, IdFamily]);
  TDUnitX.RegisterTestFixture(TDLT4fs11PathSeparatorGuardTest);

end.
