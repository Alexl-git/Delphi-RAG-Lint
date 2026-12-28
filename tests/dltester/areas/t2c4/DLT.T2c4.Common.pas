unit DLT.T2c4.Common;

/// <summary>Shared helpers of the t2c4 twins (DTEST2c helper 4, the convert_apply_* runners): a check
/// recorder with a DUnitX test-case provider (one test per runner Check), a scratch fixture folder with
/// index / convert-apply / compile helpers, and small JSON item helpers.</summary>
/// <remarks>The old runners are sequential scripts (apply, read back, restore, re-index, apply again), so a
/// twin runs its whole script ONCE in [SetupFixture], records every Check into a TC4Rec, and one test case
/// per Check id asserts the recorded verdict. Every engine call runs in-process through TDLEngine, one at a
/// time. Scratch space comes only from TDLWorkDir (run root, hygiene rule).</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  System.Rtti,
  DUnitX.Types,
  DUnitX.InternalDataProvider,
  DUnitX.TestDataProvider,
  DUnitX.TestFramework;

const
  /// <summary>Exit code of a halted duplicate test-method registration (instead of Runtime error 217).</summary>
  EXIT_DUPLICATE_REGISTRATION = 3;

type
  /// <summary>Records the verdict of every Check of one twin run.</summary>
  TC4Rec = class
  strict private
    FOk: TDictionary<string, Boolean>;
    FDetail: TDictionary<string, string>;
  public
    /// <summary>Constructor: creates an empty recorder.</summary>
    constructor Create;
    /// <summary>Frees the recorder.</summary>
    destructor Destroy; override;
    /// <summary>Records one check.</summary>
    /// <param name="pId">Check id (as in the runner, e.g. T1).</param>
    /// <param name="pOk">The verdict.</param>
    /// <param name="pDetail">Text shown when the check is red.</param>
    procedure Add(const pId: string; pOk: Boolean; const pDetail: string = '');
    /// <summary>Asserts one recorded check: red with the runner's detail, or red when it never ran.</summary>
    /// <param name="pId">Check id.</param>
    procedure AssertCheck(const pId: string);
    /// <summary>Number of recorded checks.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>Verdicts that are red (a SKIP detail counts as green, as AssertCheck books it).</summary>
    /// <param name="pFailed">Receives the red check ids with their detail, joined by ' | '.</param>
    /// <returns>The number of red checks.</returns>
    function Failures(out pFailed: string): Integer;
    /// <summary>Takes over every check of another recorder.</summary>
    /// <param name="pOther">The source; unchanged.</param>
    procedure TakeFrom(pOther: TC4Rec);
    /// <summary>Runs a group of checks that hold a time limit, and records its last run. A red group is run again with the same limits only when the
    /// processors were full meanwhile (DLT.UnderLoad).</summary>
    /// <param name="pName">Names the group in the note on the error stream.</param>
    /// <param name="pGroup">Records the group in the recorder it is given.</param>
    procedure Timed(const pName: string; const pGroup: TProc<TC4Rec>);
  end;

  /// <summary>Check ids of each twin test method, read by the test-case provider.</summary>
  TC4Registry = class
  public
    /// <summary>Registers the ids of one test method (method names are unique over the area).</summary>
    /// <param name="pMethod">Test method name.</param>
    /// <param name="pIds">The check ids in runner order.</param>
    /// <remarks>Runs in unit initialization sections, where an exception ends the process with a bare "Runtime error 217". A duplicate method name (a second twin would silently replace the first twin's ids and turn it red) therefore prints DuplicateMessage to stderr and halts with exit code 3 instead of raising.</remarks>
    class procedure Add(const pMethod: string; const pIds: array of string);
    /// <summary>Non-halting form of Add.</summary>
    /// <param name="pMethod">Test method name.</param>
    /// <param name="pIds">The check ids in runner order.</param>
    /// <param name="pError">Empty on success; on a duplicate, the DuplicateMessage text.</param>
    /// <returns>True when registered; False when the method name was already registered (the first ids are kept).</returns>
    class function TryAdd(const pMethod: string; const pIds: array of string; out pError: string): Boolean;
    /// <summary>Text of the duplicate-registration refusal.</summary>
    /// <param name="pMethod">The duplicated method name.</param>
    /// <param name="pUnits">The units that declare a class with that method (UnitsDeclaring).</param>
    /// <returns>One line naming the method and every unit.</returns>
    class function DuplicateMessage(const pMethod: string; const pUnits: TArray<string>): string;
    /// <summary>Units declaring a class that has a method of this name (RTTI of the linked program).</summary>
    /// <param name="pMethod">Method name.</param>
    /// <returns>The unit names, sorted, without duplicates.</returns>
    class function UnitsDeclaring(const pMethod: string): TArray<string>;
    /// <summary>The ids of a test method.</summary>
    /// <param name="pMethod">Test method name.</param>
    /// <returns>The ids.</returns>
    class function Ids(const pMethod: string): TArray<string>;
  end;

  /// <summary>One convert-apply (or other engine) run: exit code, merged output, parsed JSON (nil when none).</summary>
  TC4Res = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>stdout and stderr merged (as the runners do with 2&gt;&amp;1).</summary>
    Out: string;
    /// <summary>The first JSON object of the output; owned by the TC4Fx that made it.</summary>
    J: TJSONValue;
  end;

  /// <summary>A scratch folder holding a copied or written fixture, with its index DB.</summary>
  TC4Fx = class
  strict private
    FWork: string;
    FKeep: TObjectList<TJSONValue>;
    FNames: TList<string>;
    FBytes: TList<TBytes>;
    FCwd: string;
    FOutOnly: Boolean;
    FTag: string;
  public
    /// <summary>The tag the folder was made with.</summary>
    property Tag: string read FTag;
    /// <summary>Makes the scratch folder.</summary>
    /// <param name="pTag">Readable tag.</param>
    constructor Create(const pTag: string);
    /// <summary>Drops the folder and frees the parsed JSON.</summary>
    destructor Destroy; override;
    /// <summary>Working directory of the next Run calls; empty means the scratch folder.</summary>
    property Cwd: string read FCwd write FCwd;
    /// <summary>When true, Run returns stdout only (the runner discarded stderr with 2&gt;$null).</summary>
    property OutOnly: Boolean read FOutOnly write FOutOnly;
    /// <summary>The scratch folder.</summary>
    /// <returns>Absolute path.</returns>
    property Work: string read FWork;
    /// <summary>Path of a name inside the scratch folder.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>The absolute path.</returns>
    function P(const pName: string): string;
    /// <summary>The default index DB path (fx.sqlite).</summary>
    /// <returns>The path.</returns>
    function Db: string;
    /// <summary>Copies a repo fixture folder into the scratch folder (top level and subfolders).</summary>
    /// <param name="pRepoRel">Repo-relative fixture folder.</param>
    /// <param name="pSub">Optional subfolder of the scratch folder to copy into.</param>
    procedure CopyFixture(const pRepoRel: string; const pSub: string = '');
    /// <summary>Writes 7-bit ASCII text with CRLF line ends (LF or CRLF input); creates the folder.</summary>
    /// <param name="pName">Relative name.</param>
    /// <param name="pText">The text.</param>
    procedure Put(const pName, pText: string);
    /// <summary>Reads a file as ASCII text.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>The text.</returns>
    function Text(const pName: string): string;
    /// <summary>Reads a file as bytes.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>The bytes.</returns>
    function Bytes(const pName: string): TBytes;
    /// <summary>Remembers the bytes of files for Restore.</summary>
    /// <param name="pNames">Relative names.</param>
    procedure Snapshot(const pNames: array of string);
    /// <summary>Writes every snapshot file back.</summary>
    procedure Restore;
    /// <summary>Writes one snapshot file back.</summary>
    /// <param name="pName">Relative name.</param>
    procedure RestoreOne(const pName: string);
    /// <summary>The snapshot bytes of a file.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>The bytes.</returns>
    function Orig(const pName: string): TBytes;
    /// <summary>Runs `index &lt;pPath&gt; --db &lt;pDb&gt;`.</summary>
    /// <param name="pPath">Folder (default: the scratch folder).</param>
    /// <param name="pDb">DB path (default: Db).</param>
    /// <returns>The run result.</returns>
    function Index(const pPath: string = ''; const pDb: string = ''): TC4Res;
    /// <summary>Runs `index --project &lt;pProject&gt; --db &lt;pDb&gt;`.</summary>
    /// <param name="pProject">Project file (.dpr/.dproj).</param>
    /// <param name="pDb">DB path (default: Db).</param>
    /// <returns>The run result.</returns>
    function IndexProject(const pProject: string; const pDb: string = ''): TC4Res;
    /// <summary>Runs `convert-apply --unit --rules --db` plus extra arguments; parses JSON when --format json is present.</summary>
    /// <param name="pUnit">Unit path.</param>
    /// <param name="pRules">Rules path.</param>
    /// <param name="pExtra">Extra arguments.</param>
    /// <param name="pDb">DB path (default: Db).</param>
    /// <returns>The run result.</returns>
    function Apply(const pUnit, pRules: string; const pExtra: array of string; const pDb: string = ''): TC4Res;
    /// <summary>Runs any engine verb with merged output and parses its JSON when present.</summary>
    /// <param name="pArgs">The arguments.</param>
    /// <returns>The run result.</returns>
    /// <remarks>It runs the engine that is compiled into this tester. DLTESTER_ENGINE_EXE alone does not change that; set
    /// DLTESTER_ENGINE_MODE=exe too, and the engine it names is started instead (DLT.Engine).</remarks>
    function Run(const pArgs: array of string): TC4Res;
    /// <summary>Compiles a generated program that uses the given units with dcc64 (rsvars + bat, Win64).</summary>
    /// <param name="pProg">Program name.</param>
    /// <param name="pUnits">Unit names (found in the scratch folder).</param>
    /// <returns>The compiler output, ending in BUILD_EXITCODE=n.</returns>
    function Compile(const pProg: string; const pUnits: array of string): string;
    /// <summary>Compiles an existing project file with dcc64 (rsvars + bat, Win64) into bin and dcu subfolders of its folder.</summary>
    /// <param name="pDir">The folder holding the project and its units.</param>
    /// <param name="pDpr">Project file name inside the folder.</param>
    /// <returns>The compiler output, ending in BUILD_EXITCODE=n.</returns>
    function CompileProject(const pDir, pDpr: string): string;
    /// <summary>Builds (once per process) a small Delphi checker from tests\tools\checkers\<pName>.dpr with dcc64.</summary>
    /// <param name="pName">Checker name, e.g. DfmLoadCheck.</param>
    /// <param name="pNamespaces">dcc64 -NS value (unit scope names).</param>
    /// <returns>The exe path, or '' when it could not be built.</returns>
    class function CheckerExe(const pName, pNamespaces: string): string;
    /// <summary>Runs a checker exe over files and returns its output lines.</summary>
    /// <param name="pExe">The exe from CheckerExe ('' gives one FAIL line).</param>
    /// <param name="pPaths">The files.</param>
    /// <returns>The output lines.</returns>
    class function CheckerRun(const pExe: string; const pPaths: array of string): TArray<string>;
  end;

  /// <summary>Test-case provider: one case per registered check id of a test method.</summary>
  TC4Provider = class(TTestDataProvider)
  public
    /// <summary>Constructor: nothing to set up: the ids come from TC4Registry.</summary>
    constructor Create; override;
    /// <summary>Number of ids registered for the method.</summary>
    /// <param name="pMethodName">Test method name.</param>
    /// <returns>The count.</returns>
    function GetCaseCount(const pMethodName: string): Integer; override;
    /// <summary>The id as case name.</summary>
    /// <param name="pMethodName">Test method name.</param>
    /// <param name="pCaseNumber">Case number.</param>
    /// <returns>The id.</returns>
    function GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string; override;
    /// <summary>The single parameter: the id.</summary>
    /// <param name="pMethodName">Test method name.</param>
    /// <param name="pCaseNumber">Case number.</param>
    /// <returns>The parameter array.</returns>
    function GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray; override;
  end;

