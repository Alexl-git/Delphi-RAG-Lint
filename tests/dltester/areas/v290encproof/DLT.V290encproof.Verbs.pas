unit DLT.V290encproof.Verbs;

/// <summary>2.9 ENCPROOF29: every writing verb and every lint fix, in UTF-8 with and without BOM, two code pages and UTF-16, with
/// CRLF, LF and mixed line ends, against its ASCII twin.</summary>
/// <remarks>Category v290encproof. The oracle is in DLT.V290encproof.Core, the commands in DLT.V290encproof.Cases. A refusal that
/// says so is accepted, a run that writes nothing and says nothing is not. The full matrix (all encodings x places x line ends) is
/// made with DLTESTER_ENC_FULL=1; a normal run takes a choice of it. The first test runs all the cases, on several threads, in spawned
/// engines; the others read their result.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test for each command.</summary>
  [TestFixture]
  [Category('v290encproof')]
  TDLV290EncProofVerbsTest = class
  public
    /// <summary>Lets the rename engine write without a compile gate, as the other rename tests do.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Takes the switch back.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The command keeps the text and the line ends of everything it does not edit, and writes right text where it does.</summary>
    /// <param name="pCase">Name of the case.</param>
    [Test]
    [TestCaseProvider('DLTV290EncProof')]
    procedure KeepsTheText(const pCase: string);
    /// <summary>Known limit of 2.9: extract-interface --own-unit makes a file with mixed line ends CRLF from end to end; every character
    /// of the text is right.</summary>
    [Test] procedure OwnUnit_MixedLineEnds_KnownLimit;
    /// <summary>Control: the comparison sees a wrong letter, a lost BOM, a changed line end and a silent run.</summary>
    [Test] procedure Oracle_SeesDamage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Rtti,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Threading,
  Winapi.Windows,
  DUnitX.Types,
  DUnitX.InternalDataProvider,
  DUnitX.TestDataProvider,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V290encproof.Core,
  DLT.V290encproof.Cases;

const
  UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';
  FULL = 'DLTESTER_ENC_FULL';
  { left out: one-line forms of the fixes, traps with one word, traps of fixes that cannot hit a neighbour, most cases with other names }
  NORMAL_RUN = '^((?!fix1:|trap:|rich: |names: |units: ).|trap:(unused-local|rename|change-signature).*\((2|5)\)|' +
    'rich: (document|rename (symbol$|param|event)|change-signature --add$|create-overload|safe-delete|extract-|move-member|narrow-param|lazy-init|doc-forget --project|datamodule|unwith$)|' +
    '(names|units): (document --unit|rename symbol$|safe-delete|change-signature --add$|extract-interface$|extract-superclass --base-unit))';
  FIX_FORMS = 3;
  VERB_FORMS = 5;
  OWN_UNIT = 'extract-interface --own-unit';
  WORKERS = 16;
  GROUP_MAX = 6;
  RUN_LIMIT_MS = 900000; // a loaded machine: one build of the compile gate alone took 40 s

type
  TForm = record
    Kind: TEncKind;
    Place: TEncPlace;
    Eol: TEncEol;
  end;

  TJudged = record
    { Bad: wrong or silent forms, one a line; Said: what a run without any change printed; Limit: how OWN_UNIT differs from its known limit }
    Bad, Said, Limit: string;
    Proved: Integer;
  end;

  /// <summary>The case names for DUnitX.</summary>
  TProvider = class(TTestDataProvider)
  strict private
    class var FCases: TArray<TEncCase>;
  public
    /// <summary>Nothing to set up: the cases are read when they are asked for.</summary>
    constructor Create; override;
    /// <summary>All cases, read once.</summary>
    /// <returns>The cases.</returns>
    class function Cases: TArray<TEncCase>;
    /// <summary>Number of cases.</summary>
    function GetCaseCount(const pMethodName: string): Integer; override;
    /// <summary>The case name.</summary>
    function GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string; override;
    /// <summary>The single parameter: the case name.</summary>
    function GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray; override;
  end;

var
  GJudged: TArray<TJudged>; // filled once, by the first test that runs

constructor TProvider.Create;  // dl:ok missing-inherited-ctor@3340 -- the inherited constructor is abstract
begin
end;

