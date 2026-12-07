unit DLT.T4e6.CompletionTextGuard;

/// <summary>Twin of run_completion_text_guard.ps1: builds tests\autotest\fixtures\completiontext\CompletionTextHarness.dpr (dcc64,
/// DragLint.Plugin.CompletionText) and checks how a completion row READS (kind word, parameters, return type, controls, consts).</summary>
/// <remarks>FIXDCC: the harness compile goes through TT4e6.GatedBat (one TT4eDcc slot) in a TT4e6Fx scratch copy laid out like the
/// repo (the dpr names its unit with a relative "in" path four levels up), never in the tree. PowerShell -eq / -like / -match are
/// case-insensitive, so the twin compares case-insensitively too. 16 checks -> 16 tests. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_completion_text_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CompletionTextGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds (gated) and runs the harness once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CompletionTextGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e6.Common;

const
  BUILD = 'CompletionTextHarness.dpr builds (Win64 Debug)';
  RAN = 'harness ran to completion';
  F_WORD = 'FUNC: the kind is a WORD, not a letter';
  F_OLD = 'FUNC: the OLD row used the letter (guard discriminates)';
  F_PARAMS = 'FUNC: parameters stay attached to the name -- Split(...)';
  F_RET = 'FUNC: the return type is rendered after a colon';
  P_PROC = 'PROC: a procedure shows parameters and NO return type';
  P_PROP = 'PROP: a property shows its declared type';
  C_NEST = 'CONTROL: a nested parenthesis does not split the parameter list';
  C_NEST2 = 'CONTROL: the nested parameter list survives whole';
  C_BARE = 'CONTROL: no signature -> nothing appended';
  C_BROKEN = 'CONTROL: an unbalanced signature is shown verbatim';
  K_TYPED = 'CONST: a typed const keeps its colon';
  K_VALUE = 'CONST: a const with no inferable type drops the colon';
  K_STRAY = 'CONST: no stray colon before an "=" value';
  K_ARRAY = 'CONST: a declared array type keeps its colon';
  IDS: array[0..15] of string = (BUILD, RAN, F_WORD, F_OLD, F_PARAMS, F_RET, P_PROC, P_PROP, C_NEST, C_NEST2, C_BARE, C_BROKEN,
    K_TYPED, K_VALUE, K_STRAY, K_ARRAY);
  LOG_LINES = 6;
  HEAD_LINES = 3;
  FIX = 'tests\autotest\fixtures\completiontext';
  PLUGIN_UNIT = 'src\delphi-plugin\DragLint.Plugin.CompletionText.pas';

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4e6CompletionTextGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6completiontext');
  try
    Fx.CopyFixture(FIX, FIX);
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Fx.P(PLUGIN_UNIT)));
    TFile.Copy(TDLPaths.Repo(PLUGIN_UNIT), Fx.P(PLUGIN_UNIT), True);
    var Out: string:= Fx.P(FIX + '\Win64\Debug');
    TDirectory.CreateDirectory(Out);
    var B: TDLProcResult:= TT4e6.GatedBat(Fx.Work, ['cd /d "' + Fx.P(FIX) + '"',
      'dcc64 -CC -U"' + Fx.P('src\delphi-plugin') + '" -E"' + Out + '" -N0"' + Out + '" CompletionTextHarness.dpr']);
    var Ok: Boolean:= B.Both.Contains('BUILD_EXITCODE=0') and not B.Both.Contains('Error:');
    FRec.Add(BUILD, Ok, TT4e6.Tail(B.Both, LOG_LINES));
    var Exe: string:= TPath.Combine(Out, 'CompletionTextHarness.exe');
    if not (Ok and TFile.Exists(Exe)) then
    begin
      TT4e6.NotReached(FRec, IDS, 1, 'FATAL: harness exe not found at ' + Exe);
      Exit;
    end;
    var R: TDLProcResult:= TDLProcess.Run(Exe, [], Fx.Work);
    var Kv: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var L: string in TT4e6.Lines(R.Both) do
      begin
        var M: TMatch:= TRegEx.Match(L, '^\s*([A-Za-z0-9_.]+)=(.*)$');
        if M.Success then
          Kv.AddOrSetValue(M.Groups[1].Value.ToUpper, M.Groups[2].Value.Trim);
      end;
      var K: TFunc<string, string>:= function(pKey: string): string
        begin
          if not Kv.TryGetValue(pKey, Result) then
            Result:= '';
        end;
      var Head: TArray<string>:= TT4e6.Lines(R.Both);
      FRec.Add(RAN, Rx(R.Both, 'DONE'), string.Join(' | ', Head, 0, (if Length(Head) < HEAD_LINES then Length(Head) else HEAD_LINES)));
      FRec.Add(F_WORD, StartsText('function ', K('FUNC.NEW')), 'got ''' + K('FUNC.NEW') + '''');
      FRec.Add(F_OLD, StartsText('f ', K('FUNC.OLD')), 'got ''' + K('FUNC.OLD') + '''');
      FRec.Add(F_PARAMS, Rx(K('FUNC.NEW'), 'Split\(const S: string; ASep: Char\)'), 'got ''' + K('FUNC.NEW') + '''');
      FRec.Add(F_RET, Rx(K('FUNC.NEW'), ':\s*TArray<string>$'), 'got ''' + K('FUNC.NEW') + '''');
      FRec.Add(P_PROC, Rx(K('PROC.NEW'), 'SetBounds\(ALeft, ATop, AWidth, AHeight: Integer\)$'), 'got ''' + K('PROC.NEW') + '''');
      FRec.Add(P_PROP, SameText(K('PROP.NEW'), 'property Enabled: Boolean'), 'got ''' + K('PROP.NEW') + '''');
      FRec.Add(C_NEST, Rx(K('NESTED.NEW'), ':\s*Integer$'), 'got ''' + K('NESTED.NEW') + '''');
      FRec.Add(C_NEST2, Rx(K('NESTED.NEW'), 'array of \(Byte\)\)'), 'got ''' + K('NESTED.NEW') + '''');
      FRec.Add(C_BARE, SameText(K('BARE.NEW'), 'variable Counter'), 'got ''' + K('BARE.NEW') + '''');
      FRec.Add(C_BROKEN, Rx(K('BROKEN.NEW'), '\(const S: string$'), 'got ''' + K('BROKEN.NEW') + '''');
      FRec.Add(K_TYPED, SameText(K('CONSTTYPED.NEW'), 'const MaxItems: Integer = 100'), 'got ''' + K('CONSTTYPED.NEW') + '''');
      FRec.Add(K_VALUE, SameText(K('CONSTVALUE.NEW'), 'const Derived = MaxItems * 2'), 'got ''' + K('CONSTVALUE.NEW') + '''');
      FRec.Add(K_STRAY, not Rx(K('CONSTVALUE.NEW'), ':\s*='), 'got ''' + K('CONSTVALUE.NEW') + '''');
      FRec.Add(K_ARRAY, SameText(K('CONSTARRAY.NEW'), 'const Names: array[0..1] of string = (''a'', ''b'')'),
        'got ''' + K('CONSTARRAY.NEW') + '''');
    finally
      Kv.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CompletionTextGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CompletionTextGuardTest.TT4e6CompletionTextGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CompletionTextGuardCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4e6CompletionTextGuardTest);

end.