/// <summary>Items of a JSON result whose kind equals pKind.</summary>
/// <param name="pJ">Parsed result (may be nil).</param>
/// <param name="pKind">The kind text.</param>
/// <returns>The matching item objects (owned by the result).</returns>
function C4Kinds(pJ: TJSONValue; const pKind: string): TArray<TJSONObject>;

/// <summary>A string field of an item ('' when absent).</summary>
/// <param name="pO">The item.</param>
/// <param name="pKey">The key.</param>
/// <returns>The field as text.</returns>
function C4Str(pO: TJSONValue; const pKey: string): string;

/// <summary>An integer field of an item (0 when absent).</summary>
/// <param name="pO">The item.</param>
/// <param name="pKey">The key.</param>
/// <returns>The field as integer.</returns>
function C4Int(pO: TJSONValue; const pKey: string): Integer;

/// <summary>PowerShell @(x).Count of a JSON field: array length, 1 for any other present non-null value, 0 when absent or null.</summary>
/// <param name="pJ">Parsed result (may be nil).</param>
/// <param name="pPath">Dotted path with optional [index] steps.</param>
/// <returns>The count.</returns>
function C4Len(pJ: TJSONValue; const pPath: string): Integer;

/// <summary>The elements of a JSON array field as strings (a scalar gives one element, absent gives none).</summary>
/// <param name="pJ">Parsed result (may be nil).</param>
/// <param name="pPath">Dotted path with optional [index] steps.</param>
/// <returns>The element texts.</returns>
function C4Strs(pJ: TJSONValue; const pPath: string): TArray<string>;