class function TProvider.Cases: TArray<TEncCase>;
begin
  if FCases = nil then
    for var C: TEncCase in EncVerbCases(TDLPaths.RepoRoot) + EncFixCases(TDLPaths.RepoRoot) do
      if (GetEnvironmentVariable(FULL) = '1') or TRegEx.IsMatch(C.Name, NORMAL_RUN) then FCases:= FCases + [C];  // dl:ok regex-created-in-loop@a5ea -- a short list, read once
  Result:= FCases;
end;

function TProvider.GetCaseCount(const pMethodName: string): Integer;
begin
  Result:= Length(Cases);
end;

function TProvider.GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string;
begin
  Result:= Cases[pCaseNumber].Name;
end;

function TProvider.GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray;
begin
  SetLength(Result, 1);
  Result[0]:= Cases[pCaseNumber].Name;
end;

function FormOf(pKind: TEncKind; pPlace: TEncPlace; pEol: TEncEol): TForm;
begin
  Result.Kind := pKind;
  Result.Place:= pPlace;
  Result.Eol  := pEol;
end;

{ pIndex = place of the case in the list: neighbours get different encodings }
function FormsFor(const pCase: TEncCase; pIndex: Integer): TArray<TForm>;  // dl:ok too-many-exit-points@e1f1 -- one list of forms for each kind of case
begin
  Result:= nil;
  if GetEnvironmentVariable(FULL) = '1' then
  begin
    for var K: TEncKind:= Low(TEncKind) to High(TEncKind) do
      for var P: TEncPlace:= Low(TEncPlace) to High(TEncPlace) do
        for var E: TEncEol:= Low(TEncEol) to High(TEncEol) do Result:= Result + [FormOf(K, P, E)];
    Exit;
  end;
  { the traps are built for these two: the extra bytes are the distance of two names }
  if pCase.Name.StartsWith('trap:') then Exit(TArray<TForm>.Create(FormOf(if pCase.Name.EndsWith('(2)') then ekUtf8Cyrillic else ekUtf8Latin, epOther, elCrlf)));
  if pCase.Name.StartsWith('fix') then
    case pIndex mod FIX_FORMS of
      0: Exit(TArray<TForm>.Create(FormOf(ekUtf8Cyrillic, epLiteral, elCrlf)));
      1: Exit(TArray<TForm>.Create(FormOf(ekBomAstral, epLiteral, elLf)));
    else
      Exit(TArray<TForm>.Create(FormOf(ekUtf8Latin, epBefore, elMixed)));
    end;
  { text that is in the file already: one form is enough, and a face is no letter of a name }
  if TRegEx.IsMatch(pCase.Name, '^(rich|names|units): ') then Exit(TArray<TForm>.Create(FormOf(if Odd(pIndex) then ekUtf8Cyrillic else ekAnsi1252, epOther, elCrlf)));
  { a manifest is JSON that is written anew: its line ends are always CRLF }
  if pCase.Name = 'register-project' then Exit(TArray<TForm>.Create(FormOf(ekUtf8Cyrillic, epOther, elCrlf), FormOf(ekBomAstral, epOther, elCrlf)));
  { the mixed form of OWN_UNIT has a test of its own: OwnUnit_MixedLineEnds_KnownLimit }
  Result:= TArray<TForm>.Create(FormOf(ekUtf8Cyrillic, epLiteral, if pCase.Name = OWN_UNIT then elCrlf else elMixed));
  case pIndex mod VERB_FORMS of
    0: Result:= Result + TArray<TForm>.Create(FormOf(ekBomCyrillic, epLiteral, elCrlf));
    1: Result:= Result + TArray<TForm>.Create(FormOf(ekAnsi1252, epLiteral, elLf));
    2: Result:= Result + TArray<TForm>.Create(FormOf(ekBomStray, epLiteral, elCrlf));
    3: Result:= Result + TArray<TForm>.Create(FormOf(ekUtf16, epLiteral, elCrlf));
  else
    Result:= Result + TArray<TForm>.Create(FormOf(ekBomAstral, epLiteral, elLf));
  end;
end;

procedure TDLV290EncProofVerbsTest.SetupFixture;
begin
  Winapi.Windows.SetEnvironmentVariable(UNGATED, '1');
end;

procedure TDLV290EncProofVerbsTest.TearDownFixture;
begin
  Winapi.Windows.SetEnvironmentVariable(UNGATED, nil);
