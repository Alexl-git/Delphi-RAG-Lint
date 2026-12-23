unit DLT.V230fpfix23c.LibraryCalls;

/// <summary>2.3 lane FPFIX23C: doc-engine-refresh on a managed facts block whose stored `Calls:` line names a
/// LIBRARY routine the project index cannot render (self-LoopZero 2.2: ~3,217 of 4,010 findings, "names facts in
/// unit(s) this index does not hold"), and the scope disagreement where `lint &lt;file&gt; --rule doc-engine-refresh`
/// answered 0 while lint-all reported the block.</summary>
/// <remarks>One fixture project is written, indexed with the platform library (read only), documented by the
/// engine, then four blocks are edited by hand: W1 gains a `Calls:` entry for the library routine its body really
/// calls (TList&lt;Integer&gt;.Create, a member access the renderer does not list); W2 gains a library routine its
/// body never names (TStringList.Sort); W3's body gains a new call after documenting (a real stale block); W4
/// gains a routine of a unit neither DB holds. Each block is asked in BOTH scopes -- lint-all and
/// `lint &lt;file&gt; --rule doc-engine-refresh` without --project-rules. RED on the base b55e42c21: W1 fires in
/// lint-all; W2-W4 are silent in the file scope. W3 is the positive control: it fires in both scopes after the fix.
/// 2.4 FPFIX24-8 P1 (owner ruling O-FP1): W2 and W4 name facts this index does not hold -- a limit of the index, not
/// drift -- so they are silent in both scopes now (they fired 'names facts in unit(s) this index does not hold' in 2.3). W5 is W1 inside a class, where the seealso list is capped at five and the writer that rendered the
/// library callee kept one sibling fewer. W6: the stored `System.SysUtils.SameText/2` where the fresh render lists the
/// unresolved call bare (`SameText`). W7: a property getter (`TStringBuilder.GetLength`) the body reads as `B.Length`.
/// Library DB: DLTESTER_LIBRARY_DB, else the machine library path. Category v230fpfix23c.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be built.</summary>
  EFx23CSetup = class(Exception);

  /// <summary>doc-engine-refresh against library calls the project index cannot render, in both scopes.</summary>
  [TestFixture]
  [Category('v230fpfix23c')]
  TDLV230Fpfix23cLibraryCalls = class
  strict private
    FWork, FSrc, FDb, FUnit, FSetupError, FAllOut, FFileOut: string;
    function MessagesFor(const pJson, pRoutine: string): string;
    function Engine(const pArgs: array of string): TDLRunResult;
  public
    /// <summary>Writes, indexes, documents and edits the fixture, then runs both lint scopes once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The doc-engine-refresh messages reported on one routine's block in one scope.</summary>
    /// <param name="pScope">all = lint-all; file = lint &lt;file&gt; --rule doc-engine-refresh.</param>
    /// <param name="pRoutine">W1..W7.</param>
    /// <param name="pExpected">'' = no finding on the block; otherwise a text the message must contain.</param>
    [Test]
    [TestCase('W1 library call the body makes, lint-all', 'all,W1,')]
    [TestCase('W1 library call the body makes, file', 'file,W1,')]
    [TestCase('W2 library routine the body never names, lint-all', 'all,W2,')]
    [TestCase('W2 library routine the body never names, file', 'file,W2,')]
    [TestCase('W3 real stale block (new call), lint-all', 'all,W3,managed facts block is out of date')]
    [TestCase('W3 real stale block (new call), file', 'file,W3,managed facts block is out of date')]
    [TestCase('W4 unit neither DB holds, lint-all', 'all,W4,')]
    [TestCase('W4 unit neither DB holds, file', 'file,W4,')]
    [TestCase('W5 library callee in a capped seealso list, lint-all', 'all,W5,')]
    [TestCase('W5 library callee in a capped seealso list, file', 'file,W5,')]
    [TestCase('W6 unresolved call the fresh render lists bare, lint-all', 'all,W6,')]
    [TestCase('W6 unresolved call the fresh render lists bare, file', 'file,W6,')]
    [TestCase('W7 property getter of a library class, lint-all', 'all,W7,')]
    [TestCase('W7 property getter of a library class, file', 'file,W7,')]
    procedure BlockVerdict(const pScope, pRoutine, pExpected: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  DLT.WorkDir;

const
  PROG = 'Fx23C';
  LIBRARY_DB_DEFAULT = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@d526 -- REVIEWED 2026-12-21 v230 FPFIX23C: the platform library DB lives at this fixed machine path (DLTESTER_LIBRARY_DB overrides); read only
  MSG_LEN = 900;
  RULE = 'doc-engine-refresh';
  SEEALSO_LINE = '/// <seealso cref="Fx23CU.Helper"/>';
  HELPER = 'Fx23CU.Helper';
  DPR =
    'program Fx23C;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  Fx23CU in ''Fx23CU.pas'';'#10 +
    'begin'#10'  W1;'#10'  W2;'#10'  W3;'#10'  W4;'#10'end.'#10;
  BODY =
    'var L: TList<Integer>;'#10'begin'#10'  L:= TList<Integer>.Create;'#10'  if Helper = 2 then L.Clear;'#10 +
    '  L.Free;'#10;
  UNIT_TEXT =
    'unit Fx23CU;'#10#10'interface'#10#10'uses'#10'  System.SysUtils, System.Classes, System.Generics.Collections;'#10#10 +
    '/// <summary>Helper.</summary>'#10'function Helper: Integer;'#10 +
    '/// <summary>Helper2.</summary>'#10'procedure Helper2;'#10 +
    '/// <summary>W1.</summary>'#10'procedure W1;'#10 +
    '/// <summary>W2.</summary>'#10'procedure W2;'#10 +
    '/// <summary>W3.</summary>'#10'procedure W3;'#10 +
    '/// <summary>W4.</summary>'#10'procedure W4;'#10 +
    '/// <summary>W6.</summary>'#10'procedure W6;'#10'/// <summary>W7.</summary>'#10'procedure W7;'#10#10 +
    'type'#10'  /// <summary>C.</summary>'#10'  TFxC = class'#10'  public'#10 +
    '    /// <summary>A1.</summary>'#10'    procedure A1;'#10'    /// <summary>A2.</summary>'#10'    procedure A2;'#10 +
    '    /// <summary>A3.</summary>'#10'    procedure A3;'#10'    /// <summary>A4.</summary>'#10'    procedure A4;'#10 +
    '    /// <summary>A5.</summary>'#10'    procedure A5;'#10'    /// <summary>W5.</summary>'#10'    procedure W5;'#10 +
    '  end;'#10#10 +
    'implementation'#10#10 +
    'function Helper: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10#10 +
    'procedure Helper2;'#10'begin'#10'end;'#10#10 +
    'procedure W1;'#10 + BODY + 'end;'#10#10 +
    'procedure W2;'#10 + BODY + 'end;'#10#10 +
    'procedure W3;'#10 + BODY + '  {W3}'#10'end;'#10#10 +
    'procedure W4;'#10 + BODY + 'end;'#10#10 +
    'procedure W6;'#10'begin'#10'  if SameText(''a'', ''b'') then Helper;'#10'end;'#10#10 +
    'procedure W7;'#10'var B: TStringBuilder;'#10'begin'#10'  B:= TStringBuilder.Create;'#10 +
    '  if B.Length = Helper then B.Clear;'#10'  B.Free;'#10'end;'#10#10 +
    'procedure TFxC.A1;'#10'begin'#10'end;'#10'procedure TFxC.A2;'#10'begin'#10'end;'#10 +
    'procedure TFxC.A3;'#10'begin'#10'end;'#10'procedure TFxC.A4;'#10'begin'#10'end;'#10 +
    'procedure TFxC.A5;'#10'begin'#10'end;'#10#10 +
    'procedure TFxC.W5;'#10'var L: TList<Integer>;'#10'begin'#10'  L:= TList<Integer>.Create;'#10'  A1;'#10'  L.Free;'#10'end;'#10#10 +
    'end.'#10;

function TDLV230Fpfix23cLibraryCalls.Engine(const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, FWork);
end;

function LibraryDb: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_LIBRARY_DB');
  if Result = '' then Result:= LIBRARY_DB_DEFAULT;
end;

{ pText with the `Calls:` line pOldCalls of the block directly above `procedure pRoutine;` made pNewCalls, and a seealso
  line for pCref after the Helper one. }
function WithStoredCall(const pText, pRoutine, pOldCalls, pNewCalls, pCref: string): string;
begin
  var Decl: Integer:= pText.IndexOf('procedure ' + pRoutine + ';');
  var Head: Integer:= pText.IndexOf('/// <summary>' + pRoutine + '.</summary>');
  var CallsLine: string:= 'Calls: ' + pOldCalls + '</para>';
  var C: Integer:= if Head < 0 then -1 else pText.IndexOf(CallsLine, Head);
  var S: Integer:= pText.IndexOf(SEEALSO_LINE, C);
  if (Decl < 0) or (C < 0) or (S < 0) or (S > Decl) then
    raise EFx23CSetup.Create('no engine block above ' + pRoutine + ': ' + Copy(pText, 1, MSG_LEN));
  Result:= pText.Substring(0, S + Length(SEEALSO_LINE)) + #13#10'/// <seealso cref="' + pCref + '"/>' +
           pText.Substring(S + Length(SEEALSO_LINE));
  Result:= Result.Substring(0, C) + 'Calls: ' + pNewCalls + '</para>' + Result.Substring(C + Length(CallsLine));
end;

{ W5's block as a writer that rendered the library callee leaves it: the entry in `Calls:`, its seealso right after
  the first, and the capped list one sibling (A5) shorter. }
function WithCappedStoredCall(const pText: string): string;
const
  A1_SEE = '    /// <seealso cref="Fx23CU.TFxC.A1"/>'#13#10;
  A5_SEE = '    /// <seealso cref="Fx23CU.TFxC.A5"/>'#13#10;
begin
  var Head: Integer:= pText.IndexOf('/// <summary>W5.</summary>');
  var C: Integer:= if Head < 0 then -1 else pText.IndexOf('Calls: Fx23CU.TFxC.A1</para>', Head);
  var S: Integer:= if C < 0 then -1 else pText.IndexOf(A1_SEE, C);
  var F: Integer:= if S < 0 then -1 else pText.IndexOf(A5_SEE, S);
  if F < 0 then raise EFx23CSetup.Create('no capped engine block above W5: ' + Copy(pText, 1, MSG_LEN));
  Result:= pText.Substring(0, F) + pText.Substring(F + Length(A5_SEE));
  Result:= Result.Substring(0, S + Length(A1_SEE)) +
           '    /// <seealso cref="System.Generics.Collections.TList.Create"/>'#13#10 + Result.Substring(S + Length(A1_SEE));
  Result:= Result.Substring(0, C) + 'Calls: Fx23CU.TFxC.A1, System.Generics.Collections.TList.Create/0</para>' +
           Result.Substring(C + Length('Calls: Fx23CU.TFxC.A1</para>'));
end;

procedure TDLV230Fpfix23cLibraryCalls.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230fpfix23c');
  try
    if not TFile.Exists(LibraryDb) then raise EFx23CSetup.Create('no library DB ' + LibraryDb);
    FSrc:= TPath.Combine(FWork, 'src');
    TDirectory.CreateDirectory(FSrc);
    var DprPath: string:= TPath.Combine(FSrc, PROG + '.dpr');
    FUnit:= TPath.Combine(FSrc, 'Fx23CU.pas');
    TDLWorkDir.WriteAsciiCrlf(DprPath, DPR);
    TDLWorkDir.WriteAsciiCrlf(FUnit, UNIT_TEXT);
    FDb:= TPath.Combine(FWork, 'fx23c.sqlite');
    var Run: TDLRunResult:= Engine(['index', FSrc, '--db', FDb, '--library-db', LibraryDb, '--quiet']);
    if not TFile.Exists(FDb) then raise EFx23CSetup.Create('index made no db: ' + Copy((Run.StdOut + Run.StdErr), 1, MSG_LEN));
    Run:= Engine(['document', '--unit', FUnit, '--db', FDb, '--library-db', LibraryDb, '--apply', '--no-backup']);
    if Run.ExitCode <> 0 then raise EFx23CSetup.Create('document failed: ' + Copy((Run.StdOut + Run.StdErr), 1, MSG_LEN));
    var Text: string:= TFile.ReadAllText(FUnit);
    if not Text.Contains('drag-lint:auto BEGIN') then
      raise EFx23CSetup.Create('document wrote no block: ' + Copy(Run.StdOut + Run.StdErr, 1, MSG_LEN));
    Text:= WithStoredCall(Text, 'W1', HELPER, HELPER + ', System.Generics.Collections.TList.Create/0',
                          'System.Generics.Collections.TList.Create');
    Text:= WithStoredCall(Text, 'W2', HELPER, HELPER + ', System.Classes.TStringList.Sort/0', 'System.Classes.TStringList.Sort');
    Text:= WithStoredCall(Text, 'W4', HELPER, HELPER + ', Nowhere.Gone.TThing.Run/0', 'Nowhere.Gone.TThing.Run');
    Text:= WithStoredCall(Text, 'W6', HELPER + ', SameText', HELPER + ', System.SysUtils.SameText/2', 'System.SysUtils.SameText');
    Text:= WithStoredCall(Text, 'W7', HELPER, HELPER + ', System.SysUtils.TStringBuilder.GetLength',
                          'System.SysUtils.TStringBuilder.GetLength');
    Text:= Text.Replace('  {W3}', '  Helper2;');
    Text:= WithCappedStoredCall(Text);
    TFile.WriteAllText(FUnit, Text, TEncoding.ASCII);
    Run:= Engine(['index', FSrc, '--db', FDb, '--library-db', LibraryDb, '--quiet']);
    if Run.ExitCode <> 0 then raise EFx23CSetup.Create('reindex failed: ' + Copy((Run.StdOut + Run.StdErr), 1, MSG_LEN));
    FAllOut := Engine(['lint-all', '--db', FDb, '--library-db', LibraryDb, '--rule', RULE, '--json']).StdOut;
    FFileOut:= Engine(['lint', FUnit, '--db', FDb, '--library-db', LibraryDb, '--rule', RULE, '--json']).StdOut;
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v230 FPFIX23C: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230Fpfix23cLibraryCalls.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ The RULE messages of pJson (a lint --json array) whose start_line lies on pRoutine's doc block: from its
  `/// <summary>pRoutine.</summary>` line to its `procedure pRoutine;` line. Joined by ' | '. }