/// <summary>The object elements of a JSON array field.</summary>
/// <param name="pJ">Parsed result (may be nil).</param>
/// <param name="pPath">Dotted path with optional [index] steps.</param>
/// <returns>The objects (owned by the result).</returns>
function C4Objs(pJ: TJSONValue; const pPath: string): TArray<TJSONObject>;

/// <summary>True when a JSON field is the JSON literal true (not the string 'true').</summary>
/// <param name="pJ">Parsed result (may be nil).</param>
/// <param name="pPath">Dotted path.</param>
/// <returns>Whether it is JSON true.</returns>
function C4IsTrue(pJ: TJSONValue; const pPath: string): Boolean;

/// <summary>Counts items grouped by path, sorted by name, as 'a=1,b=2' (the runners' Tally).</summary>
/// <param name="pItems">The items.</param>
/// <returns>The tally text.</returns>
function C4Tally(const pItems: TArray<TJSONObject>): string;

/// <summary>Case-insensitive regular-expression match (PowerShell -match).</summary>
/// <param name="pText">Subject.</param>
/// <param name="pPattern">Pattern.</param>
/// <returns>True when it matches.</returns>
function C4Rx(const pText, pPattern: string): Boolean;

/// <summary>Number of matches of a case-sensitive pattern (regex Matches count).</summary>
/// <param name="pText">Subject.</param>
/// <param name="pPattern">Pattern.</param>
/// <returns>The count.</returns>
function C4Cnt(const pText, pPattern: string): Integer;