end;

{ one case in all its forms; pRoot is used by one thread at a time }
function Judge(pIndex: Integer; const pRoot, pExe: string): TJudged;
begin
  Result:= Default(TJudged);
  var Item: TEncCase:= TProvider.Cases[pIndex];
  var Proof: TEncProof:= TEncProof.Create(pRoot, Item,
    function(const pArgs: TArray<string>; const pDir: string): TEncRun
    begin
      var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, pDir, RUN_LIMIT_MS, True);
      Result.Code:= R.ExitCode;
      Result.Text:= R.StdOut + R.StdErr + (if R.TimedOut then ' TIMEOUT' else '');
    end);
  try
    for var F: TForm in FormsFor(Item, pIndex) do
    begin
      var Place: TEncPlace:= F.Place;
      var R: TEncResult:= Proof.Check(F.Kind, Place, F.Eol);
      if (R.Verdict = evNothing) and (Place <> epOther) then
      begin
        { a comment before the place, or another literal, can be the reason why nothing is offered }
        Place:= epOther;
        R:= Proof.Check(F.Kind, Place, F.Eol);
      end;
      var Line: string:= string.Join(' ', [ENC_KIND_NAMES[F.Kind], ENC_PLACE_NAMES[Place], ENC_EOL_NAMES[F.Eol], ENC_VERDICT_NAMES[R.Verdict], R.Detail]);
      if R.Verdict in [evWrong, evSilent] then Result.Bad:= Result.Bad + #13#10 + Line; // a handful of lines
      if R.Verdict <> evNothing then Inc(Result.Proved)
      else Result.Said:= Line;
    end;
    if Item.Name = OWN_UNIT then Result.Limit:= Proof.MixedMadeCrlf(ekUtf8Cyrillic, epLiteral, 'demou.pas');
  finally
    Proof.Free;
  end;
end;

{ All cases at once: an index run takes seconds, so cases with the same files share one, and the groups run side by side in
  spawned engines (the engine inside the tester runs one command at a time) }
function JudgeAll: TArray<TJudged>;
begin
  var Cases: TArray<TEncCase>:= TProvider.Cases;
  var Groups: TDictionary<string, TList<Integer>>:= TDictionary<string, TList<Integer>>.Create; // the open group of each set of files
  var Lists: TObjectList<TList<Integer>>:= TObjectList<TList<Integer>>.Create(True);
  var Pool: TThreadPool:= TThreadPool.Create;
  var Work: string:= TDLWorkDir.New('enc');
  try
    for var I: Integer:= 0 to High(Cases) do
    begin
      var Key: string:= Cases[I].Steps[0];
      if not Key.StartsWith('index|') then Key:= Cases[I].Name;
      for var F: TPair<string, string> in Cases[I].Files do Key:= Key + #0 + F.Key + #0 + F.Value; // a handful of files
      var Members: TList<Integer>;
      { a long group would be the last to end: it goes on as another one, with an index run of its own }
      if not Groups.TryGetValue(Key, Members) or (Members.Count >= GROUP_MAX) then
      begin
        Members:= TList<Integer>.Create;
        Lists.Add(Members);
        Groups.AddOrSetValue(Key, Members);
      end;
      Members.Add(I);
    end;
    var Judged: TArray<TJudged>;
    SetLength(Judged, Length(Cases));
    var Exe: string:= TDLPaths.EngineExe;
    Pool.SetMaxWorkerThreads(WORKERS);
    Pool.SetMinWorkerThreads(WORKERS);
    TParallel.For(1, 0, Lists.Count - 1,
      procedure(pGroup: Integer)
      begin
        for var Index: Integer in Lists[pGroup] do
        try
          Judged[Index]:= Judge(Index, TPath.Combine(Work, 'g' + IntToStr(pGroup)), Exe);
        except
          on E: Exception do Judged[Index].Bad:= E.ClassName + ': ' + E.Message; // the test of the case shows it
        end;
      end, Pool);
    Result:= Judged;
  finally
    TDLWorkDir.Drop(Work);
    Pool.Free;
    Groups.Free;
    Lists.Free;
  end;
end;