function TDLV230Fpfix23cLibraryCalls.MessagesFor(const pJson, pRoutine: string): string;
begin
  var Found: TArray<string>:= nil;
  var Lines: TArray<string>:= TFile.ReadAllLines(FUnit);
  var First: Integer:= 0;
  var Last: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if Trim(Lines[I]) = '/// <summary>' + pRoutine + '.</summary>' then First:= I + 1
    else if (Trim(Lines[I]) = 'procedure ' + pRoutine + ';') and (Last = 0) then Last:= I + 1;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Substring(pJson.IndexOf('[')));
  if Root is not TJSONArray then
  begin
    Root.Free;
    raise EFx23CSetup.Create('not a JSON array: ' + Copy(pJson, 1, MSG_LEN));
  end;
  try
    for var V: TJSONValue in TJSONArray(Root) do
    begin
      var Line: Integer:= V.GetValue<Integer>('start_line');
      if (V.GetValue<string>('rule') = RULE) and (Line >= First) and (Line <= Last) then
        Found:= Found + [V.GetValue<string>('message')];
    end;
  finally
    Root.Free;
  end;
  Result:= string.Join(' | ', Found);
end;

procedure TDLV230Fpfix23cLibraryCalls.BlockVerdict(const pScope, pRoutine, pExpected: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Got: string:= MessagesFor(if pScope = 'all' then FAllOut else FFileOut, pRoutine);
  if pExpected = '' then
    Assert.AreEqual('', Got, pScope + ' ' + pRoutine)
  else
    Assert.IsTrue(Got.Contains(pExpected), pScope + ' ' + pRoutine + ' expected "' + pExpected + '", got "' + Got + '"');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230Fpfix23cLibraryCalls);

end.