/// <summary>Counts occurrences of a plain substring (ordinal, case-sensitive).</summary>
/// <param name="pText">Subject.</param>
/// <param name="pNeedle">Substring.</param>
/// <returns>The count.</returns>
function C4Occ(const pText, pNeedle: string): Integer;

/// <summary>Byte-array equality.</summary>
/// <param name="pA">First.</param>
/// <param name="pB">Second.</param>
/// <returns>True when equal.</returns>
function C4SameBytes(const pA, pB: TBytes): Boolean;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T2a1,
  DLT.UnderLoad,
  DLT.WorkDir;

const
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-03 DTEST2c: the RAD Studio 37.0 install path is fixed on every build box (as in delphi-build)

var
  GIds: TDictionary<string, TArray<string>>;
  GCheckers: TDictionary<string, string>;
  GCheckDir: string;

constructor TC4Rec.Create;
begin
  inherited Create;
  FOk:= TDictionary<string, Boolean>.Create;
  FDetail:= TDictionary<string, string>.Create;
end;

destructor TC4Rec.Destroy;
begin
  FOk.Free;
  FDetail.Free;
  inherited Destroy;
end;

procedure TC4Rec.Add(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FOk.AddOrSetValue(pId, pOk);
  FDetail.AddOrSetValue(pId, pDetail);
end;

procedure TC4Rec.AssertCheck(const pId: string);
begin
  var Ok: Boolean;
  Assert.IsTrue(FOk.TryGetValue(pId, Ok), 'check ' + pId + ' never ran (the script stopped before it)');
  var Detail: string;
  FDetail.TryGetValue(pId, Detail);
  Assert.IsTrue(Ok, pId + ' failed: ' + Detail);
  if Detail.StartsWith('SKIP') then
    Assert.Pass(Detail);  // a check the script did not run: DLT.RunLogger books a pass with a message as SKIP
end;

function TC4Rec.Failures(out pFailed: string): Integer;
begin
  Result:= 0;
  pFailed:= '';
  for var Pair in FOk do
    if not Pair.Value then
    begin
      var Detail: string;
      FDetail.TryGetValue(Pair.Key, Detail);
      Inc(Result);
      pFailed:= pFailed + (if pFailed = '' then '' else ' | ') + Pair.Key + ': ' + Detail;
    end;
end;

procedure TC4Rec.TakeFrom(pOther: TC4Rec);
begin
  for var Pair in pOther.FOk do
    Add(Pair.Key, Pair.Value, pOther.FDetail[Pair.Key]);
end;

procedure TC4Rec.Timed(const pName: string; const pGroup: TProc<TC4Rec>);
begin
  TDLUnderLoad.Measure(pName,  // dl:ok function-result-ignored@0000 -- REVIEWED 2026-12-27 TESTS311: the reds of the last run are in the recorder
    function: string
    begin
      var Part: TC4Rec:= TC4Rec.Create;
      try
        pGroup(Part);
        Part.Failures(Result);
        TakeFrom(Part);
      finally
        Part.Free;
      end;
    end);
end;

function TC4Rec.Count: Integer;
begin
  Result:= FOk.Count;
end;

class procedure TC4Registry.Add(const pMethod: string; const pIds: array of string);
begin
  var Err: string;
  if not TryAdd(pMethod, pIds, Err) then
  begin
    System.Writeln(ErrOutput, Err);
    Halt(EXIT_DUPLICATE_REGISTRATION);  // dl:ok halt-in-library@f4e8 -- REVIEWED 2026-12-09 TAILS168C: Add runs in unit initialization sections, where an exception ends the process with a bare Runtime error 217; stderr message plus Halt(3) is the clear failure
  end;
end;

class function TC4Registry.TryAdd(const pMethod: string; const pIds: array of string; out pError: string): Boolean;
begin
  pError:= '';
  Result:= not GIds.ContainsKey(pMethod);
  if not Result then
  begin
    pError:= DuplicateMessage(pMethod, UnitsDeclaring(pMethod));
    Exit;
  end;
  var A: TArray<string>:= nil;
  for var S: string in pIds do
    A:= A + [S];
  GIds.Add(pMethod, A);
end;

class function TC4Registry.DuplicateMessage(const pMethod: string; const pUnits: TArray<string>): string;
begin
  Result:= 'TC4Registry: duplicate test method name ' + pMethod + ' declared in units: ' + string.Join(', ', pUnits)
    + ' (rename one; the second registration would silently replace the first twin''s ids)';
end;

class function TC4Registry.UnitsDeclaring(const pMethod: string): TArray<string>;
begin
  var Names: TStringList:= TStringList.Create;
  try
    Names.Sorted:= True;
    Names.Duplicates:= dupIgnore;
    var Ctx: TRttiContext:= TRttiContext.Create;
    try
      for var T: TRttiType in Ctx.GetTypes do
        if T.IsInstance then
          for var M: TRttiMethod in T.GetDeclaredMethods do
            if SameText(M.Name, pMethod) then
              Names.Add(T.AsInstance.DeclaringUnitName);
    finally
      Ctx.Free;
    end;
    Result:= Names.ToStringArray;
  finally
    Names.Free;
  end;
end;

class function TC4Registry.Ids(const pMethod: string): TArray<string>;
begin
  if not GIds.TryGetValue(pMethod, Result) then
    Result:= nil;
end;

constructor TC4Provider.Create;  // dl:ok missing-inherited-ctor@1f5c, empty-procedure-body@1f5c -- REVIEWED 2026-12-03 DTEST2c: TTestDataProvider.Create is abstract; calling inherited raises EAbstractError; REVIEWED 2026-12-03 DTEST2c: intentionally empty, TTestDataProvider.Create is abstract and must not be inherited
begin
end;

function TC4Provider.GetCaseCount(const pMethodName: string): Integer;
begin
  Result:= Length(TC4Registry.Ids(pMethodName));
end;

function TC4Provider.GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string;
begin
  Result:= TC4Registry.Ids(pMethodName)[pCaseNumber];
end;

function TC4Provider.GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray;
begin
  SetLength(Result, 1);
  Result[0]:= TValue.From<string>(GetCaseName(pMethodName, pCaseNumber));
end;

function C4Kinds(pJ: TJSONValue; const pKind: string): TArray<TJSONObject>;
begin
  Result:= nil;
  if pJ = nil then
    Exit;
  var Arr: TJSONValue:= pJ.GetValue<TJSONValue>('items', nil);
  if Arr is not TJSONArray then
    Exit;
  for var V: TJSONValue in TJSONArray(Arr) do
    if (V is TJSONObject) and SameStr(C4Str(V, 'kind'), pKind) then
      Result:= Result + [TJSONObject(V)];
end;

function C4Str(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pO = nil then
    Exit;
  var V: TJSONValue:= pO.FindValue(pKey);
  if V = nil then
    Exit;
  Result:= (if V is TJSONString then TJSONString(V).Value else V.ToString);
end;

function C4Int(pO: TJSONValue; const pKey: string): Integer;
begin
  Result:= StrToIntDef(C4Str(pO, pKey), 0);
end;

function C4Len(pJ: TJSONValue; const pPath: string): Integer;
begin
  var V: TJSONValue:= TT2a1.Path(pJ, pPath);
  if (V = nil) or (V is TJSONNull) then
    Result:= 0
  else if V is TJSONArray then
    Result:= TJSONArray(V).Count
  else
    Result:= 1;
end;

function C4Strs(pJ: TJSONValue; const pPath: string): TArray<string>;
begin
  Result:= nil;
  var V: TJSONValue:= TT2a1.Path(pJ, pPath);
  if (V = nil) or (V is TJSONNull) then
    Exit;
  if V is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [(if E is TJSONString then TJSONString(E).Value else E.ToString)];
  end
  else
    Result:= [(if V is TJSONString then TJSONString(V).Value else V.ToString)];
end;

/// <summary>Case-insensitive name order of the tally keys.</summary>
function NameCompare(pList: TStringList; pA, pB: Integer): Integer;
begin
  Result:= CompareText(pList[pA], pList[pB]);
end;

function C4Objs(pJ: TJSONValue; const pPath: string): TArray<TJSONObject>;
begin
  Result:= nil;
  var V: TJSONValue:= TT2a1.Path(pJ, pPath);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if E is TJSONObject then
        Result:= Result + [TJSONObject(E)];
end;

function C4IsTrue(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= TT2a1.Path(pJ, pPath) is TJSONTrue;
end;

function C4Tally(const pItems: TArray<TJSONObject>): string;
begin
  var Names: TStringList:= TStringList.Create;
  try
    Names.CaseSensitive:= False;
    Names.Sorted:= False;
    var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for var It: TJSONObject in pItems do
      begin
        var K: string:= C4Str(It, 'path').ToLowerInvariant;
        var N: Integer;
        if not Counts.TryGetValue(K, N) then
        begin
          N:= 0;
          Names.Add(C4Str(It, 'path'));
        end;
        Counts.AddOrSetValue(K, N + 1);
      end;
      Names.CustomSort(NameCompare);
      Result:= '';
      for var Nm: string in Names do
        Result:= Result + (if Result = '' then '' else ',') + Nm + '=' + IntToStr(Counts[Nm.ToLowerInvariant]);
    finally
      Counts.Free;
    end;
  finally
    Names.Free;
  end;
end;

function C4Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function C4Cnt(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

function C4Occ(const pText, pNeedle: string): Integer;
begin
  Result:= 0;
  var I: Integer:= 0;
  while True do
  begin
    I:= pText.IndexOf(pNeedle, I);
    if I < 0 then
      Exit;
    Inc(Result);
    Inc(I, Length(pNeedle));
  end;
end;

function C4SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

/// <summary>Parses the first JSON object of a text (from the first brace to the last brace).</summary>
function ParseObj(const pText: string): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf('{');
  var B: Integer:= pText.LastIndexOf('}');
  if (A < 0) or (B <= A) then
    Exit;
  Result:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
end;

/// <summary>Copies the files and subfolders of a folder into another.</summary>
procedure CopyTree(const pSrc, pDst: string);
begin
  TDirectory.CreateDirectory(pDst);
  for var F: string in TDirectory.GetFiles(pSrc) do
    TFile.Copy(F, TPath.Combine(pDst, TPath.GetFileName(F)), True);
  for var D: string in TDirectory.GetDirectories(pSrc) do
    CopyTree(D, TPath.Combine(pDst, TPath.GetFileName(D)));
end;

constructor TC4Fx.Create(const pTag: string);
begin
  inherited Create;
  FTag:= pTag;
  FWork:= TDLWorkDir.New(pTag);
  FKeep:= TObjectList<TJSONValue>.Create(True);
  FNames:= TList<string>.Create;
  FBytes:= TList<TBytes>.Create;
end;

destructor TC4Fx.Destroy;
begin
  FKeep.Free;
  FNames.Free;
  FBytes.Free;
  TDLWorkDir.Drop(FWork);
  inherited Destroy;
end;

function TC4Fx.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TC4Fx.Db: string;
begin
  Result:= P('fx.sqlite');
end;

procedure TC4Fx.CopyFixture(const pRepoRel, pSub: string);
begin
  CopyTree(TDLPaths.Repo(pRepoRel), (if pSub = '' then FWork else P(pSub)));
end;

procedure TC4Fx.Put(const pName, pText: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(P(pName)));
  TFile.WriteAllText(P(pName), pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

function TC4Fx.Text(const pName: string): string;
begin
  Result:= TFile.ReadAllText(P(pName), TEncoding.ASCII);
end;

function TC4Fx.Bytes(const pName: string): TBytes;
begin
  Result:= TFile.ReadAllBytes(P(pName));
end;

procedure TC4Fx.Snapshot(const pNames: array of string);
begin
  for var N: string in pNames do
  begin
    var I: Integer:= FNames.IndexOf(N);
    if I < 0 then
    begin
      FNames.Add(N);
      FBytes.Add(Bytes(N));
    end
    else
      FBytes[I]:= Bytes(N);
  end;
end;

procedure TC4Fx.Restore;
begin
  for var I: Integer:= 0 to FNames.Count - 1 do
    TFile.WriteAllBytes(P(FNames[I]), FBytes[I]);
end;

procedure TC4Fx.RestoreOne(const pName: string);
begin
  TFile.WriteAllBytes(P(pName), Orig(pName));
end;

function TC4Fx.Orig(const pName: string): TBytes;
begin
  var I: Integer:= FNames.IndexOf(pName);
  Result:= (if I < 0 then nil else FBytes[I]);
end;

function TC4Fx.Run(const pArgs: array of string): TC4Res;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, (if FCwd = '' then FWork else FCwd));
  Result.Code:= R.ExitCode;
  Result.Out:= (if FOutOnly then R.StdOut else R.Both);
  Result.J:= ParseObj(Result.Out);
  if Result.J <> nil then
    FKeep.Add(Result.J);
end;

function TC4Fx.Index(const pPath, pDb: string): TC4Res;
begin
  Result:= Run(['index', (if pPath = '' then FWork else pPath), '--db', (if pDb = '' then Db else pDb)]);
end;

function TC4Fx.IndexProject(const pProject, pDb: string): TC4Res;
begin
  Result:= Run(['index', '--project', pProject, '--db', (if pDb = '' then Db else pDb)]);
end;

function TC4Fx.Apply(const pUnit, pRules: string; const pExtra: array of string; const pDb: string): TC4Res;
begin
  var A: TArray<string>:= ['convert-apply', '--unit', pUnit, '--rules', pRules, '--db', (if pDb = '' then Db else pDb)];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= Run(A);
end;

function TC4Fx.Compile(const pProg: string; const pUnits: array of string): string;
begin
  var UList: string:= '';
  for var U: string in pUnits do
    UList:= UList + (if UList = '' then '' else ', ') + U;
  Put(pProg + '.dpr', 'program ' + pProg + ';'#10#10'uses'#10'  ' + UList + ';'#10#10'begin'#10'end.'#10);
  TDirectory.CreateDirectory(P('bin_' + pProg));
  TDirectory.CreateDirectory(P('dcu_' + pProg));
  Put('compile_' + pProg + '.bat', '@echo off'#10'call "' + RSVARS + '"'#10'cd /d "' + FWork + '"'#10 +
    'dcc64 -Q -B -NSSystem -E"' + FWork + '\bin_' + pProg + '" -NU"' + FWork + '\dcu_' + pProg + '" ' + pProg + '.dpr'#10 +
    'echo BUILD_EXITCODE=%ERRORLEVEL%'#10);
  Result:= TDLProcess.Run('cmd.exe', ['/c', P('compile_' + pProg + '.bat')], FWork).StdOut;
end;

function TC4Fx.CompileProject(const pDir, pDpr: string): string;
begin
  TDirectory.CreateDirectory(TPath.Combine(pDir, 'bin'));
  TDirectory.CreateDirectory(TPath.Combine(pDir, 'dcu'));
  var Bat: string:= TPath.Combine(pDir, 'c.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + pDir + '"'#13#10 +
    'dcc64 -Q -B -NSSystem -E"' + pDir + '\bin" -NU"' + pDir + '\dcu" ' + pDpr + #13#10'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pDir).StdOut;
end;

class function TC4Fx.CheckerExe(const pName, pNamespaces: string): string;
begin
  if GCheckers.TryGetValue(pName, Result) then
    Exit;
  Result:= '';
  if GCheckDir = '' then
    GCheckDir:= TDLWorkDir.New('t2c4checkers');
  var Dir: string:= TPath.Combine(GCheckDir, pName);
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(TDLPaths.Repo('tests\tools\checkers\' + pName + '.dpr'), TPath.Combine(Dir, pName + '.dpr'), True);
  var Bat: string:= TPath.Combine(Dir, 'build.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + Dir + '"'#13#10'dcc64 -Q -B -NS' + pNamespaces + ' ' + pName + '.dpr'#13#10 +
    'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  TDLProcess.Run('cmd.exe', ['/c', Bat], Dir);
  var Exe: string:= TPath.Combine(Dir, pName + '.exe');
  if TFile.Exists(Exe) then
    Result:= Exe;
  GCheckers.Add(pName, Result);
end;

class function TC4Fx.CheckerRun(const pExe: string; const pPaths: array of string): TArray<string>;
begin
  if pExe = '' then
  begin
    Result:= ['FAIL <checker>: the checker could not be built (rsvars.bat / dcc64)'];
    Exit;
  end;
  var R: TDLProcResult:= TDLProcess.Run(pExe, pPaths);
  Result:= R.Both.Replace(#13#10, #10).Split([#10], TStringSplitOptions.ExcludeEmpty);
end;

initialization
  GIds:= TDictionary<string, TArray<string>>.Create;
  GCheckers:= TDictionary<string, string>.Create;
  TestDataProviderManager.RegisterProvider('DLTC4Checks', TC4Provider);

finalization
  GIds.Free;
  GCheckers.Free;
  if GCheckDir <> '' then
    TDLWorkDir.Drop(GCheckDir);

end.