function JudgedOf(const pCase: string): TJudged;
begin
  if GJudged = nil then GJudged:= JudgeAll;
  var Index: Integer:= -1;
  for var I: Integer:= 0 to High(TProvider.Cases) do
    if TProvider.Cases[I].Name = pCase then Index:= I;
  Assert.IsTrue(Index >= 0, pCase);
  Result:= GJudged[Index];
end;

procedure TDLV290EncProofVerbsTest.KeepsTheText(const pCase: string);
begin
  var R: TJudged:= JudgedOf(pCase);
  Assert.AreEqual('', R.Bad);
  Assert.IsTrue(R.Proved > 0, 'control: the command changes the twin in at least one form: ' + R.Said);
end;

procedure TDLV290EncProofVerbsTest.OwnUnit_MixedLineEnds_KnownLimit;
begin
  var R: TJudged:= JudgedOf(OWN_UNIT);
  Assert.AreEqual('', R.Bad, 'the other forms');
  Assert.AreEqual('', R.Limit, 'known limit of 2.9; when this test fails because the mixed line ends stay, the limit is repaired: ' +
    'put the case back into the general test');
end;

procedure TDLV290EncProofVerbsTest.Oracle_SeesDamage;
const
  TEXT = 'unit A;'#13#10'{ one line }'#13#10'{ two line }'#13#10'end.'#13#10;

  function VerdictOf(const pDamage: TFunc<TBytes, TBytes>; pEol: TEncEol): TEncVerdict;
  begin
    var C: TEncCase:= Default(TEncCase);
    C.Name := 'fake';
    C.Files:= [TPair<string, string>.Create('a.pas', TEXT)];
    C.Steps:= ['fake'];
    var Work: string:= TDLWorkDir.New('encfake');
    var Proof: TEncProof:= TEncProof.Create(Work, C,
      function(const pArgs: TArray<string>; const pDir: string): TEncRun
      begin
        { the fake verb adds one line; on the real file it does the damage too }
        var Path: string:= TPath.Combine(pDir, 'a.pas');
        var Now: TBytes:= TFile.ReadAllBytes(Path);
        var IsTwin: Boolean:= TEncoding.ANSI.GetString(Now).Contains(ENC_WORD);
        Now:= Now + TEncoding.ASCII.GetBytes('{ added }' + (if pEol = elLf then #10 else #13#10));
        Now:= if IsTwin then TEncoding.ASCII.GetBytes(TEncoding.ASCII.GetString(Now).Replace('{ added }'#10, '{ added }'#13#10)) else pDamage(Now);
        if Now <> nil then TFile.WriteAllBytes(Path, Now);
        Result:= Default(TEncRun);
      end);
    try
      Result:= Proof.Check(ekBomCyrillic, epOther, pEol).Verdict;
    finally
      Proof.Free;
      TDLWorkDir.Drop(Work);
    end;
  end;

begin
  Assert.AreEqual(Ord(evSame), Ord(VerdictOf(function(pNow: TBytes): TBytes begin Result:= pNow; end, elCrlf)), 'no damage');
  Assert.AreEqual(Ord(evSame), Ord(VerdictOf(function(pNow: TBytes): TBytes begin Result:= pNow; end, elLf)), 'no damage, LF');
  Assert.AreEqual(Ord(evWrong), Ord(VerdictOf(function(pNow: TBytes): TBytes begin Result:= Copy(pNow, 3); end, elCrlf)), 'BOM lost');
  Assert.AreEqual(Ord(evWrong), Ord(VerdictOf(function(pNow: TBytes): TBytes
    begin
      Result:= TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(TEncoding.ANSI.GetString(Copy(pNow, 3)));
    end, elCrlf)), 'encoded twice');
  Assert.AreEqual(Ord(evWrong), Ord(VerdictOf(function(pNow: TBytes): TBytes
    begin
      Result:= TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(TEncoding.UTF8.GetString(Copy(pNow, 3)).Replace(#13#10, #10).Replace(#10, #13#10));
    end, elMixed)), 'mixed line ends made one');
  Assert.AreEqual(Ord(evSilent), Ord(VerdictOf(function(pNow: TBytes): TBytes begin Result:= nil; end, elCrlf)), 'nothing written, nothing said');
end;

initialization
  TestDataProviderManager.RegisterProvider('DLTV290EncProof', TProvider);
  TDUnitX.RegisterTestFixture(TDLV290EncProofVerbsTest);

end.
